#Requires -RunAsAdministrator
# Starts the lab VMs, the k3s server first.
$ErrorActionPreference = 'Stop'
foreach ($name in 'labo-k3s-1', 'labo-k3s-2', 'labo-k3s-3') {
    if ((Get-VM -Name $name).State -ne 'Running') { Start-VM -Name $name }
}
Get-VM -Name labo-k3s-* | Format-Table Name, State, Uptime
