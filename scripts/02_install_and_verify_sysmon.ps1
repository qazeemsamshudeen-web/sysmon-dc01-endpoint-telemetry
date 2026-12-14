<#
.SYNOPSIS
    Installs Sysmon64 with the SwiftOnSecurity baseline and verifies telemetry capture.
.DESCRIPTION
    Must be executed in an elevated (Administrator) PowerShell session on DC01.
    Installs Sysmon64 service and SysmonDrv driver, checks running states, runs whoami
    to generate a Process Create event, and inspects Event ID 1 in Sysmon/Operational.
.NOTES
    Target: DC01.BlaqqSec-lab.local (Windows Server 2022)
    Author: Qazeem Samsudeen Temitope (BlaqqSec)
#>

[CmdletBinding()]
param(
    [string]$StagingDir = "C:\Tools\Sysmon",
    [string]$ConfigFile = "sysmonconfig-export.xml"
)

$ErrorActionPreference = "Stop"

# Verify Administrator privileges
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "This script must be run as Administrator."
}

$SysmonExe = Join-Path $StagingDir "Sysmon64.exe"
$ConfigPath = Join-Path $StagingDir $ConfigFile

if (-not (Test-Path $SysmonExe)) { throw "Sysmon64.exe not found at $SysmonExe. Run 01_stage_and_verify_sysmon.ps1 first." }
if (-not (Test-Path $ConfigPath)) { throw "Configuration file not found at $ConfigPath." }

Write-Host "[*] Installing Sysmon64 service and SysmonDrv kernel driver..." -ForegroundColor Cyan
& $SysmonExe -accepteula -i $ConfigPath

Write-Host "`n[*] Verifying Sysmon64 service status:" -ForegroundColor Green
Get-Service -Name Sysmon64 | Format-Table Name, Status, StartType -AutoSize

Write-Host "[*] Verifying SysmonDrv kernel driver:" -ForegroundColor Green
sc.exe query SysmonDrv

Write-Host "`n[*] Simulating host discovery command (whoami - MITRE ATT&CK T1033)..." -ForegroundColor Cyan
$identity = whoami
Write-Host "    Active Identity: $identity"

Start-Sleep -Seconds 2

Write-Host "`n[*] Querying latest Event ID 1 (Process Create) for whoami.exe:" -ForegroundColor Green
Get-WinEvent -FilterHashtable @{
    LogName = 'Microsoft-Windows-Sysmon/Operational'
    Id      = 1
} -MaxEvents 15 | Where-Object { $_.Message -match 'whoami\.exe' } | Select-Object -First 1 TimeCreated, Id, Message | Format-List
