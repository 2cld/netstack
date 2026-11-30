# Migrating a Hyper-V VM to Proxmox VE

While you cannot import an entire Hyper-V configuration package directly into Proxmox VE, you can easily migrate a virtual machine by exporting its virtual hard disk (`.vhdx` or `.vhd`), transferring it to your Proxmox host, and importing it into a newly created shell VM.

---

## Step 1: Prepare the Guest OS (Crucial for Windows)

* **Install VirtIO Drivers:** Before shutting down a Windows Hyper-V VM, download the Fedora VirtIO drivers ISO, mount it inside the guest OS, and install the storage (`vioscsi`) and network (`NetKVM`) drivers. This ensures Windows can recognize Proxmox's virtual hardware upon first boot.
* **Linux Guests:** Most modern Linux distributions already include VirtIO drivers in the kernel and require no pre-migration driver installation.

---

## Step 2: Export the VM from Hyper-V

* **Perform a Clean Shutdown:** Shut down the VM completely from within the guest OS (do not use *Saved State*). This ensures any active checkpoints/snapshots are merged into the primary `.vhdx` file.
* **Export via Hyper-V Manager or PowerShell:**
  * **GUI:** Right-click the VM in Hyper-V Manager and select **Export**.
  * **CLI:** Run the following command in an elevated PowerShell prompt:
    ```powershell
    Export-VM -Name "<VMName>" -Path "C:\Exports"
    ```
* **Locate the Disk File:** Open the exported folder and locate your `.vhdx` (or `.vhd`) file inside the `Virtual Hard Disks` subfolder.

---

## Step 3: Create a Shell VM and Import the Disk in Proxmox

1. **Create a Shell VM in Proxmox:**
   * In the Proxmox Web UI, click **Create VM**.
   * **OS Tab:** Select **Do not use any media** and choose the appropriate Guest OS type/version.
   * **System Tab:** Match the BIOS setting to your Hyper-V VM generation:
     * **Hyper-V Generation 2:** Select **OVMF (UEFI)** (add an EFI Disk if prompted).
     * **Hyper-V Generation 1:** Select **SeaBIOS**.
   * **Disks Tab:** Delete the default placeholder disk (`scsi0`) so the VM has no disks attached yet.
   * **CPU & Memory Tabs:** Match the vCPU count and RAM allocation of your original Hyper-V VM.
   * **Network Tab:** Select **VirtIO (paravirtualized)** (or **Intel E1000** if VirtIO drivers were not pre-installed).

2. **Transfer the Virtual Disk:**
   * Copy the `.vhdx` file to a staging directory on your Proxmox host (such as `/var/lib/vz/dump/` or `/tmp/`) using `scp` or WinSCP:
     ```bash
     scp "C:\Exports\<VMName>\Virtual Hard Disks\disk.vhdx" root@<proxmox-ip>:/var/lib/vz/dump/
     ```

3. **Import the Disk via CLI:**
   * Open the Proxmox node shell and run `qm disk import`. Proxmox automatically converts the `.vhdx` file into `qcow2` or `raw` format depending on your target storage backend:
     ```bash
     qm disk import <VMID> /var/lib/vz/dump/disk.vhdx <storage-pool> --format qcow2
     ```
   *(Note: Omit `--format qcow2` if importing into block-based storage such as `local-lvm` or ZFS.)*

---

## Step 4: Attach the Disk and Boot

1. **Attach the Imported Disk:**
   * In the Proxmox Web UI, select your new VM and go to the **Hardware** tab.
   * Double-click **Unused Disk 0** and click **Add**.
   * Set the Bus/Device to **SCSI** (with the *VirtIO SCSI single* controller) if VirtIO drivers are installed, or **SATA** / **IDE** as a fallback if Windows encounters a `INACCESSIBLE_BOOT_DEVICE` error.
2. **Configure Boot Order:**
   * Navigate to **Options > Boot Order**, click **Edit**, enable the newly attached disk, and drag it to the top of the boot list.
3. **Start and Verify:**
   * Start the VM, verify network connectivity, and install the **QEMU Guest Agent** inside the guest OS for clean shutdowns and IP reporting in Proxmox.
