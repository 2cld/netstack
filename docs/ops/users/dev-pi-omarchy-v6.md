# Installing Omarchy on Raspberry Pi 4 Model B (8GB RAM) via microSD Card (Windows Guide)

This guide walks through installing **Omarchy** onto a **microSD card** for a **Raspberry Pi 4 Model B (8GB RAM)** using a Windows PC. It pairs with two companion scripts—`build-omarchy-pi.ps1` (Windows image builder) and `firstboot-net.sh` (Raspberry Pi first-boot setup)—to configure local desktop use, headless operation, SSH key authentication, mDNS (`omarchy-pi4.local`), **ZeroTier** networking with **LAN subnet routing**, SSH jump-host rules, and **WayVNC** remote desktop access.

---

## 1. Hardware & Software Prerequisites

* **Raspberry Pi:** Raspberry Pi 4 Model B (**8GB RAM**).
* **microSD Card:** 32 GB minimum (**64 GB or 128 GB Application Class A2 / U3 High-Endurance** microSD card strongly recommended for desktop speed and longevity).
* **Card Reader:** USB microSD card reader for your Windows PC.
* **Power Supply:** Official Raspberry Pi 15W (5.1V / 3A) USB-C power supply.
* **Peripherals:** Micro-HDMI to HDMI cable, monitor, USB keyboard, and USB mouse (for local desktop use), plus Ethernet or Wi-Fi for remote access.
* **Flashing Software (Windows):**
  * [Raspberry Pi Imager](https://www.raspberrypi.com/software/) (Recommended for `.img.xz` images)
  * [Rufus](https://rufus.ie/) (Alternative for `.iso` or extracted `.img` files)

---

## 2. Method 1: Community `omarchy-4-pi` Prebuilt Image (Recommended)

The `omarchy-4-pi` project provides an Arch Linux ARM + Hyprland image pre-tuned for Raspberry Pi 4 hardware, Wayland/DRM graphics, and the full 8GB RAM profile. Because GitHub limits individual release files to 2 GB, the image is split into multiple `.part*` files.

### Step 2A: Build & Verify the Image with `build-omarchy-pi.ps1`

1. Save the companion **`build-omarchy-pi.ps1`** script to your Windows PC (for example, in `Downloads`).
2. Press **Win + X** and open **Terminal** or **Windows PowerShell**.
3. Run the script to automatically download the latest release parts from [Omarchy 4 Pi Releases](https://github.com/pkyanam/omarchy-4-pi/releases), join them into a single `.img.xz` archive, and verify its SHA-256 checksum:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
& "$env:USERPROFILE\Documents\ns-scripts\build-omarchy-pi.ps1"
```

> **Manual Download Alternative:** If you prefer downloading via browser, visit the [Omarchy 4 Pi Releases](https://github.com/pkyanam/omarchy-4-pi/releases) page, download all `omarchy-4-pi-*.img.xz.part*` files and the `.sha256` file into `Downloads`, and join them in `cmd.exe` using `copy /b omarchy-4-pi-*.img.xz.part* omarchy-4-pi.img.xz`.

---

### Step 2B: Flash the Image to Your microSD Card

1. Insert your microSD card into your Windows PC using a card reader.
2. Download, install, and launch [Raspberry Pi Imager](https://www.raspberrypi.com/software/).
3. Click **Choose Device** -> Select **Raspberry Pi 4**.
4. Click **Choose OS** -> Scroll to the bottom and select **Use custom** -> Browse to `%USERPROFILE%\Downloads\omarchy-4-pi\` and select the assembled `.img.xz` file.
5. Click **Choose Storage** -> Select your **microSD card** (double-check the drive letter and size so you do not overwrite another drive).
6. **Important OS Customization Note:** When prompted *"Would you like to apply OS customisation settings?"*, click **No** (Arch-based images use a different boot/cloud-init layout than Raspberry Pi OS, so Raspberry Pi Imager's built-in customization menu does not reliably configure Arch users or Wi-Fi). Use **Section 4** below instead.
7. Click **Yes** to confirm erasing the microSD card and wait for writing and verification to complete.

---

## 3. Method 2: Official Upstream Omarchy ARM ISO (Alternative)

If you want to test the official upstream ARM build instead of the Pi-specific community image:

1. Download the **ARM64 ISO** from the official [Omarchy](https://omarchy.org/) website.
2. Download and run [Rufus](https://rufus.ie/) on Windows.
3. Under **Device**, select your **microSD card**.
4. Click **SELECT** and choose the downloaded Omarchy ARM `.iso` file.
5. Leave **Partition scheme** as `GPT` and **Target system** as `UEFI (non CSM)`.
6. Click **START**, choose **Write in DD Image mode** if prompted, and wait for completion.

---

## 4. Pre-Boot Staging on Windows (`BOOT` Partition)

Because Windows cannot natively write into the Linux `ext4` root filesystem inside the flashed image, stage your SSH public key, Wi-Fi credentials, and the **`firstboot-net.sh`** script onto the FAT32 `BOOT` partition right after flashing.

1. Unplug and re-insert your microSD card reader into your Windows PC (cancel any Windows *"You need to format the disk"* popups for the Linux root partition) and open the `BOOT` drive letter in File Explorer.

### Step 4A: Generate an Ed25519 SSH Key on Windows

Open **Windows Terminal** or **PowerShell** and generate an SSH key pair (if you don't already have one):

```powershell
ssh-keygen -t ed25519 -C "windows-to-omarchy-pi4"
```

Copy your public key onto the `BOOT` partition (replace `D:` with your microSD `BOOT` drive letter):

```powershell
Copy-Item "$env:USERPROFILE\.ssh\id_ed25519.pub" "D:\authorized_keys"
```

### Step 4B: Stage `firstboot-net.sh` onto `BOOT`

1. Open **`firstboot-net.sh`** in a text editor (such as Notepad++ or VS Code) and optionally fill in your `ZT_NETWORK_ID`, `ENABLE_ZT_SUBNET_ROUTER="true"`, or static LAN IP settings at the top of the file.
2. Copy **`firstboot-net.sh`** to the root of the `BOOT` partition (`D:\firstboot-net.sh`).

### Step 4C: Optional Pre-Boot Wi-Fi (`wpa_supplicant.conf`)

If you are not connecting via Ethernet on first boot, create a plain text file named `wpa_supplicant.conf` on `BOOT` (ensure Windows does not add `.txt`):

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

Safely eject the microSD card from Windows.

---

## 5. First Boot & Running `firstboot-net.sh`

1. Insert the microSD card into the underside slot of your **Raspberry Pi 4 Model B**.
2. Connect your **micro-HDMI cable** (`HDMI0`, closest to the USB-C power port), **keyboard**, **mouse**, and **Ethernet cable** (or use Wi-Fi).
3. Connect the **USB-C power supply** to boot the Pi and complete the initial on-screen user account and timezone setup.
4. Open a terminal (`Super + Return`) and run the staged first-boot network script:

```bash
sudo bash /boot/firstboot-net.sh
```

This single script automates:
* Setting the hostname to `omarchy-pi4` and enabling **mDNS** (`omarchy-pi4.local`) via `avahi-daemon`.
* Enabling `sshd` and importing `/boot/authorized_keys` into `~/.ssh/authorized_keys` with proper permissions.
* Installing and starting **`zerotier-one`** (and joining `ZT_NETWORK_ID` if configured).
* Optionally configuring **ZeroTier LAN subnet routing** (`ip_forward` + `nftables` masquerading).
* Installing **WayVNC** pre-configured to listen strictly on `127.0.0.1:5900` for SSH-tunneled remote desktop access.
* Applying volatile RAM `journald` settings to protect your microSD card.

### Hardening SSH After Verifying Key Login

Once you confirm you can SSH into the Pi from Windows without a password (`ssh <user>@omarchy-pi4.local`), disable SSH password logins on the Pi:

```bash
echo "PasswordAuthentication no" | sudo tee /etc/ssh/sshd_config.d/99-disable-passwords.conf
sudo systemctl reload sshd
```

---

## 6. ZeroTier & LAN Subnet Routing Setup

### Step 6A: Join & Authorize Your ZeroTier Network

If you did not set `ZT_NETWORK_ID` inside `firstboot-net.sh`, join your network manually on the Pi:

```bash
sudo zerotier-cli join <YOUR_16_CHAR_NETWORK_ID>
```

1. Log in to [ZeroTier Central](https://my.zerotier.com/).
2. Open your network and check the **Auth** box next to your Raspberry Pi (`omarchy-pi4`).
3. Note the **Managed IP** assigned to your Pi (for example, `10.147.20.42`).

### Step 6B: Enable LAN Subnet Routing (Access Your Entire Home LAN via ZeroTier)

If you want your Windows PC (or phone/laptop) on ZeroTier to reach other devices on your home LAN (such as your router, NAS, or Proxmox/Docker hosts) through the Raspberry Pi:

1. Ensure `ENABLE_ZT_SUBNET_ROUTER="true"` and `LAN_INTERFACE="eth0"` (or `"wlan0"`) were enabled when running `firstboot-net.sh`.
2. In **ZeroTier Central** -> **Settings** -> **Managed Routes**, add a route pointing your home LAN subnet to the Pi's ZeroTier Managed IP:
   * **Destination:** `192.168.1.0/24` *(replace with your actual home LAN subnet)*
   * **Via:** `10.147.20.42` *(replace with your Pi's ZeroTier Managed IP)*
3. Click **Submit**. Any authorized device on your ZeroTier network can now ping and access `192.168.1.x` devices directly through the Pi.

---

## 7. Windows `~/.ssh/config` (mDNS, ZeroTier, Port Forwarding & Jump Host)

Add the following block to `C:\Users\<YourWindowsUser>\.ssh\config` on your Windows PC (replacing `<pi-user>` and `<pi-zerotier-ip>` with your actual values):

```sshconfig
# 1. Direct Local LAN Connection via mDNS
Host omarchy-lan
    HostName omarchy-pi4.local
    User <pi-user>
    IdentityFile ~/.ssh/id_ed25519
    ServerAliveInterval 30

# 2. Remote ZeroTier Connection (Works from anywhere)
Host omarchy-zt
    HostName <pi-zerotier-ip>
    User <pi-user>
    IdentityFile ~/.ssh/id_ed25519
    ServerAliveInterval 30
    # Forward local Windows ports over SSH:
    # - 5900: WayVNC graphical desktop
    # - 8080: Any local web service running on port 80/8080 on the Pi
    LocalForward 127.0.0.1:5900 127.0.0.1:5900
    LocalForward 127.0.0.1:8080 127.0.0.1:80

# 3. Use the Raspberry Pi over ZeroTier as an SSH Jump Host to other LAN servers
Host home-nas
    HostName 192.168.1.100
    User admin
    ProxyJump omarchy-zt
    IdentityFile ~/.ssh/id_ed25519

# Wildcard rule: SSH to any 192.168.1.* host on your home LAN via the Pi
Host 192.168.1.*
    ProxyJump omarchy-zt
    IdentityFile ~/.ssh/id_ed25519
```

With this configuration in place:
* Run `ssh omarchy-lan` when on your home network.
* Run `ssh omarchy-zt` when traveling or remote to connect over ZeroTier and open the WayVNC tunnel automatically.
* Run `ssh home-nas` or `ssh user@192.168.1.55` to jump seamlessly into other home LAN machines even if subnet routing is turned off.

---

## 8. Headless Desktop & WayVNC Remote Access

### Step 8A: Configure Headless Virtual Display in Hyprland

So Hyprland initializes a virtual screen even when no HDMI monitor is plugged into the Pi, add this line to `~/.config/hypr/hyprland.conf` on the Pi:

```ini
monitor = HEADLESS-1, 1920x1080@60, 0x0, 1
```

*(Alternatively, plug a $5 HDMI dummy plug into `HDMI0`.)*

### Step 8B: Launch WayVNC & Connect from Windows

Because `firstboot-net.sh` binds WayVNC strictly to `127.0.0.1:5900`, the VNC session is never exposed unencrypted on your LAN or ZeroTier interface—it is only reachable through your encrypted SSH tunnel.

1. **Start WayVNC on the Pi** (or add `exec-once = wayvnc 127.0.0.1 5900` to `~/.config/hypr/hyprland.conf` to start it automatically with Hyprland):
   ```bash
   wayvnc 127.0.0.1 5900 &
   ```
2. **Open the SSH tunnel from Windows PowerShell:**
   ```powershell
   ssh -N omarchy-zt
   ```
   *(Or use `ssh -N -L 5900:127.0.0.1:5900 omarchy-lan` when on your local LAN.)*
3. **Connect with a VNC client on Windows** (such as [TigerVNC Viewer](https://tigervnc.org/) or [RealVNC Viewer](https://www.realvnc.com/en/connect/download/viewer/)):
   * Connect to **`127.0.0.1:5900`** to view and control your live Hyprland desktop.

---

## 9. Post-Install Verification & 8GB RAM / microSD Optimization

Run these commands on the Pi to verify hardware recognition and maximize microSD lifespan:

```bash
# 1. Confirm all ~8GB of RAM is recognized
free -h

# 2. Run the omarchy-4-pi hardware diagnostic check (Method 1)
omarchy-pi-check

# 3. Ensure /tmp is mounted as RAM-backed tmpfs in /etc/fstab
grep -q "tmpfs /tmp" /etc/fstab || echo "tmpfs   /tmp    tmpfs   defaults,noatime,nosuid,nodev,mode=1777,size=2G   0   0" | sudo tee -a /etc/fstab

# 4. Update all system packages
sudo pacman -Syu
```

---

## 10. Essential Omarchy Keyboard Shortcuts (Local & WayVNC Desktop)

| Action | Shortcut |
| :--- | :--- |
| **Open Terminal** | `Super + Return` |
| **Application Launcher** | `Super + Space` |
| **Omarchy System Menu** | `Super + Alt + Space` |
| **Close Active Window** | `Super + W` |
| **Switch Workspaces** | `Super + 1..9` |
| **Toggle Floating Window** | `Super + T` |
| **Toggle Fullscreen** | `Super + F` |
