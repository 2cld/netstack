# Windows 11 Minimal Debloat, Defender, Cleanup & VM Shrinking Guide

A complete, edition-agnostic runbook for stripping bloatware, disabling background services, permanently turning off Microsoft Defender, reclaiming disk space, and shrinking virtual machine disk images on **Windows 11 Home and Pro**.

---

## Prerequisites & Execution Policy

1. Open **Terminal (Admin)** or **PowerShell (Admin)** (`Win + X` → **Terminal (Admin)**).
2. Allow local script execution for the current session:
   ```powershell
   Set-ExecutionPolicy Bypass -Scope Process -Force
   ```

---

## Phase 1: Full Windows 11 Debloat Script (`Debloat-Win11-Full.ps1`)

This script works on both **Windows 11 Home and Pro** by combining `winget`, `AppxPackage` / `AppxProvisionedPackage` removal, Policy keys, User-level `ContentDeliveryManager` flags, Services, and Scheduled Tasks.

### What Remains Intact
* Microsoft Store & App Installer (`winget`)
* Windows Terminal, Notepad, Calculator, Snipping Tool, Photos
* Core system runtimes (`.NET`, `VCLibs`, `UI.Xaml`, `WebView2`) & Xbox Identity Provider
* Windows Update, Networking, Audio, Bluetooth, RDP, Hyper-V, and WSL

```powershell
#Requires -RunAsAdministrator

Write-Host "=== Phase 1A: Removing Bloatware & Provisioned Apps ===" -ForegroundColor Cyan

$WingetApps = @(
    "Microsoft.OneDrive",
    "Microsoft.Teams",
    "Microsoft.Edge.GameAssist"
)

foreach ($App in $WingetApps) {
    Write-Host "Uninstalling via Winget: $App" -ForegroundColor Yellow
    winget uninstall --id $App --silent --accept-source-agreements 2>$null
}

$Bloatware = @(
    "*Clipchamp*", "*BingNews*", "*BingWeather*", "*BingSearch*",
    "*GetHelp*", "*Getstarted*", "*Microsoft3DViewer*", "*MicrosoftOfficeHub*",
    "*MicrosoftSolitaireCollection*", "*MicrosoftStickyNotes*", "*MixedReality.Portal*",
    "*People*", "*PowerAutomateDesktop*", "*SkypeApp*", "*Todos*",
    "*WindowsAlarms*", "*WindowsCamera*", "*windowscommunicationsapps*",
    "*WindowsFeedbackHub*", "*WindowsMaps*", "*WindowsSoundRecorder*",
    "*YourPhone*", "*ZuneMusic*", "*ZuneVideo*", "*XboxApp*", "*Xbox.TCUI*",
    "*XboxGameOverlay*", "*XboxGamingOverlay*", "*XboxSpeechToTextOverlay*",
    "*Copilot*", "*OutlookForWindows*", "*WebExperience*", # Widgets
    "*Microsoft.549981C3F5F10*" # Cortana
)

foreach ($Pattern in $Bloatware) {
    Get-AppxPackage -Name $Pattern -AllUsers | ForEach-Object {
        Write-Host "Removing AppxPackage: $($_.Name)" -ForegroundColor Gray
        Remove-AppxPackage -Package $_.PackageFullName -AllUsers -ErrorAction SilentlyContinue
    }
    Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -like $Pattern } | ForEach-Object {
        Write-Host "Stripping Provisioned: $($_.DisplayName)" -ForegroundColor DarkYellow
        Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue | Out-Null
    }
}

Write-Host "`n=== Phase 1B: Disabling Telemetry, Ads, Copilot, Recall & Edge Background ===" -ForegroundColor Cyan

