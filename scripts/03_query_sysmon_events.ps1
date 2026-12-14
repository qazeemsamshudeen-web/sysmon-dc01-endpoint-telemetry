<#
.SYNOPSIS
    Queries recent Sysmon Event ID 1 (Process Create) and Event ID 3 (Network Connect) logs.
.DESCRIPTION
    CLI triage helper to inspect parsed Sysmon telemetry fields directly from PowerShell
    without opening Windows Event Viewer.
.NOTES
    Author: Qazeem Samsudeen Temitope (BlaqqSec)
#>

[CmdletBinding()]
param(
    [ValidateSet(1, 3, 22)]
    [int]$EventId = 1,
    [int]$MaxEvents = 10
)

$events = Get-WinEvent -FilterHashtable @{
    LogName = 'Microsoft-Windows-Sysmon/Operational'
    Id      = $EventId
} -MaxEvents $MaxEvents -ErrorAction SilentlyContinue

if (-not $events) {
    Write-Warning "No Sysmon Event ID $EventId records found yet."
    return
}

foreach ($ev in $events) {
    [xml]$xml = $ev.ToXml()
    $data = @{}
    foreach ($node in $xml.Event.EventData.Data) {
        $data[$node.Name] = $node.'#text'
    }

    [PSCustomObject]@{
        TimeCreated = $ev.TimeCreated
        EventId     = $EventId
        Image       = $data['Image']
        CommandLine = $data['CommandLine']
        ParentImage = $data['ParentImage']
        User        = $data['User']
        DestIP      = $data['DestinationIp']
        DestPort    = $data['DestinationPort']
        QueryName   = $data['QueryName']
    }
}
