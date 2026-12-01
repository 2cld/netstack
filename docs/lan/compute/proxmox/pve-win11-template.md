[edit](https://github.com/2cld/netstack/edit/master/docs/lan/compute/proxmox/pve-win11-template.md) or [../proxmox](./) or [../../compute](../)

# Proxmox template: Windows 11 Home or Pro test VM

A clean, revertable Windows 11 guest on a Proxmox node. Rules, sizes and verification are in
[vm-baseline](../vm-baseline.md). Generalized from the 2023 build log [nswin11vm](./nswin11vm.md),
which stays as the record of the personal build (cg2, VM 901, plex, GPU passthrough). Issue:
[#49](https://github.com/2cld/netstack/issues/49).

**Status: not yet followed on a Proxmox node.** Every step is *(unverified)* until it has been.
After the first run, record the date, Proxmox version, Windows build and any step that differed,
then remove this note.

## Prerequisites

- A Proxmox VE node with a free VM ID (`pvesh get /cluster/nextid`) and storage for a 64 GB disk.
- Snapshot-capable storage for the VM disk: `local-lvm` (LVM-thin), ZFS, or qcow2 on a directory.
  Plain LVM cannot snapshot.
- A Windows 11 x64 multi-edition ISO in the node's ISO storage (`/var/lib/vz/template/iso/`).
- The VirtIO driver ISO
  ([stable virtio-win.iso](https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/virtio-win.iso))
  in the same place.
- For a guest that runs WSL2 or Docker Desktop: nested virtualization on the node. Check
  `cat /sys/module/kvm_intel/parameters/nested` (or `kvm_amd`): `Y` or `1`.

## 1. Create the VM

Run on the node shell. Use `win11home-<node>` for Home or `win11pro-<node>` for Pro.

```bash
VMID=$(pvesh get /cluster/nextid)       # or choose an unused ID
NAME=win11home-cg2
STORE=local-lvm
ISO=local:iso/Win11_x64.iso             # use the real file name
VIRTIO=local:iso/virtio-win.iso

qm create $VMID --name $NAME --ostype win11 --machine q35 --bios ovmf \
  --cpu host --sockets 1 --cores 4 --memory 8192 --balloon 0 \
  --scsihw virtio-scsi-single --scsi0 $STORE:64,cache=writeback,discard=on \
  --efidisk0 $STORE:1,efitype=4m,pre-enrolled-keys=1 \
  --tpmstate0 $STORE:1,version=v2.0 \
  --net0 virtio,bridge=vmbr0 \
  --ide2 $ISO,media=cdrom --ide0 $VIRTIO,media=cdrom \
  --agent enabled=1 --boot "order=ide2;scsi0"
```

Why these: OVMF with an EFI disk and a TPM 2.0 state disk are Windows 11 requirements. CPU type
`host` exposes virtualization to the guest. `--balloon 0` turns ballooning off, which nested
virtualization needs. VirtIO SCSI and network are fast but have no built-in Windows driver, so the
VirtIO ISO is attached as a second CD drive. Do not start the VM yet.

If the network has a VLAN, add `,tag=<id>` to `--net0`. For a fixed MAC (DHCP reservation), add
`,macaddr=<mac>`.

## 2. Install Windows

```bash
qm start $VMID
```

Open the console in the web UI (VM > Console).

1. Press a key at "Press any key to boot from CD or DVD".
2. Language and keyboard, Install now, "I don't have a product key". Choose **Windows 11 Home** or
   **Windows 11 Pro** in the edition list. The VM name must match.
3. Custom install. The disk list is empty until the storage driver is loaded: Load driver > Browse >
   the VirtIO CD > `vioscsi` > `w11` > `amd64`, OK, Next. The disk appears.
4. Load the network driver the same way if you want internet during setup: `NetKVM` > `w11` > `amd64`.
5. Select the disk and continue. After the restart the installer may boot the CD again. Do not press a
   key.
6. First-boot setup (OOBE) wants internet and a Microsoft account on Home. For a local account named
   `tester`, press Shift+F10 and run `start ms-cxh:localonly`. If that does not work, run
   `OOBE\BYPASSNRO` and let it restart. `start ms-cxh:localonly` worked on Windows 11 Home on 2026-11-30
   (Hyper-V, CyberTruck). `OOBE\BYPASSNRO` was not tried. These tricks change between Windows builds,
   so note which one works for yours. Use a throwaway password.

## 3. Drivers, guest agent and update

1. In the guest, run `virtio-win-gt-x64.msi` from the VirtIO CD. It installs the remaining drivers.
2. Run `guest-agent\qemu-ga-x86-64.msi` from the same CD. In the web UI, VM > Options > QEMU Guest
   Agent should be Enabled, and the Summary tab then shows the guest address.
3. Open Device Manager and confirm no device has a warning icon. If one does, right-click it >
   Update driver > Browse my computer > select the VirtIO CD.
4. Run Windows Update until it reports up to date. Restart as needed.
5. Run the verification in [vm-baseline](../vm-baseline.md#verification). For a Docker guest, also
   confirm Task Manager shows "Virtualization: Enabled".
6. Remove both ISOs from the VM so the snapshot does not depend on them:
   `qm set $VMID --ide0 none,media=cdrom --ide2 none,media=cdrom --boot "order=scsi0"`.

Do not install apps yet. The software comes from the [winget lists](../workstation/winget/) after
the snapshot.
For container guests, WSL 2 and the container role are set up after the snapshot. See
[Container roles on Windows 11](../vm-baseline.md#container-roles-on-windows-11-wsl-2).

## 4. Take the `clean-install` snapshot

Shut down from inside Windows, then:

```bash
qm status $VMID                     # stopped
qm snapshot $VMID clean-install --description "Windows 11 fresh install, updated, no apps"
qm listsnapshot $VMID
```

## 5. Use it, and reset to clean

```bash
qm start $VMID
# ... install the role list, follow the guide under test ...
qm stop $VMID
qm rollback $VMID clean-install     # back to clean
qm start $VMID
```

Revert before each full test run so no earlier step is hiding a missing instruction.

## Notes and known limits

- Windows 11 Home has no Hyper-V role inside the guest. Docker Desktop uses WSL 2 there.
- Backups are separate from snapshots. For a copy that survives the node, use a `vzdump` backup of
  the stopped VM: `vzdump $VMID --mode stop --compress zstd`.
- Delete the VM and disks: `qm destroy $VMID --purge`. This is not reversible.
- Do not put personal installs, plex or GPU passthrough in this VM. See
  [gpupassthrough](./gpupassthrough.md) for a workstation build.

## Related

- [vm-baseline](../vm-baseline.md), [nswin11vm](./nswin11vm.md) (2023 build log)
- [winget role lists](../workstation/winget/)
