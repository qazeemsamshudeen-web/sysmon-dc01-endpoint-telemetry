# 🛡️ Endpoint Visibility & Telemetry Engineering: Sysmon Deployment on Windows Server 2022 (`DC01`)

### Establishing Kernel-Level Process, Network, and DNS Telemetry on the Root Active Directory Domain Controller

<p align="center">
  <img src="https://img.shields.io/badge/Target-Windows_Server_2022_DC01-0078D6.svg?style=for-the-badge&logo=windows" />
  <img src="https://img.shields.io/badge/Telemetry-Sysmon_v15.3_(Schema_4.50)-00599C.svg?style=for-the-badge&logo=microsoft" />
  <img src="https://img.shields.io/badge/Baseline-SwiftOnSecurity_XML-orange.svg?style=for-the-badge" />
  <img src="https://img.shields.io/badge/Domain-BlaqqSec--lab.local-red.svg?style=for-the-badge" />
  <img src="https://img.shields.io/badge/Automation-PowerShell-5391FE.svg?style=for-the-badge&logo=powershell" />
  <img src="https://img.shields.io/badge/SIEM_Pipeline-Splunk_Ready-brightgreen.svg?style=for-the-badge&logo=splunk" />
</p>

---

## 📌 Project Overview & Document Control

| Parameter | Configuration Detail |
| :--- | :--- |
| **Environment** | `BlaqqSec-lab.local` (Active Directory Domain Controller — `DC01`) |
| **Target Host** | `DC01.BlaqqSec-lab.local` (Windows Server 2022 Standard) |
| **Tooling** | Microsoft Sysinternals Sysmon v15.3 (`Sysmon64`), SwiftOnSecurity `sysmonconfig-export.xml` (Schema `v4.50`), PowerShell, Windows Event Viewer |
| **Staging Directory** | `C:\Tools\Sysmon` |
| **Installed Components** | Service: `Sysmon64` (`C:\Windows\Sysmon64.exe`) \| Kernel Driver: `SysmonDrv` (`C:\Windows\SysmonDrv.sys`) |
| **Event Log Channel** | `Applications and Services Logs/Microsoft/Windows/Sysmon/Operational` |
| **Configuration Baseline** | `sysmonconfig-export.xml` (`435,224` bytes, Altitude `385201`, `SHA256=05FEBC600E6D7448CDF3812307275912927A62B1F94D0D933B64B294BC87162`) |
| **Author** | **Qazeem Samsudeen Temitope** ([BlaqqSec](https://github.com/qazeemsamshudeen-web)) |

---

## 1. Executive Summary

Standard Windows Security logs capture authentication and basic object access, but they lack deep process-level visibility into parent-child process trees, cryptographic file hashes, network sockets, and DNS queries. Without granular endpoint telemetry, post-exploitation reconnaissance and living-off-the-land (LotL) activity often blend into normal administrative noise.

In this lab phase, I deployed **Microsoft Sysmon v15.3** (`Sysmon64` user-mode service + `SysmonDrv` kernel driver) onto the root Domain Controller (`DC01.BlaqqSec-lab.local`) using **SwiftOnSecurity’s** community-standard configuration baseline. I then simulated host reconnaissance (`whoami`) and verified real-time **Event ID 1 (Process Create)** telemetry inside `Microsoft-Windows-Sysmon/Operational` in preparation for centralized **Splunk SIEM** ingestion and cross-host log correlation.

---

## 2. Visibility Gap & Telemetry Architecture

### Standard Security Log vs. Sysmon Operational Telemetry

| Telemetry Dimension | Native Windows Security Log | Sysmon (`v15.3` + SwiftOnSecurity Baseline) |
| :--- | :--- | :--- |
| **Process Execution** | Event ID `4688` (Disabled by default; command line requires extra GPO) | **Event ID `1`** — Full `Image`, `CommandLine`, `ParentImage`, `ParentCommandLine`, `ProcessGuid`, and cryptographic hashes |
| **Network Connections** | Requires verbose Windows Filtering Platform (`5156`) auditing | **Event ID `3`** — Process-to-socket mapping (`SourceIp`, `DestinationIp`, `DestinationPort`, `Initiated`) |
| **DNS Queries** | Not captured per-process natively on clients/DC logs | **Event ID `22`** — Process-attributed DNS lookups (`QueryName`, `QueryResults`, `Image`) |
| **Process Injection / LSASS** | Blind to user-mode memory/handle access | **Event ID `8` & `10`** — `CreateRemoteThread` and `ProcessAccess` (critical for `T1003` detection) |
| **Noise Volume** | High volume if broad policies are enabled carelessly | Curated inclusion/exclusion XML filtering preserves Splunk license budget |

### End-to-End Telemetry Pipeline (`DC01` $\rightarrow$ `Splunk`)

```mermaid
flowchart LR
    subgraph DC01 ["DC01.BlaqqSec-lab.local (Windows Server 2022)"]
        K["SysmonDrv.sys<br>(Kernel Driver)"] -->|Captures Syscalls| S["Sysmon64.exe<br>(User-Mode Service)"]
        S -->|Applies Schema v4.50| X["sysmonconfig-export.xml<br>(SwiftOnSecurity Rules)"]
        X -->|Writes Filtered Events| EV["Microsoft-Windows-Sysmon/Operational<br>(Event IDs 1, 3, 7, 8, 10, 11, 22)"]
    end

    subgraph NextPhase ["Next Phase: SIEM Ingestion"]
        UF["Splunk Universal Forwarder"] -->|TCP 9997| IDX["Ubuntu Splunk Enterprise<br>(index=sysmon)"]
    end

    EV -.->|Forwarded by| UF
```

---

## 3. Step-by-Step Implementation

> **Automation Scripts Available:** Reusable PowerShell scripts for staging, deployment, and verification are included in [`scripts/`](scripts/).

### Step 3.1: Stage Sysmon Binaries & Configuration Baseline

Create a dedicated tooling directory (`C:\Tools\Sysmon`) and stage both `Sysmon.zip` and `sysmonconfig-export.xml`.

#### Option A: Online Automated Download (PowerShell Admin)
```powershell
# 1. Create staging directory
New-Item -Path "C:\Tools\Sysmon" -ItemType Directory -Force
Set-Location "C:\Tools\Sysmon"

# 2. Enforce TLS 1.2 and download Sysmon + SwiftOnSecurity baseline config
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Invoke-WebRequest -Uri "https://download.sysinternals.com/files/Sysmon.zip" -OutFile "Sysmon.zip"
Invoke-WebRequest -Uri "https://raw.githubusercontent.com/SwiftOnSecurity/sysmon-config/master/sysmonconfig-export.xml" -OutFile "sysmonconfig-export.xml"

# 3. Record SHA256 file hashes for integrity verification
Get-FileHash -Path ".\Sysmon.zip", ".\sysmonconfig-export.xml" -Algorithm SHA256 | Format-Table -AutoSize
```

#### Option B: Offline Transfer (Isolated / Air-Gapped Lab Network)
If `DC01` operates inside an isolated VirtualBox `NatNetwork` or `Internal` segment without outbound internet access:
1. Download `Sysmon.zip` and `sysmonconfig-export.xml` on the host workstation.
2. Verify checksums locally via `Get-FileHash` before transfer.
3. Copy both files into `C:\Tools\Sysmon` on `DC01` via Shared Folders, RDP clipboard, or ISO mount.

---

### Step 3.2: Extract Archive & Inspect Configuration Schema

Extract `Sysmon.zip` into the staging folder and verify the SwiftOnSecurity XML schema version before installation:

```powershell
Set-Location "C:\Tools\Sysmon"
Expand-Archive -Path ".\Sysmon.zip" -DestinationPath "C:\Tools\Sysmon" -Force

# Confirm schema version in sysmonconfig-export.xml (Expected: 4.50)
Select-String -Path ".\sysmonconfig-export.xml" -Pattern "schemaversion"
```

---

### Step 3.3: Install `Sysmon64` Service & `SysmonDrv` Kernel Driver

Run an **elevated PowerShell** prompt inside `C:\Tools\Sysmon` to accept the Sysinternals EULA and apply the SwiftOnSecurity configuration:

```powershell
.\Sysmon64.exe -accepteula -i .\sysmonconfig-export.xml
```

Expected installation actions performed automatically by `Sysmon64.exe`:
* Copies executable to `C:\Windows\Sysmon64.exe` and installs the `Sysmon64` service (`Automatic` startup).
* Installs and loads the kernel driver `SysmonDrv` (`C:\Windows\SysmonDrv.sys`).
* Registers the `Microsoft-Windows-Sysmon/Operational` event channel and applies Schema `v4.50` rules.

---

### Step 3.4: Verify Service, Driver & Active Configuration

Confirm that both user-mode and kernel-mode components are running cleanly:

```powershell
# Check user-mode service status
Get-Service -Name Sysmon64 | Format-Table Name, Status, StartType -AutoSize

# Check kernel driver status
sc.exe query SysmonDrv

# Print active configuration hash & schema loaded by Sysmon
C:\Windows\Sysmon64.exe -c
```

---

### Step 3.5: Reconnaissance Simulation & Event ID `1` Validation

Simulate basic host discovery (`whoami` — **MITRE ATT&CK T1033: System Owner/User Discovery**) from `DC01` and validate that Sysmon immediately records full execution metadata:

```powershell
# 1. Execute benign discovery command
whoami

# 2. Query the latest Event ID 1 (Process Create) from Microsoft-Windows-Sysmon/Operational
Get-WinEvent -FilterHashtable @{
    LogName = 'Microsoft-Windows-Sysmon/Operational'
    Id      = 1
} -MaxEvents 5 | Select-Object TimeCreated, Message | Format-List
```

#### Key Telemetry Fields Verified in Event Viewer
* **Path:** `Applications and Services Logs` $\rightarrow$ `Microsoft` $\rightarrow$ `Windows` $\rightarrow$ `Sysmon` $\rightarrow$ `Operational`
* **Verified Event ID `1` Attributes:**
  * `UtcTime` & `ProcessGuid` (globally unique tracking ID for cross-event correlation)
  * `Image`: `C:\Windows\System32\whoami.exe`
  * `CommandLine`: `whoami`
  * `CurrentDirectory` & `User`: `BLAQQSEC-LAB\Administrator` (or active session identity)
  * `ParentImage` & `ParentCommandLine` (links `whoami.exe` back to `powershell.exe` / `cmd.exe`)
  * `Hashes`: Cryptographic binary digests (`SHA256` / `MD5` / `IMPHASH`)

---

## 4. Monitored Sysmon Event IDs & Detection Value

| Sysmon Event ID | Event Name | Security & Threat Hunting Value |
| :---: | :--- | :--- |
| **`1`** | Process Creation | Captures full command-line arguments, parent-child ancestry, and binary hashes (LotL, PowerShell abuse) |
| **`3`** | Network Connection | Attributes outbound TCP/UDP connections directly to the originating process binary |
| **`7`** | Image Loaded | Tracks suspicious DLL loads and unsigned modules |
| **`8`** | CreateRemoteThread | Detects cross-process code injection techniques |
| **`10`** | ProcessAccess | Surfaces unauthorized memory read attempts against `lsass.exe` (Credential Dumping) |
| **`11`** | FileCreate | Logs payload drops in `Temp`, `Public`, or startup directories |
| **`12 / 13 / 14`** | Registry Events | Identifies persistence mechanisms (`Run` keys, service modifications) |
| **`22`** | DNS Query | Reveals C2 domain resolution and DGA activity tied to the querying executable |

---

## 5. Verification Evidence & Telemetry Walkthrough

All deployment, service validation, and Event ID `1` telemetry captures below were verified live on **`DC01.BlaqqSec-lab.local`**.

### 5.1 Sysmon64 Installation & Driver Registration
* Installed `Sysmon v15.3` (Schema `4.50`) using `.\Sysmon64.exe -accepteula -i sysmonconfig-export.xml`.
* Registered ETW manifest, deployed `C:\Windows\sysmon64.exe` and `C:\Windows\SysmonDrv.sys` (altitude `385201`), and applied the `435,224`-byte configuration baseline (`options=0x5, check_revocation=1, dns_lookup=1`).

![Sysmon64 Installation and SysmonDrv Registration](screenshots/01_sysmon_install.png)

### 5.2 User-Mode Service State Validation
* Confirmed `sysmon64` service status as **`Running`** via `Get-Service -Name Sysmon64`.

![Sysmon64 Service Running Status](screenshots/02_sysmon_service_running.png)

### 5.3 Reconnaissance Simulation (`whoami` — MITRE ATT&CK `T1033`)
* Launched Event Viewer (`eventvwr.msc`) and simulated local/domain identity discovery with `whoami` (`blaqqsec-lab\administrator`).

![Whoami Reconnaissance Simulation](screenshots/03_recon_whoami_simulation.png)

### 5.4 Event Viewer Telemetry Verification (`Event ID 1` & `Event ID 22`)
* Verified live logging inside **`Microsoft-Windows-Sysmon/Operational`** (`66` operational events captured, including **Event ID `1` Process Create** and **Event ID `22` DNS Query**).
* Confirmed Event ID `1` details for `whoami.exe`:
  * **Computer:** `DC01.BlaqqSec-lab.local`
  * **UtcTime:** `2026-12-14 10:50:51.778`
  * **ProcessGuid:** `{6a3db703-ca0b-6b1f-c701-000000002000}` | **ProcessId:** `2700`
  * **Image:** `C:\Windows\System32\whoami.exe` | **CommandLine:** `"C:\Windows\system32\whoami.exe"`

![Sysmon Operational Event ID 1 Process Create](screenshots/04_event_viewer_sysmon_eid1.png)

---

## 6. Repository Structure

```text
sysmon-dc01-endpoint-telemetry/
├── README.md                                  # Architecture, deployment runbook, and verification guide
├── LICENSE                                    # MIT License
├── .gitignore                                 # Excludes downloaded binaries, archives, and raw EVTX logs
├── push_to_github.bat                         # One-click Git initialization and GitHub sync helper
├── docs/
│   └── TELEMETRY_VALIDATION_CHECKLIST.md      # Pre-Splunk validation checklist for DC01
├── scripts/
│   ├── 01_stage_and_verify_sysmon.ps1         # Stages Sysmon.zip + SwiftOnSecurity XML and verifies SHA256
│   ├── 02_install_and_verify_sysmon.ps1       # Installs Sysmon64 + SysmonDrv and validates service state
│   └── 03_query_sysmon_events.ps1             # Queries recent Sysmon Event IDs 1, 3, and 22 cleanly via CLI
└── screenshots/
    ├── 01_sysmon_install.png                  # Sysmon64 + SysmonDrv installation and config load proof
    ├── 02_sysmon_service_running.png          # Get-Service Sysmon64 Running verification
    ├── 03_recon_whoami_simulation.png         # PowerShell whoami reconnaissance execution
    └── 04_event_viewer_sysmon_eid1.png        # Event Viewer Event ID 1 telemetry for whoami.exe
```

---

## 7. Next Engineering Phase

With kernel-level telemetry operational on `DC01`, the next milestone in the **Enterprise AD & SIEM Detection Lab** connects `DC01` and the domain-joined Windows 11 workstation to centralized **Splunk Enterprise**:
1. Deploy **Splunk Universal Forwarder** onto `DC01` and the Windows 11 endpoint.
2. Configure `inputs.conf` (`WinEventLog://Microsoft-Windows-Sysmon/Operational` $\rightarrow$ `index = sysmon`).
3. Enable Advanced Audit Policies via `gpmc.msc` (`4624`, `4625`, `4768`, `4769`, `4771`, `4728`).
4. Build baseline SPL detection queries and real-time alerting for password spraying, privilege escalation, and lateral movement.

---

**Author:** Qazeem Samsudeen Temitope ([GitHub](https://github.com/qazeemsamshudeen-web) | [LinkedIn](https://www.linkedin.com/in/qazeem-samshudeen-94b314398/))
