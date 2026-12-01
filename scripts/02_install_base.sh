#!/usr/bin/env bash
# ==============================================================================
# Script: 02_install_base.sh
# Purpose: Update repositories, install base utilities, NFS market_place & NTP
# Target OS: Debian GNU/Linux 13 (Trixie)
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(dirname "$SCRIPT_DIR")"
ENV_FILE="${BASE_DIR}/config.env"

if [[ -f "$ENV_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$ENV_FILE"
fi

NFS_MARKETPLACE="${NFS_MARKETPLACE:-10.1.1.202:/volume1/market_place}"

echo "=========================================================="
echo " [02] Installing Base Dependencies, NFS market_place & NTP"
echo "=========================================================="

if [[ $EUID -ne 0 ]]; then
    echo "[-] Error: This script must be run as root (or with sudo)."
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive

echo "[+] Updating apt repositories..."
apt-get update -y

echo "[+] Installing essential management, NFS, NTP, and networking tools..."
apt-get install -y --no-install-recommends \
    ca-certificates \
    locales \
    systemd-timesyncd \
    nfs-common \
    curl \
    wget \
    vim \
    net-tools \
    iproute2 \
    dnsutils \
    ufw \
    sudo \
    debconf-utils \
    python3 \
    python3-pip \
    python3-typer \
    python3-rich

# Configure and generate UTF-8 locales to prevent SSH setlocale warnings
echo "[+] Configuring system locales (en_US.UTF-8, pt_BR.UTF-8)..."
sed -i 's/^# *\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen 2>/dev/null || true
sed -i 's/^# *\(pt_BR.UTF-8 UTF-8\)/\1/' /etc/locale.gen 2>/dev/null || true
locale-gen 2>/dev/null || true
update-locale LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 2>/dev/null || true

# Prevent macOS/remote SSH clients from pushing invalid LC_CTYPE=UTF-8 into Linux sessions
if [[ -f /etc/ssh/sshd_config ]]; then
    sed -i 's/^[[:space:]]*AcceptEnv/#AcceptEnv/' /etc/ssh/sshd_config
    if [[ ! -f /.dockerenv ]]; then
        systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || true
    fi
fi

# Configure resilient NFS mount for /mnt/market_place (used by auth-backup dumps)
echo "[+] Configuring NFS mount /mnt/market_place (${NFS_MARKETPLACE})..."
mkdir -p /mnt/market_place

if ! grep -qs "/mnt/market_place" /etc/fstab; then
    echo "${NFS_MARKETPLACE} /mnt/market_place nfs _netdev,nofail,nolock,timeo=14,retrans=2,rsize=32768,wsize=32768,bg,intr,sync 0 0" >> /etc/fstab
    echo "   + Added /mnt/market_place to /etc/fstab"
fi

# Configure short systemd timeout for unmounting network shares during shutdown/reboot
mkdir -p /etc/systemd/system.conf.d
cat << 'EOF' > /etc/systemd/system.conf.d/50-nfs-shutdown.conf
[Manager]
DefaultTimeoutStopSec=10s
EOF

if [[ ! -f /.dockerenv ]]; then
    systemctl daemon-reload 2>/dev/null || true
    mount -a 2>/dev/null || true
    systemctl enable systemd-timesyncd 2>/dev/null || true
    systemctl restart systemd-timesyncd 2>/dev/null || true
    timedatectl set-ntp true 2>/dev/null || true
fi

echo "[✔] Base utilities, NFS market_place, locales, and NTP configured successfully."