function Set-RegKey {
    param([string]$Path, [string]$Name, $Value, [string]$Type = "DWord")
    if (!(Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type -Force
}

# 1. Telemetry & Activity History (Home & Pro)
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection" "AllowTelemetry" 0
Set-RegKey "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection" "AllowTelemetry" 0
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" "EnableActivityFeed" 0
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" "PublishUserActivities" 0
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" "UploadUserActivities" 0

# 2. Consumer Features & Home-Compatible ContentDeliveryManager Flags
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableWindowsConsumerFeatures" 1
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableTailoredExperiencesWithDiagnosticData" 1

$CDM = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
$CDMFlags = @(
    "ContentDeliveryAllowed", "FeatureManagementEnabled", "OemPreInstalledAppsEnabled",
    "PreInstalledAppsEnabled", "PreInstalledAppsEverEnabled", "SilentInstalledAppsEnabled",
    "SoftLandingEnabled", "SubscribedContent-338388Enabled", "SubscribedContent-338389Enabled",
    "SubscribedContent-338393Enabled", "SubscribedContent-353694Enabled", "SubscribedContent-353696Enabled",
    "SystemPaneSuggestionsEnabled"
)
foreach ($Flag in $CDMFlags) {
    Set-RegKey $CDM $Flag 0
}

# 3. Disable Copilot, Windows Recall, Widgets & Bing Start Search
Set-RegKey "HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot" "TurnOffWindowsCopilot" 1
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot" "TurnOffWindowsCopilot" 1
Set-RegKey "HKCU:\Software\Policies\Microsoft\Windows\WindowsAI" "DisableAIDataAnalysis" 1
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "DisableAIDataAnalysis" 1
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Dsh" "AllowNewsAndInterests" 0
Set-RegKey "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "TaskbarDa" 0
Set-RegKey "HKCU:\Software\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions" 1

# 4. Stop Microsoft Edge Background Startup & Boost
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Edge" "StartupBoostEnabled" 0
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Edge" "BackgroundModeEnabled" 0

Write-Host "`n=== Phase 1C: Disabling Non-Essential Services & Scheduled Tasks ===" -ForegroundColor Cyan

$ServicesToDisable = @(
    "DiagTrack",          # Connected User Experiences and Telemetry
    "dmwappushservice",   # Device Management Wireless Application Protocol
    "SysMain",            # Superfetch (unnecessary on SSD/NVMe)
    "WSearch",            # Windows Search Indexer (remove if fast file search is needed)
    "MapsBroker",         # Downloaded Maps Manager
    "RetailDemo",         # Retail Demo Service
    "WerSvc",             # Windows Error Reporting
    "XblAuthManager",     # Xbox Live Auth Manager
    "XblGameSave",        # Xbox Live Game Save
    "XboxNetApiSvc",      # Xbox Live Networking Service
    "XboxGipSvc"          # Xbox Accessory Management
)

foreach ($Svc in $ServicesToDisable) {
    if (Get-Service -Name $Svc -ErrorAction SilentlyContinue) {
        Write-Host "Disabling Service: $Svc" -ForegroundColor Gray
        Stop-Service -Name $Svc -Force -ErrorAction SilentlyContinue
        Set-Service -Name $Svc -StartupType Disabled -ErrorAction SilentlyContinue
    }
}

$TasksToDisable = @(
    "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser",
    "\Microsoft\Windows\Application Experience\ProgramDataUpdater",
    "\Microsoft\Windows\Autochk\Proxy",
    "\Microsoft\Windows\Customer Experience Improvement Program\Consolidator",
    "\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip",
    "\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector",
    "\Microsoft\Windows\Feedback\Siuf\DmClient",
    "\Microsoft\Windows\Maps\MapsUpdateTask"
)

foreach ($Task in $TasksToDisable) {
    Disable-ScheduledTask -TaskName $Task -ErrorAction SilentlyContinue | Out-Null
}

Get-ScheduledTask -TaskName "MicrosoftEdgeUpdateTaskMachine*" -ErrorAction SilentlyContinue | Disable-ScheduledTask | Out-Null

Write-Host "`nDebloat complete! Reboot before proceeding to Cleanup." -ForegroundColor Green
```

---

## Phase 2: Permanently Disable Microsoft Defender Antivirus

> **Note:** Only disable Defender on isolated labs, kiosks, or systems where a lightweight third-party AV will take over. Windows Firewall (`mpssvc`) remains active.

### Step 1: Disable Tamper Protection (Manual GUI Step)
1. Open **Windows Security** from the Start Menu.
2. Navigate to **Virus & threat protection** → **Manage settings**.
3. Toggle **Tamper Protection** to **Off** and **Real-time protection** to **Off**.

### Step 2: Apply Defender Disable Registry Policies (PowerShell Admin)
```powershell
#Requires -RunAsAdministrator

$DefenderPolicy = "HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender"
$RealTimePolicy = "$DefenderPolicy\Real-Time Protection"

if (!(Test-Path $DefenderPolicy)) { New-Item -Path $DefenderPolicy -Force | Out-Null }
if (!(Test-Path $RealTimePolicy)) { New-Item -Path $RealTimePolicy -Force | Out-Null }

Set-ItemProperty -Path $DefenderPolicy -Name "DisableAntiSpyware" -Value 1 -Type DWord -Force
Set-ItemProperty -Path $RealTimePolicy -Name "DisableRealtimeMonitoring" -Value 1 -Type DWord -Force
Set-ItemProperty -Path $RealTimePolicy -Name "DisableBehaviorMonitoring" -Value 1 -Type DWord -Force
Set-ItemProperty -Path $RealTimePolicy -Name "DisableOnAccessProtection" -Value 1 -Type DWord -Force
Set-ItemProperty -Path $RealTimePolicy -Name "DisableScanOnRealtimeEnable" -Value 1 -Type DWord -Force

Write-Host "Defender policies applied. Reboot to complete." -ForegroundColor Yellow
```

### Step 3: Optional — Disable `WinDefend` Service in Safe Mode
If `MsMpEng.exe` still idles in Task Manager after rebooting (common on Windows 11 24H2/25H2+):
1. Hold **Shift** + click **Restart** → **Troubleshoot** → **Advanced options** → **Startup Settings** → **Restart** → press **4** (or **F4**) for **Safe Mode**.
2. Open **PowerShell (Admin)** and run:
   ```powershell
   Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\WinDefend" -Name "Start" -Value 4 -Type DWord
   ```
3. Reboot normally.

---

## Phase 3: Post-Debloat Disk Cleanup & CompactOS (`Cleanup-Win11.ps1`)

Run this after rebooting from Phase 1 & 2 to purge superseded component store files, update caches, reserved storage, and hibernation files.

| Target | Typical Space Saved | Notes |
| :--- | :--- | :--- |
| **`DISM /ResetBase`** | 2 GB – 8+ GB | Removes superseded update files; prevents uninstalling past cumulative updates. |
| **Hibernation (`hiberfil.sys`)** | 4 GB – 32+ GB | Removes hibernation file (40%–75% of RAM) and disables Fast Startup. |
| **Reserved Storage** | ~7 GB | Reclaims space reserved for future Windows updates. |
| **Update & Temp Caches** | 1 GB – 10 GB | Clears `SoftwareDistribution`, `%TEMP%`, and Delivery Optimization caches. |
| **`CompactOS`** | 2 GB – 4 GB | Compresses OS binaries (takes ~5–20 min on SSDs, 30–60+ min on HDDs). |

```powershell
#Requires -RunAsAdministrator

Write-Host "=== Phase 3: Post-Debloat Disk Cleanup ===" -ForegroundColor Cyan

# 1. Deep WinSxS Component Store Cleanup
Write-Host "Cleaning WinSxS Component Store..." -ForegroundColor Yellow
Dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase

# 2. Clear Windows Update Download Cache
Write-Host "Clearing Windows Update SoftwareDistribution cache..." -ForegroundColor Yellow
Stop-Service -Name wuauserv, bits -Force -ErrorAction SilentlyContinue
Remove-Item -Path "$env:SystemRoot\SoftwareDistribution\Download\*" -Recurse -Force -ErrorAction SilentlyContinue
Start-Service -Name wuauserv, bits -ErrorAction SilentlyContinue

# 3. Clear Temp & Delivery Optimization Caches
Write-Host "Purging Temp and Delivery Optimization caches..." -ForegroundColor Yellow
Remove-Item -Path "$env:TEMP\*" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path "$env:SystemRoot\Temp\*" -Recurse -Force -ErrorAction SilentlyContinue
Delete-DeliveryOptimizationCache -Force -ErrorAction SilentlyContinue

# 4. Disable Reserved Storage (~7 GB saved)
Write-Host "Disabling Windows Reserved Storage..." -ForegroundColor Yellow
Dism.exe /Online /Set-ReservedStorageState /State:Disabled

# 5. Disable Hibernation & Delete hiberfil.sys
Write-Host "Disabling Hibernation (removes hiberfil.sys)..." -ForegroundColor Yellow
powercfg.exe /hibernate off

# 6. Empty Recycle Bin
Clear-RecycleBin -Force -ErrorAction SilentlyContinue

# 7. Optional: Compress OS Binaries (Takes ~5-20 mins on SSD)
Write-Host "Enabling CompactOS compression..." -ForegroundColor Yellow
compact.exe /CompactOS:always

Write-Host "`nCleanup and compression complete!" -ForegroundColor Green
```

### CompactOS Verification & Rollback Commands
* **Check CompactOS status:** `compact.exe /CompactOS:query`
* **Revert CompactOS decompression:** `compact.exe /CompactOS:never`

---

## Phase 4: Shrinking Virtual Machine Disk Images

After cleaning up inside a VM, free blocks must be trimmed or zeroed inside the guest OS before compacting the virtual disk file on the host.

### Step 1: Inside the Windows 11 Guest VM (PowerShell Admin)

1. **Send TRIM/UNMAP hints to the hypervisor:**
   ```powershell
   Optimize-Volume -DriveLetter C -ReTrim -Verbose
   ```
2. **Fallback (If `-ReTrim` is unsupported by the virtual controller):**
   Zero out all free space using Sysinternals `sdelete`:
   ```powershell
   sdelete.exe -z C:
   ```

### Step 2: On the Host Machine (After Shutting Down the VM)

#### Hyper-V (Windows Host — PowerShell Admin)
```powershell
Optimize-VHD -Path "D:\Path\To\YourVM.vhdx" -Mode Full
```

#### Proxmox / QEMU-KVM (Linux Host Shell)
* If **Discard** is enabled on the VM's SCSI disk on ZFS/LVM-thin storage, `Optimize-Volume -ReTrim` reclaims space live.
* To compact a standalone `.qcow2` disk file offline:
  ```bash
  qemu-img convert -O qcow2 original.qcow2 shrunk.qcow2
  ```
