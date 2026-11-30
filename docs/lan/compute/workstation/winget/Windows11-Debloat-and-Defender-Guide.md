# Windows 11 Minimal Debloat & Defender Guide

A complete guide and PowerShell automation suite for stripping pre-installed bloatware, provisioned apps, background services, telemetry, and Microsoft Defender real-time scanning on **Windows 11 Home and Pro**.

---

## 1. Execution Prerequisites

Before running any local PowerShell scripts:
1. Right-click the **Start** button and select **Terminal (Admin)** or **PowerShell (Admin)**.
2. Allow local script execution for the current session:
   ```powershell
   Set-ExecutionPolicy Bypass -Scope Process -Force
   ```

---

## 2. Full Windows 11 Debloat Script (`Debloat-Win11-Full.ps1`)

This script removes bloatware via `winget` and `AppxPackage`, strips provisioned packages so they do not return for new users, applies Home- and Pro-compatible registry policies (disabling Copilot, Recall, Widgets, and silent app installs), and disables non-essential background services and scheduled tasks.

### Preserved System Components
* Microsoft Store & App Installer (`winget`)
* Windows Terminal, Notepad, Calculator, Snipping Tool, and Photos
* Core runtimes (`.NET`, `VCLibs`, `UI.Xaml`, `WebView2`)
* Core networking, audio, Bluetooth, and Windows Update services

### Script Contents

```powershell
#Requires -RunAsAdministrator

Write-Host "=== Phase 1: Removing Bloatware & Provisioned Apps ===" -ForegroundColor Cyan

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

Write-Host "`n=== Phase 2: Disabling Telemetry, Ads, Copilot, Recall & Edge Background ===" -ForegroundColor Cyan

