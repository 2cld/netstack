#Requires -RunAsAdministrator

# For one-time
# Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass 
# .\Disable-Defender.ps1

# For all time (not recomended)
# Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned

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