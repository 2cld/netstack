# Installing Omarchy on Raspberry Pi 4 Model B (8GB RAM) via microSD Card (Windows Guide)

This guide walks through installing **Omarchy** onto a **microSD card** for a **Raspberry Pi 4 Model B (8GB RAM)** using a Windows PC. It includes a **one-click Windows PowerShell script** to automate downloading, verifying, and joining the image, as well as **SSH and Wi-Fi setup** so you can manage the Pi either directly with a keyboard/mouse/monitor or remotely over the network.

---

## Hardware & Software Prerequisites

* **Raspberry Pi:** Raspberry Pi 4 Model B (**8GB RAM**).
* **microSD Card:** 32 GB minimum (**64 GB or 128 GB Application Class A2 / U3 High-Endurance** microSD card strongly recommended for desktop speed and longevity).
* **Card Reader:** USB microSD card reader for your Windows PC.
* **Power Supply:** Official Raspberry Pi 15W (5.1V / 3A) USB-C power supply.
* **Peripherals:** Micro-HDMI to HDMI cable, monitor, USB keyboard, and USB mouse (for local desktop use), plus Ethernet or Wi-Fi for SSH access.
* **Flashing Software (Windows):**
  * [Raspberry Pi Imager](https://www.raspberrypi.com/software/) (Recommended for `.img.xz` images)
  * [Rufus](https://rufus.ie/) (Alternative for `.iso` or extracted `.img` files)

---

## Method 1: Community `omarchy-4-pi` Prebuilt Image (Recommended)

The `omarchy-4-pi` project provides an Arch Linux ARM + Hyprland image pre-tuned for Raspberry Pi 4 hardware, Wayland/DRM graphics, and the full 8GB RAM profile. Because GitHub limits individual release files to 2 GB, the image is split into multiple `.part*` files.

### Step 1A: Automated One-Click Windows PowerShell Script

Instead of manually downloading and joining the split release parts, run the PowerShell script below on your Windows PC. It automatically fetches the latest release metadata from GitHub, downloads all `.part*` files and the `.sha256` checksum, joins them into a single `.img.xz` file, and verifies integrity.

1. Press **Win + X** and open **Terminal** or **Windows PowerShell**.
2. Copy and paste the following script into PowerShell and press **Enter**:

```powershell
# ==============================================================================
# One-Click Omarchy 4 Pi Image Downloader, Joiner & Verifier (Windows PowerShell)
# ==============================================================================
$ErrorActionPreference = "Stop"

$Repo = "pkyanam/omarchy-4-pi"
$WorkDir = Join-Path $env:USERPROFILE "Downloads\omarchy-4-pi"
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null
Set-Location $WorkDir

Write-Host "Fetching latest release info from GitHub ($Repo)..." -ForegroundColor Cyan
$Release = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers @{ "User-Agent" = "PowerShell" }
$Tag = $Release.tag_name
Write-Host "Latest release found: $Tag" -ForegroundColor Green

# Filter .part* files and .sha256 checksum file
$PartAssets = $Release.assets | Where-Object { $_.name -match '\.part\d+$' } | Sort-Object name
$ShaAsset   = $Release.assets | Where-Object { $_.name -match '\.sha256$' } | Select-Object -First 1

if (-not $PartAssets) {
    throw "No split .part* image files were found in release $Tag. Check https://github.com/$Repo/releases manually."
}

# Download all part files
foreach ($Asset in $PartAssets) {
    $Dest = Join-Path $WorkDir $Asset.name
    if (-not (Test-Path $Dest) -or ((Get-Item $Dest).Length -ne $Asset.size)) {
        Write-Host "Downloading $($Asset.name) ($([math]::Round($Asset.size / 1MB, 1)) MB)..." -ForegroundColor Yellow
        Invoke-WebRequest -Uri $Asset.browser_download_url -OutFile $Dest -UseBasicParsing
    } else {
        Write-Host "Skipping $($Asset.name) (already downloaded)." -ForegroundColor DarkGray
    }
}

# Download checksum file if available
$ShaPath = $null
if ($ShaAsset) {
    $ShaPath = Join-Path $WorkDir $ShaAsset.name
    Write-Host "Downloading checksum $($ShaAsset.name)..." -ForegroundColor Yellow
    Invoke-WebRequest -Uri $ShaAsset.browser_download_url -OutFile $ShaPath -UseBasicParsing
}

# Determine output archive filename (strip .partXX suffix)
$OutputName = $PartAssets[0].name -replace '\.part\d+$', ''
$OutputPath = Join-Path $WorkDir $OutputName

Write-Host "Reassembling parts into $OutputName..." -ForegroundColor Cyan
$OutStream = [System.IO.File]::Create($OutputPath)
try {
    foreach ($Asset in $PartAssets) {
        $PartPath = Join-Path $WorkDir $Asset.name
        $InStream = [System.IO.File]::OpenRead($PartPath)
        try {
            $InStream.CopyTo($OutStream)
        } finally {
            $InStream.Dispose()
        }
    }
} finally {
    $OutStream.Dispose()
}

Write-Host "Calculating SHA-256 hash of $OutputName..." -ForegroundColor Cyan
$ActualHash = (Get-FileHash -Path $OutputPath -Algorithm SHA256).Hash.ToLower()
Write-Host "Computed SHA-256: $ActualHash" -ForegroundColor White

if ($ShaPath -and (Test-Path $ShaPath)) {
    $ExpectedLine = (Get-Content $ShaPath | Select-Object -First 1).Trim()
    $ExpectedHash = ($ExpectedLine -split '\s+')[0].ToLower()
    if ($ActualHash -eq $ExpectedHash) {
        Write-Host "SUCCESS: SHA-256 checksum verified! Ready to flash." -ForegroundColor Green
    } else {
        Write-Error "CHECKSUM MISMATCH! Expected: $ExpectedHash | Actual: $ActualHash"
    }
} else {
    Write-Host "WARNING: No .sha256 file found in release to auto-compare. Verify manually if needed." -ForegroundColor Yellow
}

Write-Host "`nOutput image saved to: $OutputPath" -ForegroundColor Green
explorer.exe $WorkDir
```

> **Manual Download Alternative:** If you prefer downloading via browser, visit the [Omarchy 4 Pi Releases](https://github.com/pkyanam/omarchy-4-pi/releases) page, download all `omarchy-4-pi-*.img.xz.part*` files and the `.sha256` file into `Downloads`, and join them in `cmd.exe` using `copy /b omarchy-4-pi-*.img.xz.part* omarchy-4-pi.img.xz`.

---

### Step 1B: Flash the Image to Your microSD Card

1. Insert your microSD card into your Windows PC using a card reader.
2. Download, install, and launch [Raspberry Pi Imager](https://www.raspberrypi.com/software/).
3. Click **Choose Device** -> Select **Raspberry Pi 4**.
4. Click **Choose OS** -> Scroll to the bottom and select **Use custom** -> Browse to `%USERPROFILE%\Downloads\omarchy-4-pi\` and select the assembled `.img.xz` file.
5. Click **Choose Storage** -> Select your **microSD card** (double-check the drive letter and size so you do not overwrite another drive).
6. **Important OS Customization Note:** When prompted *"Would you like to apply OS customisation settings?"*, click **No** (Arch-based images use a different boot/cloud-init layout than Raspberry Pi OS, so Raspberry Pi Imager's built-in customization menu does not reliably configure Arch users or Wi-Fi). Follow **Section 3** below to configure headless Wi-Fi and SSH properly.
7. Click **Yes** to confirm erasing the microSD card and wait for writing and verification to complete.

---

## Method 2: Official Upstream Omarchy ARM ISO (Alternative)

If you want to test the official upstream ARM build instead of the Pi-specific community image:

1. Download the **ARM64 ISO** from the official [Omarchy](https://omarchy.org/) website.
2. Download and run [Rufus](https://rufus.ie/) on Windows.
3. Under **Device**, select your **microSD card**.
4. Click **SELECT** and choose the downloaded Omarchy ARM `.iso` file.
5. Leave **Partition scheme** as `GPT` and **Target system** as `UEFI (non CSM)`.
6. Click **START**, choose **Write in DD Image mode** if prompted, and wait for completion.

---

## Headless Wi-Fi & SSH Configuration (Before or After First Boot)

Because you want both local monitor/keyboard access **and** SSH access (even when running headless without a monitor), configure Wi-Fi and the SSH daemon using one of the two methods below.

### Option A: Pre-Configure Wi-Fi Before Booting (From Windows)

After flashing the microSD card, Windows may mount the small FAT32 `BOOT` partition (if not, unplug and re-insert the card reader, canceling any Windows *"You need to format the disk"* popups).

1. Open the `BOOT` drive letter in Windows File Explorer.
2. Create a plain text file named `wpa_supplicant.conf` (ensure Windows does not append `.txt`) with your network details:

```ini
ctrl_interface=DIR=/var/run/wpa_supplicant GROUP=wheel
update_config=1
country=US

network={
    ssid="YOUR_WIFI_SSID"
    psk="YOUR_WIFI_PASSWORD"
    key_mgmt=WPA-PSK
}
```

3. Safely eject the microSD card from Windows.

*(Note: If you plug in an Ethernet cable on first boot, DHCP connects automatically without needing `wpa_supplicant.conf`.)*

### Option B: First Boot with Monitor & Keyboard + Enabling SSH

1. Insert the microSD card into the underside slot of your **Raspberry Pi 4 Model B**.
2. Connect your **micro-HDMI cable** (use `HDMI0`, the port closest to the USB-C power connector), **keyboard**, **mouse**, and optionally an **Ethernet cable**.
3. Connect the **USB-C power supply** to power on the Pi.
4. Complete the initial Omarchy / `omarchy-4-pi` user account and timezone setup on screen.
5. Open a terminal on the Pi (`Super + Return`) and ensure `openssh` is installed, enabled, and running:

```bash
# Install OpenSSH if not already present
sudo pacman -Sy --noconfirm openssh

# Enable SSH on every boot and start it immediately
sudo systemctl enable --now sshd

# Verify SSH service is active
systemctl status sshd --no-pager
```

6. If you did not pre-configure Wi-Fi in Option A, connect to Wi-Fi from the terminal using `nmcli` or `iwctl`:

```bash
# If NetworkManager is active:
nmcli device wifi connect "YOUR_WIFI_SSID" password "YOUR_WIFI_PASSWORD"

# Or if iwd is active:
iwctl station wlan0 connect "YOUR_WIFI_SSID"
```

7. Find your Pi's local IP address:

```bash
ip -4 addr show | grep inet
```

---

## Connecting via SSH & Headless Operation Tips

### Connect from Windows PowerShell or Terminal

Once `sshd` is running and the Pi is on your network, connect from your Windows PC:

```powershell
ssh <your-username>@<pi-ip-address>
# Example: ssh omarchy@192.168.1.145
```

### Booting Without a Monitor Attached (Headless Mode)

On a Raspberry Pi 4 running Wayland/Hyprland, booting with no HDMI monitor plugged in can sometimes prevent a virtual display from initializing unless a fallback connector or dummy plug is configured:

1. **Software Virtual Display (Hyprland):** If you ever boot the Pi headless and want Hyprland to initialize cleanly without a physical monitor, add a headless output rule to `~/.config/hypr/hyprland.conf`:
   ```ini
   # Allow headless virtual output when no HDMI monitor is attached
   monitor = HEADLESS-1, 1920x1080@60, 0x0, 1
   ```
2. **Hardware Alternative:** A $5 **4K/1080p HDMI dummy plug** inserted into `HDMI0` tricks the Pi 4 GPU into keeping a display active when your monitor is disconnected.

---

## Post-Install Verification & 8GB RAM / microSD Optimization

Run these checks in your local terminal or SSH session after first boot:

### 1. Verify 8GB RAM & Hardware Health

```bash
# Confirm all ~8GB of RAM is recognized
free -h

# Run the omarchy-4-pi hardware diagnostic check (if using Method 1)
omarchy-pi-check
```

### 2. Minimize microSD Card Wear Using Your 8GB RAM

Because your Pi 4 has **8GB of RAM**, move high-churn temporary directories into RAM (`tmpfs`) and enable `zram` swap to extend your microSD card's lifespan:

1. Check `/etc/fstab` (`cat /etc/fstab`) to verify `/tmp` is mounted as `tmpfs`. If not, add:
   ```text
   tmpfs   /tmp    tmpfs   defaults,noatime,nosuid,nodev,mode=1777,size=2G   0   0
   ```
2. Limit `systemd-journald` disk writes by configuring volatile (RAM-backed) logging:
   ```bash
   sudo mkdir -p /etc/systemd/journald.conf.d
   printf "[Journal]\nStorage=volatile\nRuntimeMaxUse=64M\n" | sudo tee /etc/systemd/journald.conf.d/ram-logs.conf
   sudo systemctl restart systemd-journald
   ```
3. Update system packages:
   ```bash
   sudo pacman -Syu
   ```

---

## Essential Omarchy Keyboard Shortcuts (Local Desktop)

| Action | Shortcut |
| :--- | :--- |
| **Open Terminal** | `Super + Return` |
| **Application Launcher** | `Super + Space` |
| **Omarchy System Menu** | `Super + Alt + Space` |
| **Close Active Window** | `Super + W` |
| **Switch Workspaces** | `Super + 1..9` |
| **Toggle Floating Window** | `Super + T` |
| **Toggle Fullscreen** | `Super + F` |
