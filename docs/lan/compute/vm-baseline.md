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

Container guests also run the checks for their role in
[Container roles on Windows 11](#container-roles-on-windows-11-wsl-2).

Ubuntu 24.04:

```bash
lsb_release -d                           # Ubuntu 24.04.x LTS
ip -4 addr show                          # a LAN address
sudo systemctl is-active ssh             # active
```

## Container roles on Windows 11 (WSL 2)

Windows 11 Home has no Hyper-V role, so containers run on WSL 2. Pick one role. Do the steps after the
`clean-install` snapshot, then optionally take a second snapshot named after the role (for example
`dev-wsl-docker-ready`) so later runs skip the install. Both need nested virtualization on the VM.
All steps are *(unverified)* until followed once.

| | `dev-docker` | `dev-wsl-docker` |
|---|---|---|
| Container engine | Docker Desktop (WSL 2 backend) | Docker Engine inside a WSL 2 Ubuntu 24.04 distro |
| `docker` on Windows PowerShell | yes | no, use `wsl docker ...` |
| Ports published on the Windows LAN address | yes | needs mirrored networking or port forwarding (below) |
| Starts at sign-in | Docker Desktop setting | needs a startup task for the distro |
| Winget list | [dev-docker.json](./workstation/winget/dev-docker.json) | [dev-wsl-docker.json](./workstation/winget/dev-wsl-docker.json) |
| Licence note | Docker Desktop terms apply (free for small business) | Docker Engine, no Desktop |

### Both roles: WSL 2

Administrator PowerShell, then restart when asked:

```powershell
wsl --install --no-distribution     # dev-docker: Docker Desktop brings its own distro
wsl --update
wsl --status                        # Default Version: 2
```

For `dev-wsl-docker` install the distro instead: `wsl --install -d Ubuntu-24.04`, restart, and create
the Linux user when the first-run window asks.

### `dev-docker`

```powershell
winget import -i .\dev-docker.json --accept-package-agreements --accept-source-agreements
```

Start Docker Desktop once and accept the prompts. In its settings turn on "Start Docker Desktop when
you sign in". Check:

```powershell
docker run --rm hello-world         # prints "Hello from Docker!"
docker compose version
```

### `dev-wsl-docker`

```powershell
winget import -i .\dev-wsl-docker.json --accept-package-agreements --accept-source-agreements
```

In the Ubuntu distro (`wsl -d Ubuntu-24.04`), turn on systemd, then restart the distro:

```bash
printf '[boot]\nsystemd=true\n' | sudo tee /etc/wsl.conf
exit
```

```powershell
wsl --shutdown
```

Install Docker Engine from Docker's apt repository using the steps in
[wsl-docker-install](./wsl/wsl-docker-install.md), then:

```bash
sudo usermod -aG docker "$USER"
sudo systemctl enable --now docker
```

Check from a new Windows PowerShell:

```powershell
wsl -d Ubuntu-24.04 -- docker run --rm hello-world
wsl -d Ubuntu-24.04 -- docker compose version
```

**LAN access to published ports.** By default a port published inside WSL 2 reaches only Windows
`localhost`. To reach it from other devices on the LAN, use mirrored networking (Windows 11 22H2 or
later). Create `%UserProfile%\.wslconfig`:

```ini
[wsl2]
networkingMode=mirrored
```

Then in an administrator PowerShell allow inbound traffic to the WSL VM, add a Windows Firewall rule for
the port, and restart WSL:

```powershell
Set-NetFirewallHyperVVMSetting -Name '{40E0AC32-46A5-438A-A0B2-2B479E8F2E90}' -DefaultInboundAction Allow
wsl --shutdown
```

The older alternative is `netsh interface portproxy` rules, which break when the WSL address changes.
Test from another device before relying on either.

**Start at sign-in.** A WSL distro does not run until something starts it. Register a task that runs
`wsl -d Ubuntu-24.04 -- sleep infinity` at sign-in, or test whether containers with
`restart: unless-stopped` come back on their own after a reboot. Record the result here.

## Per-hypervisor templates

| Guest | Hyper-V | Proxmox |
|-------|---------|---------|
| Windows 11 Home / Pro | [hv-win11-template](./hyper-v/hv-win11-template.md) *(unverified)* | [pve-win11-template](./proxmox/pve-win11-template.md) *(unverified)* |
| Ubuntu 24.04 | [hv-ubuntu-template](./hyper-v/hv-ubuntu-template.md) *(unverified)* | [pve-ubuntu-template](./proxmox/pve-ubuntu-template.md) *(unverified)* |

## Related

- [hv-nestedvm](./hyper-v/hv-nestedvm.md), [hv-checkpoint-merge](./hyper-v/hv-checkpoint-merge.md)
- [winget package lists](./workstation/winget/)
- ho-wip/tte `docs/windows-setup.md` (private repo, first consumer)
