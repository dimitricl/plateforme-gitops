#Requires -RunAsAdministrator
#Requires -PSEdition Desktop
# Creates the three lab VMs (Ubuntu Server 24.04, unattended install) and starts them. Overwrites nothing.
#   .\creer-vm.ps1                                     asks where to store the disks
#   .\creer-vm.ps1 -Dossier D:\VM -Iso D:\ubuntu.iso   uses an ISO already downloaded (same version: its checksum is verified)
param(
    [string]$Dossier,
    [string]$Iso
)
$ErrorActionPreference = 'Stop'

$isoName = 'ubuntu-24.04.5-live-server-amd64.iso'
$isoHash = '97f3d7ffb032c3eb3b23d2c8be9cc76e60c2c1f2c0146ba5ba9fe01cafae0fd8'
$isoUrl = "https://releases.ubuntu.com/24.04/$isoName"
$switch = 'labo-k3s'
$net = '10.99.0'     # also in ansible/inventory.example.yml
$names = 'labo-k3s-1', 'labo-k3s-2', 'labo-k3s-3'
$ram = 4GB
$ramSpare = 4GB      # left to Windows, like cloud-hybrid's agent
$diskNeeded = 60GB   # the ISO, three installed systems and some room; the disks may grow up to 120 GB

Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
public static class LabIsoWriter {
    public static void Write(object stream, string path, int blockSize, int blocks) {
        var input = (System.Runtime.InteropServices.ComTypes.IStream)stream;
        var buffer = new byte[blockSize];
        var read = Marshal.AllocHGlobal(4);
        try {
            using (var output = System.IO.File.Create(path))
                for (int i = 0; i < blocks; i++) {
                    input.Read(buffer, blockSize, read);
                    output.Write(buffer, 0, Marshal.ReadInt32(read));
                }
        } finally { Marshal.FreeHGlobal(read); }
    }
}
'@

# The disc "cidata" is where the Ubuntu installer looks for its answers.
function Write-Seed($dir, $files) {
    $src = "$dir\seed"
    New-Item -ItemType Directory $src | Out-Null
    foreach ($f in $files.Keys) { [IO.File]::WriteAllText("$src\$f", $files[$f].Replace("`r", '')) }
    $image = New-Object -ComObject IMAPI2FS.MsftFileSystemImage
    $image.FileSystemsToCreate = 3   # ISO9660 + Joliet
    $image.VolumeName = 'cidata'
    $image.Root.AddTree($src, $false)
    $result = $image.CreateResultImage()
    [LabIsoWriter]::Write($result.ImageStream, "$dir\seed.iso", $result.BlockSize, $result.TotalBlocks)
    Remove-Item $src -Recurse -Force
}

# Two cards: "internet" goes out through the Default Switch, "lan" has the fixed address used by SSH and k3s.
function Get-UserData($name, $ip, $macInternet, $macLan, $key) {
    @"
#cloud-config
autoinstall:
  version: 1
  locale: fr_FR.UTF-8
  timezone: Europe/Paris
  keyboard: {layout: fr}
  storage:
    layout: {name: direct}
  ssh: {install-server: true, allow-pw: false}
  network:
    version: 2
    ethernets:
      internet:
        match: {macaddress: "$macInternet"}
        dhcp4: true
        dhcp4-overrides: {use-dns: false}
        nameservers: {addresses: [1.1.1.1, 9.9.9.9]}
      lan:
        match: {macaddress: "$macLan"}
        dhcp4: false
        addresses: [$ip/24]
  # Fixed name: Linux may swap eth0 and eth1 from one start to the next, and k3s refers to this card by name.
  late-commands:
    - |
      mkdir -p /target/etc/systemd/network
      printf '[Match]\nMACAddress=$macLan\n\n[Link]\nName=lan0\n' > /target/etc/systemd/network/10-lan.link
    - curtin in-target -- update-initramfs -u
  user-data:
    hostname: $name
    users:
      - name: labo
        shell: /bin/bash
        sudo: ALL=(ALL) NOPASSWD:ALL
        lock_passwd: true
        ssh_authorized_keys:
          - $key
"@
}

# --- Checks: nothing is created before all of them pass ---

if (-not (Get-Command Get-VM -ErrorAction SilentlyContinue) -or (Get-Service vmms -ErrorAction SilentlyContinue).Status -ne 'Running') {
    throw 'Hyper-V n''est pas actif. Dans PowerShell administrateur : Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All, puis redémarrer.'
}
foreach ($tool in 'ssh-keygen.exe', 'curl.exe') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "$tool est introuvable (Paramètres > Fonctionnalités facultatives > Client OpenSSH)." }
}
# Ethernet or Wi-Fi: the Default Switch follows whichever connection Windows uses.
if (-not (Get-VMSwitch -Name 'Default Switch' -ErrorAction SilentlyContinue)) {
    throw 'Le commutateur "Default Switch" de Hyper-V est introuvable : redémarrer le PC, puis relancer.'
}
if (-not (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue)) { throw 'Le PC n''a pas de connexion Internet (Ethernet ou Wi-Fi).' }

$existing = Get-VM | Where-Object Name -in $names
if ($existing) { throw "Ces VM existent déjà : $($existing.Name -join ', '). Rien n'a été modifié. Pour repartir de zéro : .\supprimer-vm.ps1" }
if (Get-VMSwitch | Where-Object Name -eq $switch) { throw "Le commutateur $switch existe déjà. Rien n'a été modifié. Pour repartir de zéro : .\supprimer-vm.ps1" }
if (Get-NetRoute -AddressFamily IPv4 | Where-Object DestinationPrefix -like "$net.*") { throw "Le réseau $net.0/24 est déjà utilisé sur ce PC." }

