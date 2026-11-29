[edit](https://github.com/2cld/netstack/edit/master/docs/lan/compute/proxmox/pve-ubuntu-template.md) or [../proxmox](./) or [../../compute](../)

# Proxmox template: Ubuntu 24.04 (cloud-init)

A cloud-init VM template plus clones for test VMs. Rules, sizes and verification are in
[vm-baseline](../vm-baseline.md). Issue: [#49](https://github.com/2cld/netstack/issues/49).

**Status: not yet followed on a Proxmox node.** Every step is *(unverified)* until it has been.
After the first run, record the date, Proxmox version and any step that differed, then remove this
note.

## Prerequisites

- A Proxmox VE node with snapshot-capable storage (`local-lvm`, ZFS, or qcow2 on a directory).
- An SSH public key to put on the `tester` account (`~/.ssh/id_ed25519.pub`).
- Internet on the node to download the image once.
- Template IDs live in the 9000 range. Clones use `pvesh get /cluster/nextid`.

## 1. Build the template (once per node)

```bash
cd /var/lib/vz/template/iso
wget https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img

TPL=9000
STORE=local-lvm
qm create $TPL --name ub2404-template --ostype l26 --cpu host --cores 2 --memory 4096 \
  --net0 virtio,bridge=vmbr0 --scsihw virtio-scsi-single --agent enabled=1 \
  --serial0 socket --vga serial0
qm set $TPL --scsi0 $STORE:0,import-from=/var/lib/vz/template/iso/noble-server-cloudimg-amd64.img
qm set $TPL --ide2 $STORE:cloudinit --boot order=scsi0
qm resize $TPL scsi0 32G
qm set $TPL --ciuser tester --sshkeys ~/.ssh/id_ed25519.pub --ipconfig0 ip=dhcp
qm template $TPL
```

The `import-from` option needs Proxmox VE 8.1 or later. On older versions use
`qm importdisk $TPL <image> $STORE` and then `qm set $TPL --scsi0 $STORE:vm-$TPL-disk-0`.

The cloud image has no password login. Access is by SSH key as `tester`.

## 2. Make a test VM

```bash
VMID=$(pvesh get /cluster/nextid)
qm clone 9000 $VMID --name ub2404-test --full
qm start $VMID
qm guest cmd $VMID network-get-interfaces    # works once qemu-guest-agent runs (step 3)
```

Find the address from the router's DHCP list or the Summary tab, then `ssh tester@<address>`.

## 3. Prepare and snapshot

```bash
sudo apt-get update
sudo apt-get install -y qemu-guest-agent
sudo systemctl enable --now qemu-guest-agent
sudo apt-get -y upgrade
sudo shutdown -h now
```

Then on the node:

```bash
qm snapshot $VMID clean-install --description "Ubuntu 24.04 cloud image, updated, no apps"
qm listsnapshot $VMID
```

Run the Ubuntu checks from [vm-baseline](../vm-baseline.md#verification) before shutting down.

## 4. Use it, and reset to clean

```bash
qm start $VMID
# ... test ...
qm stop $VMID
qm rollback $VMID clean-install
```

For a fresh start with new keys or a different size, clone the template again instead.

## Notes

- Nested virtualization for KVM or Docker-in-VM tests: CPU type `host` (set above) and nested enabled
  on the node (`cat /sys/module/kvm_intel/parameters/nested`). Check in the guest:
  `grep -E -c 'vmx|svm' /proc/cpuinfo`.
- Change the key or address later: `qm set $VMID --sshkeys <file> --ipconfig0 ip=<addr>/<prefix>,gw=<gw>`,
  then `qm cloudinit update $VMID`.
- Delete a VM and its disks: `qm destroy $VMID --purge`. This is not reversible.

## Related

- [vm-baseline](../vm-baseline.md), [pve-win11-template](./pve-win11-template.md)
