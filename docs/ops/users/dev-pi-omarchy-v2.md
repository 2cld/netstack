# Installing Omarchy on Raspberry Pi 4 Model B (8GB RAM) via MicroSD Card (Windows Guide)

This guide walks through downloading Omarchy, flashing it onto a **microSD card** from a **Windows 10/11 PC**, and completing the initial setup on a **Raspberry Pi 4 Model B (8GB RAM)**.

---

## Hardware & Software Prerequisites

### Hardware
* **Raspberry Pi 4 Model B (8GB RAM)**
* **MicroSD Card:** 32GB minimum (64GB+ recommended; Class 10 / U3 / A2 high-endurance card recommended for faster desktop responsiveness and durability)
* **MicroSD Card Reader:** Built-in PC slot or USB microSD adapter
* **Power Supply:** Official Raspberry Pi 15W USB-C power supply (5.1V / 3A)
* **Peripherals:** Micro-HDMI to HDMI cable, monitor, USB keyboard, and mouse

### Windows Software & Downloads
* **Flashing Tool:** [Raspberry Pi Imager for Windows](https://www.raspberrypi.com/software/)
* **Alternative Flashing Tool (for ISO images):** [Rufus](https://rufus.ie/)
* **OS Image (Recommended Pi 4 Port):** [Omarchy 4 Pi Releases (`pkyanam/omarchy-4-pi`)](https://github.com/pkyanam/omarchy-4-pi/releases)
* **OS Image (Official Upstream):** [Omarchy Official Website](https://omarchy.org/)

---

## Which Installation Method Should You Choose?

| Method | Best For | Flashing Tool | Notes |
| :--- | :--- | :--- | :--- |
| **Method 1: `omarchy-4-pi` Prebuilt Image (Recommended)** | Purpose-built Raspberry Pi 4 support, pre-tuned defaults, and direct `.img.xz` microSD flashing | Raspberry Pi Imager | Requires joining split `.img.xz.part-*` files in PowerShell before flashing. |
| **Method 2: Official Upstream ARM ISO** | Testing the stock upstream ARM image directly | Rufus | Flashes `.iso` directly to the microSD card; may require manual Pi-specific tweaks. |

---

## Method 1: Install `omarchy-4-pi` on MicroSD Card (Recommended)

The `omarchy-4-pi` release provides a pre-configured ARM64 image tailored specifically for the Raspberry Pi 4 Model B, taking full advantage of your 8GB RAM while automatically expanding the root filesystem to fill your microSD card on first boot.

### Step 1: Download the Release Files on Windows
1. Open the [Omarchy 4 Pi Releases](https://github.com/pkyanam/omarchy-4-pi/releases) page in your browser.
2. Under the latest release (e.g., **v4.5.0**), download **all** of the following assets into a single folder (such as `C:\Users\<YourUser>\Downloads\omarchy-pi`):
   * Every numbered image part file (`*.img.xz.part-00`, `*.img.xz.part-01`, etc.)
   * The parts checksum file (`*.parts.sha256`)
   * The full image checksum file (`*.sha256`)
   * `REASSEMBLE.txt`

### Step 2: Reassemble and Verify the Image in Windows PowerShell
Because the compressed image exceeds GitHub's single-file size limit, it is split into parts. Recombine them on Windows before flashing:

1. Open **Windows PowerShell** and navigate to your download folder:
   ```powershell
   cd "$HOME\Downloads\omarchy-pi"
   ```
2. Verify the individual part files against `.parts.sha256`:
   ```powershell
   Get-Content *.parts.sha256 | ForEach-Object {
       $expected, $file = $_ -split '\s+', 2
       $actual = (Get-FileHash $file -Algorithm SHA256).Hash.ToLower()
       if ($expected.ToLower() -eq $actual) { "OK: $file" } else { "MISMATCH: $file" }
   }
   ```
3. Concatenate the `.part-*` files in binary order into a single `.img.xz` archive (replace `<RELEASE_NAME>` with the actual base filename, e.g., `omarchy-4-pi-4.5.0-minimal.img.xz`):
   ```powershell
   $outFile = "<RELEASE_NAME>.img.xz"
   $outStream = [System.IO.File]::Create("$PWD\$outFile")
   Get-ChildItem "$PWD\*.part-*" | Sort-Object Name | ForEach-Object {
       $bytes = [System.IO.File]::ReadAllBytes($_.FullName)
       $outStream.Write($bytes, 0, $bytes.Length)
   }
   $outStream.Close()
   ```
4. Verify the assembled `.img.xz` file against the main `.sha256` file:
   ```powershell
   Get-FileHash ".\<RELEASE_NAME>.img.xz" -Algorithm SHA256
   Get-Content *.sha256
   ```
   Confirm that both SHA-256 hashes match exactly before proceeding.

### Step 3: Flash the Image to Your MicroSD Card
1. Download and install [Raspberry Pi Imager](https://www.raspberrypi.com/software/).
2. Insert your **microSD card** into your Windows PC's card reader.
3. Launch **Raspberry Pi Imager**:
   * **Choose Device:** Select **Raspberry Pi 4**.
   * **Choose OS:** Scroll to the bottom and select **Use custom**, then browse to your assembled `<RELEASE_NAME>.img.xz` file.
   * **Choose Storage:** Select your **microSD card** (double-check the drive letter and size so you do not overwrite another drive).
4. Click **Next**.
   * *Note:* When using **Use custom** directly without a local manifest catalog, skip OS customisation prompts if shown—`omarchy-4-pi` will guide you through interactive user/network setup on first boot.
5. Confirm the erase warning and click **Yes** to write and verify the image onto the microSD card.
6. Once **Write Successful** appears, safely eject the microSD card from Windows.

---

## Method 2: Flash the Official Upstream Omarchy ARM ISO (Alternative)

If you prefer to test the official upstream ARM ISO from [Omarchy](https://omarchy.org/):

1. Download the **ARM64 ISO** from [Omarchy](https://omarchy.org/) and [Rufus](https://rufus.ie/).
2. Insert your **microSD card** into your Windows PC and launch **Rufus**.
3. Configure Rufus:
   * **Device:** Select your microSD card.
   * **Boot selection:** Click **SELECT** and choose the downloaded Omarchy ARM `.iso` file.
   * **Partition scheme:** `GPT` | **Target system:** `UEFI (non CSM)`.
4. Click **START** (if prompted between *ISO Image mode* and *DD Image mode*, select **DD Image mode** for Linux ARM images).
5. Wait for completion, close Rufus, and safely eject the microSD card.

---

## First Boot & Setup on Raspberry Pi 4 (8GB RAM)

1. **Insert Media:** With the Raspberry Pi 4 unplugged from power, slide the flashed **microSD card** into the microSD slot on the underside of the board (gold contacts facing the board).
2. **Connect Peripherals:** Attach your monitor to the **HDMI0** port (the micro-HDMI port closest to the USB-C power connector), along with your keyboard, mouse, and optional Ethernet cable.
3. **Power On:** Plug in the 5.1V / 3A USB-C power supply.
4. **Initial Provisioning (`omarchy-4-pi`):**
   * The Raspberry Pi 4 automatically boots from the microSD card.
   * Allow automatic root filesystem expansion to finish so the full capacity of your microSD card is available.
   * When prompted on screen, press **Return** to start the interactive setup flow to create your user account, password, timezone, and Wi-Fi connection.
5. **Verify System Health & 8GB RAM Recognition:**
   Open a terminal (`Super + Return`) and run:
   ```bash
   free -h
   omarchy-pi-check
   omarchy-pi-display
   ```
   * `free -h` should report roughly **7.6 GiB – 7.8 GiB** of total available RAM on your 8GB Pi 4.

---

## 8GB RAM & MicroSD Card Optimization Tips

* **Full 8GB RAM Utilization:** Because Omarchy runs a lightweight Wayland/Hyprland desktop (~1GB idle footprint), your 8GB Pi 4 leaves ~6.5GB+ free for local AI coding agents, Docker containers, and browser tabs without heavy swap thrashing.
* **Minimize MicroSD Write Wear:** Avoid creating large swap files on the microSD card; rely on `zram` (compressed RAM swap) if needed, which leverages your 8GB RAM and preserves microSD lifespan.
* **Keep Firmware & Packages Updated:** Run `omarchy-update` or `sudo pacman -Syu` periodically once connected to the internet.

---

## Essential Omarchy Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `Super + Space` | Open Application Launcher / Omarchy Menu |
| `Super + Return` | Open Terminal |
| `Super + W` | Close Active Window |
| `Super + F` | Toggle Fullscreen |
| `Super + 1–9` | Switch Workspaces |
| `Super + Shift + 1–9` | Move Active Window to Workspace |
| `Super + K` | View All Keybindings |
