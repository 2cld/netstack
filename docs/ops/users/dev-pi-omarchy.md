# Installing Omarchy on Raspberry Pi 4 Model B (Windows Guide)

This guide covers both the **Official Omarchy ARM ISO** method (recommended for USB boot on Raspberry Pi 4 Model B) and the community **Omarchy 4 Pi** port.

---

## Prerequisites

- **Hardware:** Raspberry Pi 4 Model B (4GB or 8GB RAM recommended)
- **Storage:** USB 3.0 flash drive or external USB SSD (minimum 16GB; 32GB+ recommended)
- **Display & Peripherals:** Micro-HDMI to HDMI cable, monitor (up to 1440p supported), and a wired or 2.4GHz wireless USB keyboard/mouse
- **Network:** Ethernet cable or Wi-Fi access
- **Host PC:** Windows 10 or Windows 11 PC

> **Important Note on Raspberry Pi 4 USB Boot:** Ensure your Raspberry Pi 4 bootloader EEPROM is updated to support USB mass storage boot. If your Pi has never booted from USB before, boot Raspberry Pi OS once from a microSD card and run `sudo rpi-eeprom-update -a` before proceeding.

---

## Method 1: Official Omarchy ARM ISO (USB Stick Boot)

Omarchy natively supports the Raspberry Pi 4 Model B using the official **Omarchy ARM ISO** (with Bluetooth and display support up to 1440p).

### Step 1: Download the Official ARM ISO and Rufus

1. **Download Omarchy ARM ISO:**
   - Visit the official Omarchy homepage: https://omarchy.org/
   - Under **Install Omarchy**, locate **ARM PCs** (supports NVIDIA DGX Spark, RTX Spark, and **Raspberry Pi 4**) and click **Omarchy ARM ISO**.
   - *(Optional)* Download the **SHA-256** and **Signature** files to verify integrity.
2. **Download Rufus (for Windows):**
   - Download Rufus from the official site: https://rufus.ie/
   - Grab the standard Windows executable (e.g., `rufus-4.x.exe`).

### Step 2: Verify the Download on Windows (Optional)

Open **PowerShell** in your `Downloads` folder and run:

```powershell
Get-FileHash .\omarchy-*.iso -Algorithm SHA256
```

Compare the output hash against the SHA-256 value published on https://omarchy.org/.

### Step 3: Flash the ISO to a USB Stick Using Rufus

1. Plug your USB stick (16GB+) into your Windows PC. **Back up any data—the drive will be wiped.**
2. Launch **Rufus**.
3. Configure the Rufus settings:
   - **Device:** Select your USB flash drive.
   - **Boot selection:** Click **SELECT** and choose the downloaded `omarchy-*-arm.iso` file.
   - **Partition scheme:** `GPT`
   - **Target system:** `UEFI (non CSM)`
4. Click **START**.
   - If Rufus prompts you to choose between *ISO Image mode* and *DD Image mode*, select **Write in DD Image mode** (recommended for Linux/ARM hybrid ISOs) and click **OK**.
5. Confirm the data destruction warning and wait for the status bar to reach **READY**.
6. Safely eject the USB drive from Windows.

### Step 4: Boot and Install on Raspberry Pi 4

1. Ensure **no microSD card** is inserted in the Raspberry Pi 4 (so it falls back to USB boot).
2. Insert the flashed USB stick into one of the **blue USB 3.0 ports** on the Raspberry Pi 4.
3. Connect your monitor, wired/2.4GHz keyboard, and Ethernet (optional), then plug in the USB-C power supply.
4. Once the Omarchy installer loads:
   - Press **Return (Enter)** on the welcome screen to start setup.
   - Select your **Language** and **Keyboard layout**.
   - Connect to **Wi-Fi** if not using Ethernet.
   - Enter your **Username** (lowercase, no spaces), **Password**, **Full Name** (for Git), **Email**, and **Hostname**.
   - Select the target installation drive. *(Note: If you are installing onto a separate target SSD/NVMe USB drive, select that drive. Full-disk encryption is enabled by default; press `Ctrl+C` on the disk screen if you prefer an unencrypted install).*
