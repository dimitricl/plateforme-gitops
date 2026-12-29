#Requires -RunAsAdministrator
# Deletes the three lab VMs, their disks and their switch, and nothing else. Also cleans up after an interrupted creation.
# The Ubuntu ISO and the SSH key are kept.
param([string]$Dossier)
$ErrorActionPreference = 'Stop'
$switch = 'labo-k3s'
$names = 'labo-k3s-1', 'labo-k3s-2', 'labo-k3s-3'

if (-not $Dossier) { $Dossier = Read-Host 'Dossier donné à la création (exemple : D:\VM)' }
if ($Dossier -notmatch '^[A-Za-z]:\\') { throw "Donner le même chemin complet qu'à la création (reçu : '$Dossier')." }
$root = Join-Path $Dossier 'labo-k3s'

$vms = @(Get-VM | Where-Object Name -in $names)
$folders = @($names | ForEach-Object { "$root\$_" } | Where-Object { Test-Path $_ })
$elsewhere = $vms | Get-VMHardDiskDrive | Where-Object Path -notlike "$root\*"
if ($elsewhere) { throw "Ces disques ne sont pas dans $root, rien n'a été supprimé : $($elsewhere.Path -join ', ')" }

Write-Host 'Seront supprimés définitivement :'
$vms | ForEach-Object { Write-Host "  VM       $($_.Name)" }
$folders | ForEach-Object { Write-Host "  dossier  $_" }
Write-Host "  réseau   $switch (s'il existe)"
if ((Read-Host 'Taper SUPPRIMER pour confirmer') -cne 'SUPPRIMER') { Write-Host 'Annulé, rien n''a été supprimé.'; return }

foreach ($vm in $vms) {
    if ($vm.State -ne 'Off') { Stop-VM -VM $vm -TurnOff -Force }
    Remove-VM -VM $vm -Force
}
foreach ($folder in $folders) { Remove-Item $folder -Recurse -Force }
Get-VMSwitch | Where-Object Name -eq $switch | Remove-VMSwitch -Force
Write-Host "Terminé. L'ISO reste dans $root."
