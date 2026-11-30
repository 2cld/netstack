Here is an expanded, edition-agnostic PowerShell script (Debloat-Win11-Full.ps1) designed to work cleanly on both Windows 11 Home and Pro.
Because Windows 11 Home ignores several Group Policy registry paths (such as CloudContent), this script pairs policy keys with direct User-level ContentDeliveryManager keys, Scheduled Task disabling, and Windows Service trimming so the changes stick regardless of edition.

What Phase 2 Adds (Services, Telemetry & Background Tasks)

• Telemetry & Diagnostics: Disables Connected User Experiences and Telemetry (DiagTrack), WAP Push Routing (dmwappushservice), and sets diagnostic data to the lowest allowable level (AllowTelemetry = 0).
• Edge Background Bloat: Stops Microsoft Edge from pre-launching at boot, running background extensions when closed, and kills its auto-update scheduled tasks (MicrosoftEdgeUpdateTaskMachine*). (Edge itself remains intact as a fallback browser.)
• Widgets, Copilot & Recall: Disables the taskbar Widgets service/feeds, Copilot button/policies, and Windows Recall AI snapshots.
• Home-Compatible Ad Blockers: Directly disables silent app installs, Start menu suggestions, lock screen tips, and consumer cloud content in HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager.
• Safe Service Trimming: Disables non-essential background services (SysMain/Superfetch, Retail Demo, Maps Broker, WerSvc/Error Reporting, Xbox services) while keeping Windows Update, Defender, Networking, Audio, and Bluetooth intact.

Complete Windows 11 Minimal Script (Debloat-Win11-Full.ps1)

Save this as Debloat-Win11-Full.ps1 and execute it in PowerShell (Admin) after running 

```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force.
```

- Debloat-Win11-Full.ps1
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

Use code with caution.

Important Notes Before Running

• Windows Search (WSearch): I included WSearch in $ServicesToDisable to eliminate background disk indexing. If you frequently search for local files inside File Explorer or Outlook, delete "WSearch", from the $ServicesToDisable array before running.
• Xbox Services: Disabling the four Xbox services stops background gaming hooks completely. If you ever play PC Game Pass titles or use Xbox controller wireless adapters on that machine, remove the Xbox* entries.
• Home vs. Pro: On Pro, the HKLM:\SOFTWARE\Policies\... keys are strictly enforced by the OS. On Home, Windows enforces a subset of those policy keys while the HKCU and service-level blocks handle the rest—giving you virtually identical results across both editions.
If you'd like to customize this further, let me know:
• Whether you need Remote Desktop (RDP), Hyper-V, or WSL left untouched (they are currently safe, though Home doesn't support hosting RDP natively)
• If you want a restore/revert script generated alongside this in case you ever need to re-enable a specific service
I can provide a matching rollback script or adjust the service list.
