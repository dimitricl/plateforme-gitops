#Requires -RunAsAdministrator
# Shuts Ubuntu down cleanly in each lab VM, the k3s server last.
$ErrorActionPreference = 'Stop'
foreach ($name in 'labo-k3s-3', 'labo-k3s-2', 'labo-k3s-1') {
    if ((Get-VM -Name $name).State -ne 'Off') { Stop-VM -Name $name -Force }
}
Get-VM -Name labo-k3s-* | Format-Table Name, State
