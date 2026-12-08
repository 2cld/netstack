
#Requires -RunAsAdministrator

# Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass 
# .\Cleanup-Win11.ps1

# For all time (not recomended)
# Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned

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