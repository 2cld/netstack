[edit](https://github.com/2cld/netstack/edit/master/docs/lan/compute/hyper-v/hv-win11-template.md) or [../hyper-v](./) or [../../compute](../)

# Hyper-V template: Windows 11 Home or Pro test VM

A clean, revertable Windows 11 guest on a physical Hyper-V host (the CyberTruck). Rules, sizes and
verification are in [vm-baseline](../vm-baseline.md). Issue:
[#49](https://github.com/2cld/netstack/issues/49). First consumer: ho-wip/tte#14 (Windows 11 Home
laptop test with Docker Desktop and WSL2).

**Status: not yet followed on the CyberTruck.** Every step is *(unverified)* until it has been.
After the first run, record the date, Windows build and any step that differed, then remove this note.

Build it on the physical host, not inside another VM such as `nsdockerhv`. Docker Desktop in the guest
already needs one nested level.

## Prerequisites

- Windows host with the Hyper-V role ([hyper-v README](./README.md)), an administrator PowerShell.
- A Windows 11 x64 multi-edition ISO from Microsoft, saved to `D:\vmhv\iso\`. The edition list in
  setup shows Home and Pro.
- An external virtual switch bound to the LAN adapter. List switches: `Get-VMSwitch`. To create one:
  `New-VMSwitch -Name "lan-external" -NetAdapterName "<adapter name>" -AllowManagementOS $true`.
- Free space for the 64 GB disk, plus about the same for the checkpoint.

## 1. Create the VM

Set the variables, then run the block. Use `win11home-ct` for Home or `win11pro-ct` for Pro.

```powershell
$vm     = "win11home-ct"
$dir    = "D:\vmhv\$vm"
$iso    = "D:\vmhv\iso\Win11_x64.iso"      # use the real file name
$switch = "lan-external"

New-VM -Name $vm -Generation 2 -MemoryStartupBytes 8GB `
  -NewVHDPath "$dir\$vm.vhdx" -NewVHDSizeBytes 64GB -SwitchName $switch -Path $dir
Set-VMProcessor -VMName $vm -Count 4 -ExposeVirtualizationExtensions $true
Set-VMMemory   -VMName $vm -DynamicMemoryEnabled $false
Set-VMFirmware -VMName $vm -EnableSecureBoot On
Set-VMKeyProtector -VMName $vm -NewLocalKeyProtector
Enable-VMTPM -VMName $vm
Add-VMDvdDrive -VMName $vm -Path $iso
Set-VMFirmware -VMName $vm -FirstBootDevice (Get-VMDvdDrive -VMName $vm)
Enable-VMIntegrationService -VMName $vm -Name "Guest Service Interface"
```

Why these: Generation 2, Secure Boot and a virtual TPM are Windows 11 requirements. Nested
virtualization needs dynamic memory off. See [hv-nestedvm](./hv-nestedvm.md).

Check before starting:

```powershell
Get-VMProcessor -VMName $vm | Select-Object Count, ExposeVirtualizationExtensions   # 4, True
Get-VMMemory -VMName $vm | Select-Object DynamicMemoryEnabled                      # False
(Get-VMSecurity -VMName $vm).TpmEnabled                                              # True
```

## 2. Install Windows

```powershell
Start-VM -Name $vm
vmconnect.exe localhost $vm
```

1. Press a key at "Press any key to boot from CD or DVD".
2. Language and keyboard, then Install now. Choose "I don't have a product key".
3. Choose **Windows 11 Home** or **Windows 11 Pro** in the edition list. The VM name must match.
4. Custom install, select the empty disk, Next.
5. First-boot setup (OOBE) wants an internet connection and a Microsoft account on Home. For a local
   account named `tester`, press Shift+F10 and run `start ms-cxh:localonly`. If that does not open
   the local account page, run `OOBE\BYPASSNRO` and let it restart. `start ms-cxh:localonly` worked on Windows 11 Home on 2026-11-30
   (Hyper-V, CyberTruck). `OOBE\BYPASSNRO` was not tried. These tricks change between Windows builds,
   so note which one works for yours. Pro may offer a local or domain sign-in option directly.
6. Decline optional telemetry and offers. Use a throwaway password, recorded only in the host's
   password manager, never a real account password.

## 3. Update and prepare

1. Run Windows Update until it reports up to date. Restart as needed.
2. In the guest, run the baseline verification from [vm-baseline](../vm-baseline.md#verification)
   (`winver`, `Get-Tpm`, address, `winget --version`).
3. If the guest needs Docker or WSL2, check nested virtualization: Task Manager > Performance > CPU
   shows "Virtualization: Enabled".
4. Do not install apps yet. The software comes from the [winget lists](../workstation/winget/) after
   the snapshot. For container guests, set up WSL 2 and the container role after
   the snapshot: [Container roles on Windows 11](../vm-baseline.md#container-roles-on-windows-11-wsl-2).

## 4. Take the `clean-install` checkpoint

Shut the guest down from inside Windows (Start > Power > Shut down), then on the host:

```powershell
Stop-VM -Name $vm            # only if it is still running
Checkpoint-VM -Name $vm -SnapshotName "clean-install"
Get-VMCheckpoint -VMName $vm
```

## 5. Use it

```powershell
Start-VM -Name $vm
```

Install the role list and run the guide under test, for example in the guest:

```powershell
winget import -i .\dev-docker.json --accept-package-agreements --accept-source-agreements
```

## 6. Reset to clean

```powershell
Stop-VM -Name $vm -TurnOff
Restore-VMCheckpoint -VMName $vm -Name "clean-install" -Confirm:$false
Start-VM -Name $vm
```

Revert before each full test run so no earlier step is hiding a missing instruction.

## Notes and known limits

- Windows 11 Home has no Hyper-V role inside the guest. Docker Desktop uses WSL 2 there. Pro can run
  Hyper-V inside, which is not needed for the tte guide.
- Checkpoints use disk. Delete old ones with `Remove-VMCheckpoint`; merge problems are in
  [hv-checkpoint-merge](./hv-checkpoint-merge.md).
- Tablets and phones reach the guest only through the external switch. The guest gets its own LAN
  address, so give it a DHCP reservation from its MAC address: `Get-VMNetworkAdapter -VMName $vm`.
- To delete the VM completely: `Remove-VM -Name $vm -Force`, then delete `D:\vmhv\<vm>`.

## Related

- [vm-baseline](../vm-baseline.md), [hv-nestedvm](./hv-nestedvm.md)
- [winget role lists](../workstation/winget/)