$free = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory * 1KB
if ($free -lt $ram * $names.Count + $ramSpare) {
    throw "Mémoire libre insuffisante : $([Math]::Floor($free / 1GB)) Go, il en faut $(($ram * $names.Count + $ramSpare) / 1GB). Fermer des applications ou arrêter d'autres VM."
}

if (-not $Dossier) { $Dossier = Read-Host 'Dossier où stocker les disques des VM (exemple : D:\VM)' }
if ($Dossier -notmatch '^[A-Za-z]:\\') { throw "Donner un chemin complet sur un disque local, par exemple D:\VM (reçu : '$Dossier')." }
$drive = New-Object IO.DriveInfo ($Dossier.Substring(0, 3))
if (-not $drive.IsReady -or $drive.DriveType -ne 'Fixed') { throw "Le disque $($drive.Name) est absent ou n'est pas un disque interne." }
if ($drive.AvailableFreeSpace -lt $diskNeeded) { throw "Espace insuffisant sur $($drive.Name) : $([Math]::Floor($drive.AvailableFreeSpace / 1GB)) Go libres, il en faut $($diskNeeded / 1GB)." }
if ($drive.AvailableFreeSpace -lt 125GB) { Write-Warning "Moins de 125 Go libres sur $($drive.Name) : les trois disques peuvent grossir jusqu'à 120 Go au total." }

$root = Join-Path $Dossier 'labo-k3s'
foreach ($name in $names) { if (Test-Path "$root\$name") { throw "Le dossier $root\$name existe déjà. Rien n'a été modifié." } }

# --- Creation ---

New-Item -ItemType Directory -Force $root | Out-Null

if (-not $Iso) {
    $Iso = "$root\$isoName"
    if (-not (Test-Path $Iso)) {
        Write-Host 'Téléchargement de l''ISO Ubuntu Server (environ 3 Go)...'
        curl.exe -fL --retry 3 -o "$Iso.part" $isoUrl
        if ($LASTEXITCODE -ne 0) { throw "Téléchargement échoué : $isoUrl" }
        Move-Item "$Iso.part" $Iso
    }
}
Write-Host 'Vérification de l''ISO...'
if ((Get-FileHash $Iso -Algorithm SHA256).Hash -ne $isoHash) { throw "$Iso n'est pas $isoName, ou il est abîmé. Le supprimer puis relancer." }

# In the user's profile: ssh.exe refuses a private key that other accounts can read. No passphrase: it only opens this lab.
$keyFile = "$env:USERPROFILE\.ssh\mini-cloud-labo"
if (-not (Test-Path $keyFile)) {
    New-Item -ItemType Directory -Force (Split-Path $keyFile) | Out-Null
    ssh-keygen.exe -q -t ed25519 -N '""' -C mini-cloud-labo -f $keyFile
    if ($LASTEXITCODE -ne 0) { throw 'La création de la clé SSH a échoué.' }
}
$key = (Get-Content "$keyFile.pub" -Raw).Trim()
if ($key -notmatch '^ssh-ed25519 [A-Za-z0-9+/=]+( \S+)?$') { throw "Clé publique inattendue dans $keyFile.pub" }

# Internal switch with no NetNat: Windows supports a single NAT network and cloud-hybrid already owns it.
New-VMSwitch -Name $switch -SwitchType Internal | Out-Null
New-NetIPAddress -IPAddress "$net.1" -PrefixLength 24 -InterfaceAlias "vEthernet ($switch)" | Out-Null

foreach ($i in 1..$names.Count) {
    $name = $names[$i - 1]
    $dir = "$root\$name"
    Write-Host "Création de $name ($net.1$i)..."
    New-Item -ItemType Directory $dir | Out-Null
    # 00:15:5D is Microsoft's prefix for Hyper-V. Fixed, so that the installer can tell the two cards apart.
    $macInternet = "00:15:5d:99:01:0$i"
    $macLan = "00:15:5d:99:02:0$i"
    Write-Seed $dir @{
        'meta-data' = "instance-id: $name`n"
        'user-data' = Get-UserData $name "$net.1$i" $macInternet $macLan $key
    }

    New-VM -Name $name -Generation 2 -MemoryStartupBytes $ram -NewVHDPath "$dir\system.vhdx" -NewVHDSizeBytes 40GB -SwitchName 'Default Switch' -Path $root | Out-Null
    Set-VM -Name $name -ProcessorCount 2 -StaticMemory -AutomaticCheckpointsEnabled $false -AutomaticStartAction Nothing -AutomaticStopAction ShutDown
    Set-VMNetworkAdapter -VMName $name -StaticMacAddress $macInternet.Replace(':', '')
    Add-VMNetworkAdapter -VMName $name -Name 'lan' -SwitchName $switch -StaticMacAddress $macLan.Replace(':', '')
    Add-VMDvdDrive -VMName $name -Path "$dir\seed.iso"
    $installer = Add-VMDvdDrive -VMName $name -Path $Iso -Passthru
    # Disk first: it is empty for the installation, so the VM goes on to the ISO; afterwards it starts Ubuntu.
    Set-VMFirmware -VMName $name -SecureBootTemplate MicrosoftUEFICertificateAuthority -BootOrder (Get-VMHardDiskDrive -VMName $name), $installer
    Start-VM -Name $name
    vmconnect.exe localhost $name
}

Write-Host @"

Les 3 VM démarrent. Dans CHAQUE fenêtre, à la question
    Continue with autoinstall? (yes|no)
taper yes puis Entrée. L'installation se termine seule par un redémarrage.
Suite : README.md, étape 3.
"@
