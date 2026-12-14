<#
.SYNOPSIS
    Stages Microsoft Sysmon and the SwiftOnSecurity baseline configuration on DC01.
.DESCRIPTION
    Creates C:\Tools\Sysmon, downloads Sysmon.zip and sysmonconfig-export.xml over TLS 1.2
    (or validates pre-staged offline files), computes SHA256 hashes, and extracts the archive.
.NOTES
    Target: DC01.BlaqqSec-lab.local (Windows Server 2022)
    Author: Qazeem Samsudeen Temitope (BlaqqSec)
#>

[CmdletBinding()]
param(
    [string]$StagingDir = "C:\Tools\Sysmon",
    [switch]$Offline
)

$ErrorActionPreference = "Stop"

# Ensure staging directory exists
if (-not (Test-Path -Path $StagingDir)) {
    New-Item -Path $StagingDir -ItemType Directory -Force | Out-Null
}
Set-Location -Path $StagingDir

$SysmonZip = Join-Path $StagingDir "Sysmon.zip"
$ConfigXml = Join-Path $StagingDir "sysmonconfig-export.xml"

if (-not $Offline) {
    Write-Host "[*] Downloading Sysmon and SwiftOnSecurity baseline configuration..." -ForegroundColor Cyan
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    Invoke-WebRequest -Uri "https://download.sysinternals.com/files/Sysmon.zip" -OutFile $SysmonZip
    Invoke-WebRequest -Uri "https://raw.githubusercontent.com/SwiftOnSecurity/sysmon-config/master/sysmonconfig-export.xml" -OutFile $ConfigXml
} else {
    Write-Host "[*] Running in offline mode. Verifying pre-staged files..." -ForegroundColor Yellow
    if (-not (Test-Path $SysmonZip) -or -not (Test-Path $ConfigXml)) {
        throw "Missing Sysmon.zip or sysmonconfig-export.xml in $StagingDir."
    }
}

Write-Host "`n[*] SHA256 Integrity Hashes:" -ForegroundColor Green
Get-FileHash -Path $SysmonZip, $ConfigXml -Algorithm SHA256 | Format-Table Algorithm, Hash, Path -AutoSize

Write-Host "[*] Extracting Sysmon archive..." -ForegroundColor Cyan
Expand-Archive -Path $SysmonZip -DestinationPath $StagingDir -Force

Write-Host "[*] Checking XML schema version..." -ForegroundColor Cyan
Select-String -Path $ConfigXml -Pattern "schemaversion" | Select-Object -First 1 Line

Write-Host "`n[+] Staging complete in $StagingDir." -ForegroundColor Green