5. Confirm your choices and wait for installation to complete, then reboot into your Omarchy desktop.

---

## Method 2: Community Port (`omarchy-4-pi`) via Raspberry Pi Imager

If you prefer a pre-built Raspberry Pi 4 `.img.xz` image tuned specifically with Pi firmware/U-Boot and resource policies, use the community **Omarchy 4 Pi** project.

### Step 1: Download Required Tools and Image Parts

1. **Download Raspberry Pi Imager for Windows:**
   - Official download page: https://www.raspberrypi.com/software/
2. **Download Omarchy 4 Pi Release Files:**
   - Visit the GitHub Releases page: https://github.com/pkyanam/omarchy-4-pi/releases
   - Download all numbered image parts (`omarchy-4-pi-*-minimal.img.xz.part-*`), the `.parts.sha256` file, the `.sha256` file, and `REASSEMBLE.txt`.

### Step 2: Reassemble the Image in Windows PowerShell

Because the image is split into parts on GitHub, join them in PowerShell before flashing. Open **PowerShell** in the folder containing the downloaded parts and run:

```powershell
# Reassemble the split .img.xz parts into a single archive
$parts = Get-ChildItem -Filter "omarchy-4-pi-*-minimal.img.xz.part-*" | Sort-Object Name
$outFile = "omarchy-4-pi-minimal.img.xz"
$outStream = [System.IO.File]::Create("$PWD\$outFile")
foreach ($part in $parts) {
    $bytes = [System.IO.File]::ReadAllBytes($part.FullName)
    $outStream.Write($bytes, 0, $bytes.Length)
}
$outStream.Close()

# Verify the SHA256 checksum
Get-FileHash .\omarchy-4-pi-minimal.img.xz -Algorithm SHA256
```

Compare the output hash with the contents of the downloaded `.sha256` file.

### Step 3: Flash to USB Stick with Raspberry Pi Imager

1. Open **Raspberry Pi Imager** on Windows.
2. Click **Choose Device** -> Select **Raspberry Pi 4**.
3. Click **Choose OS** -> Scroll down and select **Use custom** -> Browse to your reassembled `omarchy-4-pi-minimal.img.xz` file.
4. Click **Choose Storage** -> Select your USB 3.0 stick.
5. Click **Next** -> **Edit Settings** (if prompted) or click **Yes** to write the image. *(Note: Using "Use custom" uses the interactive first-boot setup on the Pi screen).*
6. Wait for writing and verification to finish, then eject the USB drive.

### Step 4: First Boot Setup

1. Plug the USB stick into a **blue USB 3.0 port** on the Raspberry Pi 4 (with no microSD card inserted) and power it on.
2. Follow the on-screen **Press Return to Start Setup** prompt using a wired or 2.4GHz keyboard.
3. Let automatic root filesystem expansion and owner setup finish.
4. Once logged in, verify your Pi environment in the terminal:

```bash
omarchy-pi-check
omarchy-pi-display
```

---

## Essential Post-Install Hotkeys & Documentation

- **Official Omarchy Manual:** https://omarchy.org/manual/
- **Getting Started Guide:** https://omarchy.org/manual/getting-started/
- **Supported Hardware Guide:** https://omarchy.org/manual/omarchy-on/
- **Omarchy 4 Pi Repository:** https://github.com/pkyanam/omarchy-4-pi

| Action | Shortcut |
| :--- | :--- |
| Open App Launcher / Menu | `Super + Space` |
| Open Terminal | `Super + Enter` |
| View Keybindings | `Super + K` |
| Close Active Window | `Super + W` |
| Switch Workspaces | `Super + 1..9` |
| Power Menu | `Super + Escape` |
