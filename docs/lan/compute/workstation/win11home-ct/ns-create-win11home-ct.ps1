$vm     = "win11home-ct"
$dir    = "D:\vmhv\$vm"
$iso    = "D:\cfops-installs\ios-os\Win11_24H2_English_x64.iso"      # use the real file name
$switch = "External"

Write-Output $vm
Write-Output $dir
Write-Output $iso
Write-Output $switch

<# comment block #>
New-VM -Name $vm -Generation 2 -MemoryStartupBytes 8GB -NewVHDPath "$dir\$vm.vhdx" -NewVHDSizeBytes 64GB -SwitchName $switch -Path $dir
Set-VMProcessor -VMName $vm -Count 4 -ExposeVirtualizationExtensions $true
Set-VMMemory   -VMName $vm -DynamicMemoryEnabled $false
Set-VMFirmware -VMName $vm -EnableSecureBoot On
Set-VMKeyProtector -VMName $vm -NewLocalKeyProtector
Enable-VMTPM -VMName $vm
Add-VMDvdDrive -VMName $vm -Path $iso
Set-VMFirmware -VMName $vm -FirstBootDevice (Get-VMDvdDrive -VMName $vm)
Enable-VMIntegrationService -VMName $vm -Name "Guest Service Interface"

<#
Write-Output "ghadmin - Time2Invest"
Write-Output "pet - blaze"
Write-Output "old cousin - candy"
Write-Output "school - wmu"

Write-Output "The End"
#>

# https://github.com/massgravel/Microsoft-Activation-Scripts/blob/master/README.md
# irm https://get.activated.win | iex

Write-Output "The End"