function Set-RegKey {
    param([string]$Path, [string]$Name, $Value, [string]$Type = "DWord")
    if (!(Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type -Force
}

# 1. Telemetry & Activity History (Works on Home & Pro)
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
Set-RegKey "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "TaskbarDa" 0 # Hide Widgets
Set-RegKey "HKCU:\Software\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions" 1

# 4. Stop Microsoft Edge Background Startup & Boost
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Edge" "StartupBoostEnabled" 0
Set-RegKey "HKLM:\SOFTWARE\Policies\Microsoft\Edge" "BackgroundModeEnabled" 0

Write-Host "`n=== Phase 3: Disabling Non-Essential Services & Scheduled Tasks ===" -ForegroundColor Cyan

# Safe-to-disable background services
$ServicesToDisable = @(
    "DiagTrack",          # Connected User Experiences and Telemetry
    "dmwappushservice",   # Device Management Wireless Application Protocol
    "SysMain",            # Superfetch (unnecessary on modern NVMe/SSD systems)
    "WSearch",            # Windows Search Indexer (remove from list if you rely on fast file search)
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

# Telemetry & Edge Update Scheduled Tasks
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

# Disable Edge Updater Tasks via wildcard
Get-ScheduledTask -TaskName "MicrosoftEdgeUpdateTaskMachine*" -ErrorAction SilentlyContinue | Disable-ScheduledTask | Out-Null

Write-Host "`nAll phases complete! Please reboot your PC to apply all service and policy changes." -ForegroundColor Green
```

### Script Notes
* **Windows Search (`WSearch`):** Remove `"WSearch",` from `$ServicesToDisable` if you rely on instant local file indexing in File Explorer.
* **Xbox Services:** Remove the `Xbox*` entries if you play PC Game Pass titles or use wireless Xbox controller adapters.

---

## 3. Disabling Microsoft Defender Antivirus

Windows protects Microsoft Defender (`WinDefend` / `MsMpEng.exe`) with Tamper Protection. Choose either of the two approaches below to stop it from running continuously.

### Method A: Install a Lightweight Third-Party Antivirus (Cleanest)
Windows Security Center automatically suspends Microsoft Defender's real-time scanning engine whenever another registered antivirus is installed and active.

### Method B: Permanently Disable Defender Without Third-Party AV

#### Step 1: Turn Off Tamper Protection (Manual GUI Step)
Microsoft blocks scripts from modifying Tamper Protection programmatically.
1. Open the Start Menu, search for **Windows Security**, and open it.
2. Navigate to **Virus & threat protection** -> **Manage settings** (under *Virus & threat protection settings*).
3. Toggle **Tamper Protection** to **Off** (and toggle **Real-time protection** to **Off**).

#### Step 2: Apply Defender Disable Policies (PowerShell Admin)
Run the following commands in **PowerShell (Admin)** after turning off Tamper Protection:

```powershell
#Requires -RunAsAdministrator

$DefenderPolicy = "HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender"
$RealTimePolicy = "$DefenderPolicy\Real-Time Protection"

if (!(Test-Path $DefenderPolicy)) { New-Item -Path $DefenderPolicy -Force | Out-Null }
if (!(Test-Path $RealTimePolicy)) { New-Item -Path $RealTimePolicy -Force | Out-Null }

# Disable Windows Defender & Real-Time Monitoring
Set-ItemProperty -Path $DefenderPolicy -Name "DisableAntiSpyware" -Value 1 -Type DWord -Force
Set-ItemProperty -Path $RealTimePolicy -Name "DisableRealtimeMonitoring" -Value 1 -Type DWord -Force
Set-ItemProperty -Path $RealTimePolicy -Name "DisableBehaviorMonitoring" -Value 1 -Type DWord -Force
Set-ItemProperty -Path $RealTimePolicy -Name "DisableOnAccessProtection" -Value 1 -Type DWord -Force
Set-ItemProperty -Path $RealTimePolicy -Name "DisableScanOnRealtimeEnable" -Value 1 -Type DWord -Force

Write-Host "Defender policies applied. Reboot to complete." -ForegroundColor Yellow
```

#### Step 3: Optional — Disable `WinDefend` Service in Safe Mode
On newer Windows 11 builds (24H2/25H2+), `MsMpEng.exe` may continue idling after a reboot even with `DisableAntiSpyware` set. To stop the service completely:
1. Hold **Shift** while clicking **Restart** in the Start Menu -> **Troubleshoot** -> **Advanced options** -> **Startup Settings** -> **Restart** -> press **4** (or **F4**) to enter **Safe Mode**.
2. Open **PowerShell (Admin)** in Safe Mode and run:
   ```powershell
   Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\WinDefend" -Name "Start" -Value 4 -Type DWord
   ```
3. Reboot normally. Windows Firewall (`mpssvc`) remains active while `MsMpEng.exe` stays disabled.

> **Caveat:** Major Windows feature updates may occasionally reset Tamper Protection back to **On** and re-enable `WinDefend`, requiring you to repeat Steps 1–3.

## Cleanup
When you strip out provisioned apps and disable features, Windows still holds onto superseded WinSxS component files, installer caches, and reserved disk allocations. Running a single PowerShell cleanup pass clears these out cleanly.

### Post-Debloat Disk Cleanup Script (Cleanup-Win11.ps1)

```powershell

#Requires -RunAsAdministrator

Write-Host "Starting Post-Debloat Disk Cleanup..." -ForegroundColor Cyan

# 1. Deep WinSxS Component Store Cleanup (Removes superseded Windows Update & feature files)
Write-Host "Cleaning WinSxS Component Store (this may take a few minutes)..." -ForegroundColor Yellow
Dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase

# 2. Clear Windows Update Download Cache
Write-Host "Clearing Windows Update SoftwareDistribution cache..." -ForegroundColor Yellow
Stop-Service -Name wuauserv, bits -Force -ErrorAction SilentlyContinue
Remove-Item -Path "$env:SystemRoot\SoftwareDistribution\Download\*" -Recurse -Force -ErrorAction SilentlyContinue
Start-Service -Name wuauserv, bits -ErrorAction SilentlyContinue

# 3. Clear System & User Temp Folders + Delivery Optimization Cache
Write-Host "Purging Temp and Delivery Optimization caches..." -ForegroundColor Yellow
Remove-Item -Path "$env:TEMP\*" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path "$env:SystemRoot\Temp\*" -Recurse -Force -ErrorAction SilentlyContinue
Delete-DeliveryOptimizationCache -Force -ErrorAction SilentlyContinue

# 4. Disable Reserved Storage (~7 GB saved)
Write-Host "Disabling Windows Reserved Storage..." -ForegroundColor Yellow
Dism.exe /Online /Set-ReservedStorageState /State:Disabled

# 5. Disable Hibernation & Delete hiberfil.sys (Saves 40%–75% of total RAM size)
Write-Host "Disabling Hibernation (removes hiberfil.sys)..." -ForegroundColor Yellow
powercfg.exe /hibernate off

# 6. Empty Recycle Bin across all drives
Clear-RecycleBin -Force -ErrorAction SilentlyContinue

Write-Host "Disk cleanup complete!" -ForegroundColor Green
```

What Each Step Reclaims & Key Caveats

| Cleanup Target	| Space Saved	| Caveat / Impact |
|---|---|---|
| DISM /ResetBase	| 2 GB – 8+ GB	| Removes older versions of updated system components. You will not be able to uninstall past Windows cumulative updates after running this. |
| hiberfil.sys (powercfg /hibernate off)	| 4 GB – 32+ GB	| Completely removes the hibernation file (scales with installed RAM). Also disables Windows Fast Startup, which is generally desirable on modern SSDs. |
| Reserved Storage (Set-ReservedStorageState)	| ~7 GB	| Frees the hidden space Windows locks away for future feature updates. |
| Update & Temp Caches	| 1 GB – 10 GB	| Safe to purge anytime; Windows recreates folders as needed. |

### Compact OS

Optional: CompactOS Compression (For Small SSDs / VMs)

If you are building a minimal VM image or running on a smaller drive and want to shrink the OS footprint by an additional 2 GB to 4 GB with negligible CPU impact on modern processors, run:

```powershell
compact.exe /CompactOS:always
```

```powershell
Optimize-Volume
```

```powershell
sdelete
```

If you'd like to include this in your documentation or push the footprint even smaller, let me know:
• Whether you want this cleanup phase appended to your Windows11-Debloat-and-Defender-Guide.md runbook
• If this image is headed for a VM template / disk export (where zeroing free space with sdelete or Optimize-Volume helps shrink .vhdx or .qcow2 file sizes)
I can generate an updated Markdown runbook or provide the VM disk-shrinking commands.
