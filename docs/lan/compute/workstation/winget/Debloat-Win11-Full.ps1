#Requires -RunAsAdministrator
# Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass 
# .\Debloat-Win11-Full.ps1

# For all time (not recomended)
# Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned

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