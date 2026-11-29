[edit](https://github.com/2cld/netstack/edit/master/docs/lan/compute/vm-baseline.md) or [../compute](./) or [../../lan](../)

# VM baseline (Windows 11 and Ubuntu 24.04 test and template VMs)

The shared rules for every generic VM template. The per-hypervisor templates link here instead of
repeating them. Issue: [#49](https://github.com/2cld/netstack/issues/49).

**Status:** steps marked *(unverified)* have not been run on a real host. Remove the mark when a
template has been followed once, and record the date and host in the template.

## Purpose

A generic VM is a clean, revertable guest used to test setup guides and installers 
[ho-wip/tte#14](https://github.com/ho-wip/tte/issues/14), a Windows 11 Home laptop test). It is not a
workstation. Do not put personal logins, plex, GPU passthrough or drive mapping in it. Those stay in
the [workstation](./workstation/) docs.

## Baseline

| Setting | Windows 11 | Ubuntu 24.04 |
|---------|-----------|--------------|
| Edition | **Home** for guides that target Home, otherwise Pro. Name the VM after the edition | 24.04 LTS Server (add Desktop only if a GUI is needed) |
| vCPU | 4 or more | 2 or more |
| RAM | 8 GB or more, fixed (no dynamic memory or ballooning when nested virtualization is on) | 4 GB or more |
| Disk | 64 GB or more | 32 GB or more |
| Firmware | UEFI (Hyper-V Generation 2, Proxmox OVMF), Secure Boot on, virtual TPM 2.0 | UEFI |
| Network | External switch or bridge on the LAN, so other devices can reach the guest | same |
| Nested virtualization | On when the guest runs WSL2, Docker Desktop or another hypervisor | On only for Docker or KVM tests |
| Account | Local account. Name it `tester`. Never reuse a real password | `tester` with an SSH key |
| Snapshot | `clean-install`, taken with the VM **shut down**, after Windows Update and before any app install | same |

Do not install apps before the `clean-install` snapshot. Revert to it before each full test run.

### Naming

`<os>-<edition>-<host>`, for example `win11home-ct` (Hyper-V on the CyberTruck) or `ub2404-cg2`
(Proxmox on cg2). Proxmox VM IDs are chosen at creation and recorded in the template notes. Do not
reuse an ID that is in use.

## Nested virtualization

Needed when the guest itself runs virtual machines, which includes WSL2 and Docker Desktop on Windows.

- **Hyper-V:** stop the VM, then
  `Set-VMProcessor -VMName "<vm>" -ExposeVirtualizationExtensions $true`, then
  `Set-VMMemory -VMName "<vm>" -DynamicMemoryEnabled $false`. See
  [hv-nestedvm](./hyper-v/hv-nestedvm.md). Add `Set-VMNetworkAdapter -VMName "<vm>" -MacAddressSpoofing On`
  only if the guest runs its own VMs that need network access. *(unverified for Windows guests)*
- **Proxmox:** set CPU type `host` and make sure the node has nested virtualization enabled.
  *(unverified for Windows guests)*
- **Check inside a Linux guest:** `grep -E -c 'vmx|svm' /proc/cpuinfo` prints a number above 0.
- **Check inside a Windows guest:** Task Manager > Performance > CPU shows "Virtualization: Enabled".

Each extra nesting level costs speed. A guest on a host that is itself a nested guest (for example
a VM inside `nsdockerhv`) is a third level. Build test VMs directly on the physical hypervisor host.

## Snapshot and revert

Take the snapshot with the VM shut down, so it is the same on every hypervisor and does not capture
memory.

| Action | Hyper-V (PowerShell, administrator) | Proxmox (shell on the node) |
|--------|-------------------------------------|-----------------------------|
| Create | `Checkpoint-VM -Name "<vm>" -SnapshotName "clean-install"` | `qm snapshot <vmid> clean-install` |
| List | `Get-VMCheckpoint -VMName "<vm>"` | `qm listsnapshot <vmid>` |
| Revert | `Restore-VMCheckpoint -VMName "<vm>" -Name "clean-install" -Confirm:$false` | `qm rollback <vmid> clean-install` |
| Delete | `Remove-VMCheckpoint -VMName "<vm>" -Name "clean-install"` | `qm delsnapshot <vmid> clean-install` |

On Hyper-V, standard checkpoints are fine for a shut-down VM. For merge problems see
[hv-checkpoint-merge](./hyper-v/hv-checkpoint-merge.md). *(commands unverified)*

## Verification

Run inside the guest after creating the `clean-install` snapshot and again after reverting to it.
The VM is ready when all pass.

Windows 11:

```powershell
winver                                   # edition and build: Windows 11 Home or Pro
Get-Tpm | Select-Object TpmPresent       # True
Get-NetIPAddress -AddressFamily IPv4     # a LAN address, not 169.254.x.x
winget --version                         # winget is present
```

Only for guests that must run containers (the `dev-docker` role in [winget lists](./workstation/winget/)):

```powershell
wsl --status                             # Default Version: 2
docker run --rm hello-world              # prints "Hello from Docker!"
docker compose version
```

Ubuntu 24.04:

```bash
lsb_release -d                           # Ubuntu 24.04.x LTS
ip -4 addr show                          # a LAN address
sudo systemctl is-active ssh             # active
```

## Per-hypervisor templates

| Guest | Hyper-V | Proxmox |
|-------|---------|---------|
| Windows 11 Home / Pro | [hv-win11-template](./hyper-v/hv-win11-template.md) *(unverified)* | [pve-win11-template](./proxmox/pve-win11-template.md) *(unverified)* |
| Ubuntu 24.04 | [hv-ubuntu-template](./hyper-v/hv-ubuntu-template.md) *(unverified)* | [pve-ubuntu-template](./proxmox/pve-ubuntu-template.md) *(unverified)* |

## Related

- [hv-nestedvm](./hyper-v/hv-nestedvm.md), [hv-checkpoint-merge](./hyper-v/hv-checkpoint-merge.md)
- [winget package lists](./workstation/winget/)
- ho-wip/tte `docs/windows-setup.md` (private repo, first consumer)
