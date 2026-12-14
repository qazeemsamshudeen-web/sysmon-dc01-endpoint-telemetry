# DC01 Sysmon Telemetry Validation Checklist

Use this verification checklist on `DC01.BlaqqSec-lab.local` before connecting the Splunk Universal Forwarder.

## 1. Staging & Integrity
- [ ] `C:\Tools\Sysmon` exists and contains `Sysmon64.exe` (`v15.3`) and `sysmonconfig-export.xml`
- [ ] SHA256 hashes recorded via `Get-FileHash`
- [ ] `sysmonconfig-export.xml` schema confirmed at `4.50`

## 2. Service & Kernel Driver Health
- [ ] `Get-Service Sysmon64` returns `Status = Running` and `StartType = Automatic`
- [ ] `sc.exe query SysmonDrv` returns `STATE : 4 RUNNING`
- [ ] `C:\Windows\Sysmon64.exe -c` displays active ruleset hash without errors

## 3. Event Channel & Telemetry Capture
- [ ] Channel `Microsoft-Windows-Sysmon/Operational` exists and is enabled
- [ ] Benign command (`whoami`) triggers **Event ID `1`** within 2 seconds
- [ ] Event payload contains `UtcTime`, `ProcessGuid`, `Image`, `CommandLine`, `ParentImage`, `User`, and `Hashes`
- [ ] Outbound network traffic (e.g., DNS/LDAP/SMB check) triggers **Event ID `3`** or **Event ID `22`**

## 4. Next Step Readiness (Splunk Forwarder Handoff)
- [ ] Event log max size adjusted (recommended minimum `64 MB`–`128 MB`) to prevent premature log wrapping
- [ ] Forwarder `inputs.conf` targets `[WinEventLog://Microsoft-Windows-Sysmon/Operational]` into `index = sysmon`
