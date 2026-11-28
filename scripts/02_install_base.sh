#!/usr/bin/env bash
# ==============================================================================
# Script: 02_install_base.sh
# Purpose: Update repositories and install base system utilities and Python deps
# Target OS: Debian GNU/Linux 13 (Trixie)
# ==============================================================================
set -euo pipefail

echo "=========================================================="
echo " [02] Installing Base System Dependencies and Utilities"
echo "=========================================================="

if [[ $EUID -ne 0 ]]; then
    echo "[-] Error: This script must be run as root (or with sudo)."
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive

echo "[+] Updating apt repositories..."
apt-get update -y

echo "[+] Installing essential management and networking tools..."
apt-get install -y --no-install-recommends \
    ca-certificates \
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

echo "[✔] Base system utilities installed successfully."
