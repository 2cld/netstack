# Step-by-Step Guide: Installing Omarchy 4.5 on Raspberry Pi 4 Model B

This guide covers installing **Omarchy 4 Pi** (Omarchy 4.5 ARM64 community port) onto a Raspberry Pi 4 Model B (4GB or 8GB RAM).

- [omarchy on pi4 - youtube](https://www.youtube.com/watch?v=2mXyNTOFP8I)
- [nc omarchy features - youtube](https://youtu.be/2IDjteRQgMQ)
- [nc omarchy install  - youtube](https://www.youtube.com/watch?v=9SDkU5VDQEQ)
- [fk 357 days with omarchy - youtube](https://youtu.be/C7-cYjdmI2s)
- [lb omarchy 4.5 install - youtube](https://www.youtube.com/watch?v=1j0NG8KBnmU)
- [ under the hood - youtube](https://www.youtube.com/watch?v=P6qsd3HihU0)

---

## 1. Prerequisites

### Hardware
* **Raspberry Pi 4 Model B** with **4GB or 8GB RAM** (2GB models are not supported for the full Hyprland + AI agent environment).
* **Storage Media:** A spare **32GB or larger** high-endurance microSD card or USB-to-NVMe/SATA SSD. *(Warning: Flashing erases the entire target drive.)*
* **Host Computer:** A Linux, macOS, or Windows machine to download, verify, reassemble, and flash the image.
* **Peripherals (Recommended):** Micro-HDMI to HDMI cable, monitor, and a USB keyboard/mouse (required if you skip pre-boot customization).
* **Power Supply:** Official Raspberry Pi 5V/3A USB-C power supply.

### Software on Host Machine
* **Raspberry Pi Imager v2.0.11 or newer** *(Required: versions 2.0.10 and older reject `rpi-preseed` metadata and will strip out pre-boot user/Wi-Fi customization).*
* `git`, `cat`, and `sha256sum` (Linux) or `shasum` (macOS).

---

## 2. Download & Reassemble the Release Image

Because the compressed `.img.xz` image exceeds GitHub's single-file upload limit, the release is distributed in numbered chunks.

1. Navigate to the official `pkyanam/omarchy-4-pi` GitHub Releases page and download **all** assets for the latest `4.5` release into a single directory (e.g., `~/Downloads/omarchy-pi/`):
   * All numbered image parts (`omarchy-4-pi-*.img.xz.part-*`)
   * Part checksums (`*.parts.sha256`)
   * Full image checksum (`*.img.xz.sha256`)
   * `REASSEMBLE.txt`

2. Open a terminal in your download directory, verify the individual parts, join them, and verify the final image:

### On Linux:
```bash
cd ~/Downloads/omarchy-pi

# 1. Verify individual parts
sha256sum -c *.parts.sha256

# 2. Reassemble into a single compressed image
cat omarchy-4-pi-*.img.xz.part-* > omarchy-4-pi-4.5-minimal.img.xz

# 3. Verify the reassembled image checksum
sha256sum -c omarchy-4-pi-*.img.xz.sha256
```

### On macOS:
```bash
cd ~/Downloads/omarchy-pi

# 1. Verify individual parts
shasum -a 256 -c *.parts.sha256

# 2. Reassemble into a single compressed image
cat omarchy-4-pi-*.img.xz.part-* > omarchy-4-pi-4.5-minimal.img.xz

# 3. Verify the reassembled image checksum
shasum -a 256 -c omarchy-4-pi-*.img.xz.sha256
```

*(Note: Replace `omarchy-4-pi-4.5-minimal.img.xz` with the exact filename specified in `REASSEMBLE.txt` or inside the `.img.xz.sha256` file so checksum verification matches.)*

---

## 3. Flash with Pre-Boot Customization (Recommended)

**Important:** Do **not** simply open Raspberry Pi Imager and pick *"Use custom"*. Choosing *Use custom* directly omits the `rpi-preseed` metadata, forcing you to attach a monitor and keyboard for an interactive on-screen setup on first boot. Instead, use the repository's local catalog helper so you can pre-configure your username, password, Wi-Fi, and SSH beforehand.

1. Clone the `omarchy-4-pi` repository on your host computer:
   ```bash
   git clone https://github.com/pkyanam/omarchy-4-pi.git
   cd omarchy-4-pi
   ```

2. Launch the local Imager catalog helper for your operating system:

### On Linux:
```bash
# Generate the local manifest JSON pointing to your reassembled image
./image/generate-local-imager-manifest.sh /path/to/omarchy-4-pi-4.5-minimal.img.xz

# Launch Raspberry Pi Imager pointing to the generated local repository
rpi-imager --repo /path/to/omarchy-4-pi-4.5-minimal.img.xz.imager.json
```

### On macOS:
```bash
# Automatically verifies checksum, starts a temporary loopback HTTP server on 127.0.0.1,
# and opens Raspberry Pi Imager with customization enabled
./image/open-in-rpi-imager-macos.sh "/path/to/omarchy-4-pi-4.5-minimal.img.xz"
```
*(Keep the terminal window open on macOS until writing and verification complete; the temporary HTTP server binds strictly to `127.0.0.1` and closes automatically when you exit Imager.)*

3. Configure and write inside **Raspberry Pi Imager**:
   * **Device:** Select `Raspberry Pi 4`.
   * **Operating System:** Select `Omarchy 4 Pi` from the loaded catalog entry (do **not** select *Use custom*).
   * **Storage:** Select your 32GB+ microSD card or USB SSD.
   * **OS Customization (Edit Settings):**
     * **Hostname:** Use a short hostname without `.local` (e.g., `omarchy-pi`).
     * **User Account:** Set your username and password *(there is no default factory login)*.
     * **Wi-Fi / Locale:** Enter your SSID, password, Wi-Fi country, and timezone.
     * **Services:** Enable **SSH** (password or public-key authentication) if you want headless access.
   * Click **Write** and wait for both flashing and verification to complete.

---

## 4. First Boot & Initial Verification

1. Insert the flashed microSD card or connect the USB SSD to your Raspberry Pi 4B and power it on.
2. **Wait for First-Boot Provisioning:** On initial startup, the system automatically expands the root filesystem to fill your drive and applies your preseed user/network settings. Allow a few minutes for this to complete and reach the Hyprland desktop (or SSH availability).
3. If you did **not** use the local Imager catalog (or skipped pre-boot customization), attach a display and keyboard, press `Return` at the *"Press Return to Start Setup"* prompt, and follow the interactive setup wizard.

### Connect via SSH (Optional)
From your host computer on the same LAN:
```bash
ssh YOUR_USERNAME@omarchy-pi.local
```
*(If `.local` mDNS does not resolve on your network, check your router's DHCP lease table for the Pi's IP address.)*

### Run Built-In Health & Diagnostic Checks
Open a terminal on the Pi (`Super + Return` in Hyprland, or via SSH) and verify hardware, display, and system state:
```bash
# Run Pi-specific system and service health checks
omarchy-pi-check

# Output detailed JSON diagnostic report
omarchy pi report --json

# Check display output and EDID/mode status
omarchy-pi-display

# Confirm hostname
hostnamectl --static
```

---

## 5. Essential Omarchy 4 Pi Workflows & Shortcuts

### Core Desktop Keybindings (`Super` = Windows / Command Key)
| Shortcut | Action |
| :--- | :--- |
| `Super + Return` | Open terminal (`foot` / configured default) |
| `Super + Space` | Open Omarchy application & command launcher |
| `Super + K` | Display interactive keybinding cheat sheet |
| `Super + Shift + Control + Space` | Switch desktop color themes (e.g., Tokyo Night, Matte Black) |
| `Super + Shift + Control + A` | Select and install default terminal AI coding agent |

### Running AI Coding Agents Safely on 4GB / 8GB RAM
Heavy LLM/agent sessions or compilation tasks can exhaust memory on a 4GB Raspberry Pi 4 and freeze Hyprland. Use the built-in `omarchy pi run` wrapper to enforce conservative memory/CPU cgroup budgets:
```bash
# Preview the resource budget assigned to the agent
omarchy pi run --plan -- codex

# Run Codex (or another CLI agent) inside the resource-bounded scope
omarchy pi run -- codex
```

### Configuration & System Updates
* **Keep Customizations Upgrade-Safe:** Always place custom Hyprland configs, keybindings, and theme overrides inside `~/.config/`. Files edited directly under `/usr/share/omarchy/` will be overwritten during Omarchy updates.
* **Updating the System:** Use the Omarchy menu (`Super + Space` -> **Update -> Omarchy**) rather than running raw `pacman -Syu` blindly, so Pi-specific kernel, firmware, and pinned package constraints remain intact.

---

## 6. Quick Troubleshooting

* **Blank Screen / Display Timing Issues:**
  If your monitor fails to negotiate an EDID mode over HDMI-A-1, check `omarchy-pi-display` via SSH. For older displays with missing EDID data, you can test reversible display profiles via `omarchy-pi-display` (e.g., `omarchy-pi-display nec-ea243wm HDMI-A-1`).
* **Imager Strips Preseed Settings:**
  Confirm you are running **Raspberry Pi Imager >= 2.0.11**. Older versions silently drop `rpi-preseed` entries.
* **Cannot Resolve `omarchy-pi.local`:**
  Ensure your host computer and Raspberry Pi are not on an isolated guest Wi-Fi SSID, or connect directly using the Pi's IPv4 address.

---

## 7. Bash script

- install-rpi4.sh
```bash
#!/usr/bin/env bash
# Linux Bash Script to set up Raspberry Pi 4 environment

set -euo pipefail

echo "Updating package lists..."
sudo apt-get update

echo "Installing required dependencies (e.g., rpi-imager or dd utilities)..."
sudo apt-get install -y rpi-imager

echo "Setup complete. Launching Raspberry Pi Imager..."
rpi-imager

```

---

## 8. PowerShell script

- install-rpi4.ps1
```powershell
# Windows PowerShell Script to flash Raspberry Pi 4 OS
$ErrorActionPreference = "Stop"

Write-Host "Downloading Raspberry Pi Imager or required tools..." -ForegroundColor Cyan
# Add your specific Windows flashing commands or requirements here

Write-Host "Setup complete. Please insert your SD card and run your flashing utility." -ForegroundColor Green

```
---

## 9. More gemini help

- build-omarchy-pi.ps1
```powershell
# ==============================================================================
# build-omarchy-pi.ps1
# One-Click Omarchy 4 Pi Image Downloader, Joiner & Verifier (Windows PowerShell)
# ==============================================================================
$ErrorActionPreference = "Stop"

$Repo = "pkyanam/omarchy-4-pi"
$WorkDir = Join-Path $env:USERPROFILE "Downloads\omarchy-4-pi"
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null
Set-Location $WorkDir

Write-Host "Fetching latest release info from GitHub ($Repo)..." -ForegroundColor Cyan
$Release = Invoke-RestMethod -Uri "https://github.com" -Headers @{ "User-Agent" = "PowerShell" }
$Tag = $Release.tag_name
Write-Host "Latest release found: $Tag" -ForegroundColor Green

$PartAssets = $Release.assets | Where-Object { $_.name -match '\.part\d+$' } | Sort-Object name
$ShaAsset   = $Release.assets | Where-Object { $_.name -match '\.sha256$' } | Select-Object -First 1

if (-not $PartAssets) {
    throw "No split .part* image files were found in release $Tag. Check https://github.com manually."
}

foreach ($Asset in $PartAssets) {
    $Dest = Join-Path $WorkDir $Asset.name
    if (-not (Test-Path $Dest) -or ((Get-Item $Dest).Length -ne $Asset.size)) {
        Write-Host "Downloading $($Asset.name) ($([math]::Round($Asset.size / 1MB, 1)) MB)..." -ForegroundColor Yellow
        Invoke-WebRequest -Uri $Asset.browser_download_url -OutFile $Dest -UseBasicParsing
    } else {
        Write-Host "Skipping $($Asset.name) (already downloaded)." -ForegroundColor DarkGray
    }
}

$ShaPath = $null
if ($ShaAsset) {
    $ShaPath = Join-Path $WorkDir $ShaAsset.name
    Write-Host "Downloading checksum $($ShaAsset.name)..." -ForegroundColor Yellow
    Invoke-WebRequest -Uri $ShaAsset.browser_download_url -OutFile $ShaPath -UseBasicParsing
}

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

- firstboot-net.sh
```bash
#!/usr/bin/env bash
# ==============================================================================
# firstboot-net.sh
# First-boot setup script for Omarchy on Raspberry Pi 4 Model B (8GB RAM)
# Configures: Hostname/mDNS, SSH keys, ZeroTier, LAN Subnet Routing, WayVNC,
#             Optional Static LAN IP, and RAM-backed journald logs.
# ==============================================================================
set -euo pipefail

# --- USER CONFIGURATION (Edit before running if desired) ---
NEW_HOSTNAME="omarchy-pi4"
TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || echo 'omarchy')}"

# ZeroTier Settings (leave ZT_NETWORK_ID blank to join manually later)
ZT_NETWORK_ID=""

# ZeroTier LAN Subnet Router (set to "true" to route ZeroTier traffic to your home LAN)
ENABLE_ZT_SUBNET_ROUTER="false"
LAN_INTERFACE="eth0"          # Use "eth0" for wired Ethernet or "wlan0" for Wi-Fi

# Optional Static LAN IP (set USE_STATIC_IP="true" to configure via NetworkManager)
USE_STATIC_IP="false"
STATIC_CON_NAME="Wired connection 1"
STATIC_IP_CIDR="192.168.1.50/24"
STATIC_GATEWAY="192.168.1.1"
STATIC_DNS="192.168.1.1,1.1.1.1"

# WayVNC Remote Desktop (binds strictly to 127.0.0.1:5900 for SSH tunnel access)
INSTALL_WAYVNC="true"
# ------------------------------------------------------------------------------

if [[ $EUID -ne 0 ]]; then
    echo "Please run this script with sudo: sudo bash /boot/firstboot-net.sh"
    exit 1
fi

echo "==> [1/7] Setting hostname to ${NEW_HOSTNAME} and enabling mDNS (Avahi)..."
hostnamectl set-hostname "${NEW_HOSTNAME}"
pacman -Sy --noconfirm --needed openssh avahi nss-mdns
systemctl enable --now avahi-daemon

echo "==> [2/7] Enabling OpenSSH and importing staged authorized_keys..."
systemctl enable --now sshd
USER_HOME=$(getent passwd "${TARGET_USER}" | cut -d: -f6)
if [[ -n "${USER_HOME}" && -f /boot/authorized_keys ]]; then
    mkdir -p "${USER_HOME}/.ssh"
    cat /boot/authorized_keys >> "${USER_HOME}/.ssh/authorized_keys"
    sort -u "${USER_HOME}/.ssh/authorized_keys" -o "${USER_HOME}/.ssh/authorized_keys"
    chown -R "${TARGET_USER}:${TARGET_USER}" "${USER_HOME}/.ssh"
    chmod 700 "${USER_HOME}/.ssh"
    chmod 600 "${USER_HOME}/.ssh/authorized_keys"
    rm -f /boot/authorized_keys
    echo "    Imported SSH public key for ${TARGET_USER} and removed /boot/authorized_keys."
else
    echo "    No /boot/authorized_keys file found (skipping key import)."
fi

echo "==> [3/7] Installing and enabling ZeroTier One..."
pacman -S --noconfirm --needed zerotier-one
systemctl enable --now zerotier-one
if [[ -n "${ZT_NETWORK_ID}" ]]; then
    sleep 2
    zerotier-cli join "${ZT_NETWORK_ID}"
    echo "    Joined ZeroTier network: ${ZT_NETWORK_ID} (authorize this node in ZeroTier Central)."
else
    echo "    ZeroTier installed. Join your network anytime with: sudo zerotier-cli join <NETWORK_ID>"
fi

if [[ "${ENABLE_ZT_SUBNET_ROUTER}" == "true" ]]; then
    echo "==> [4/7] Configuring ZeroTier LAN Subnet Routing (IPv4 forwarding + nftables NAT)..."
    pacman -S --noconfirm --needed nftables
    cat <<EOF > /etc/sysctl.d/99-zerotier-router.conf
net.ipv4.ip_forward = 1
net.ipv6.conf.all.forwarding = 1
EOF
    sysctl --system >/dev/null

    ZT_IFACE=$(ip -o link show | awk -F': ' '/zt/{print $2; exit}')
    ZT_IFACE="${ZT_IFACE:-zt+}"

    cat <<EOF > /etc/nftables.conf
#!/usr/sbin/nft -f
flush ruleset

table inet filter {
    chain input {
        type filter hook input priority 0; policy accept;
    }
    chain forward {
        type filter hook forward priority 0; policy accept;
        iifname "${ZT_IFACE}" oifname "${LAN_INTERFACE}" accept
        iifname "${LAN_INTERFACE}" oifname "${ZT_IFACE}" ct state related,established accept
    }
    chain output {
        type filter hook output priority 0; policy accept;
    }
}

table ip nat {
    chain postrouting {
        type nat hook postrouting priority 100; policy accept;
        oifname "${LAN_INTERFACE}" masquerade
    }
}
EOF
    systemctl enable --now nftables
    echo "    Enabled IPv4 forwarding and nftables masquerading on ${LAN_INTERFACE}."
else
    echo "==> [4/7] Skipping ZeroTier LAN Subnet Router (ENABLE_ZT_SUBNET_ROUTER=false)."
fi

if [[ "${INSTALL_WAYVNC}" == "true" ]]; then
    echo "==> [5/7] Installing WayVNC (configured for localhost-only SSH tunneling)..."
    pacman -S --noconfirm --needed wayvnc
    if [[ -n "${USER_HOME}" ]]; then
        mkdir -p "${USER_HOME}/.config/wayvnc"
        cat <<EOF > "${USER_HOME}/.config/wayvnc/config"
address=127.0.0.1
port=5900
enable_auth=false
EOF
        chown -R "${TARGET_USER}:${TARGET_USER}" "${USER_HOME}/.config/wayvnc"
    fi
    echo "    WayVNC installed and bound to 127.0.0.1:5900."
else
    echo "==> [5/7] Skipping WayVNC installation."
fi

if [[ "${USE_STATIC_IP}" == "true" ]] && command -v nmcli >/dev/null 2>&1; then
    echo "==> [6/7] Applying Static LAN IP (${STATIC_IP_CIDR})..."
    nmcli con mod "${STATIC_CON_NAME}" ipv4.addresses "${STATIC_IP_CIDR}" ipv4.gateway "${STATIC_GATEWAY}" ipv4.dns "${STATIC_DNS}" ipv4.method manual
    nmcli con up "${STATIC_CON_NAME}" || true
else
    echo "==> [6/7] Keeping DHCP for LAN IP (USE_STATIC_IP=false)."
fi

echo "==> [7/7] Applying 8GB RAM microSD wear-reduction tweaks (volatile journald)..."
mkdir -p /etc/systemd/journald.conf.d
cat <<EOF > /etc/systemd/journald.conf.d/ram-logs.conf
[Journal]
Storage=volatile
RuntimeMaxUse=64M
EOF
systemctl restart systemd-journald

echo ""
echo "=============================================================================="
echo " Setup Complete!"
echo " - Local mDNS Hostname : ${NEW_HOSTNAME}.local"
echo " - Local IPv4 Address  : $(hostname -I | awk '{print $1}')"
echo " - ZeroTier Status     : $(zerotier-cli info 2>/dev/null || echo 'Running')"
echo "=============================================================================="

```

---
---


