[edit](https://github.com/2cld/netstack/edit/master/docs/lan/compute/hyper-v/hv-ubuntu-template.md) or [../hyper-v](./) or [../../compute](../)

# Hyper-V template: Ubuntu 24.04 test VM

A clean, revertable Ubuntu 24.04 guest on a physical Hyper-V host (the CyberTruck). Rules, sizes and
verification are in [vm-baseline](../vm-baseline.md). Generalized from the build log
[docker-hyperv](../docker/docker-hyperv.md) (nsUb2404hv, which stays as the record of that build).
Issue: [#49](https://github.com/2cld/netstack/issues/49).

**Status: not yet followed on the CyberTruck.** Every step is *(unverified)* until it has been.
After the first run, record the date, Ubuntu point release and any step that differed, then remove
this note.

## Prerequisites

- Windows host with the Hyper-V role ([hyper-v README](./README.md)), an administrator PowerShell.
- An Ubuntu 24.04 Server ISO in `D:\vmhv\iso\`.
- An external virtual switch bound to the LAN adapter (see
  [hv-win11-template](./hv-win11-template.md#prerequisites)).
- An SSH public key to install for `tester`.

## 1. Create the VM

```powershell
$vm     = "ub2404-ct"
$dir    = "D:\vmhv\$vm"
$iso    = "D:\vmhv\iso\ubuntu-24.04-live-server-amd64.iso"   # use the real file name
$switch = "lan-external"

New-VM -Name $vm -Generation 2 -MemoryStartupBytes 4GB `
  -NewVHDPath "$dir\$vm.vhdx" -NewVHDSizeBytes 32GB -SwitchName $switch -Path $dir
Set-VMProcessor -VMName $vm -Count 2
Set-VMMemory   -VMName $vm -DynamicMemoryEnabled $false
Set-VMFirmware -VMName $vm -SecureBootTemplate MicrosoftUEFICertificateAuthority
Add-VMDvdDrive -VMName $vm -Path $iso
Set-VMFirmware -VMName $vm -FirstBootDevice (Get-VMDvdDrive -VMName $vm)
Enable-VMIntegrationService -VMName $vm -Name "Guest Service Interface"
```

Generation 2 with Secure Boot needs the `MicrosoftUEFICertificateAuthority` template, because the
default Windows template rejects Ubuntu's boot loader. For KVM or Docker-in-VM tests, stop the VM
and add `Set-VMProcessor -VMName $vm -ExposeVirtualizationExtensions $true`
([hv-nestedvm](./hv-nestedvm.md)).

## 2. Install Ubuntu

```powershell
Start-VM -Name $vm
vmconnect.exe localhost $vm
```

In the installer: language, keyboard, Ubuntu Server (not minimized), the default network (DHCP), no
proxy, the default mirror, the default storage layout (LVM is fine, do not encrypt), name `ub2404-ct`, user `tester`,
and **Install OpenSSH server** with your key imported or pasted. Skip the featured snaps. When it
asks, remove the install medium and press Enter.

## 3. Prepare and verify

```bash
sudo apt-get update && sudo apt-get -y upgrade
sudo apt-get install -y linux-cloud-tools-virtual linux-tools-virtual
sudo systemctl is-active ssh
```

`linux-cloud-tools-virtual` provides the Hyper-V key-value and VSS daemons. Without it the host shows
the Key-Value Pair Exchange and VSS services as "No Contact", as seen on nsUb2404hv in
[docker-hyperv](../docker/docker-hyperv.md). Reboot, then check from the host:

```powershell
Get-VMIntegrationService -VMName $vm
Get-VMNetworkAdapter -VMName $vm | Select-Object -ExpandProperty IPAddresses
```

Run the Ubuntu checks from [vm-baseline](../vm-baseline.md#verification). Remove the ISO:
`Get-VMDvdDrive -VMName $vm | Set-VMDvdDrive -Path $null`.

## 4. Take the `clean-install` checkpoint

```bash
sudo shutdown -h now
```

```powershell
Checkpoint-VM -Name $vm -SnapshotName "clean-install"
Get-VMCheckpoint -VMName $vm
```

## 5. Use it, and reset to clean

```powershell
Start-VM -Name $vm
# ... test ...
Stop-VM -Name $vm -TurnOff
Restore-VMCheckpoint -VMName $vm -Name "clean-install" -Confirm:$false
```

## Notes

- Give the VM a DHCP reservation from its MAC address: `Get-VMNetworkAdapter -VMName $vm`.
- Delete the VM: `Remove-VM -Name $vm -Force`, then delete `D:\vmhv\<vm>`.
- Checkpoint merge problems: [hv-checkpoint-merge](./hv-checkpoint-merge.md).

## Related

- [vm-baseline](../vm-baseline.md), [hv-win11-template](./hv-win11-template.md)
