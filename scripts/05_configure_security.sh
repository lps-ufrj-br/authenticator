#!/usr/bin/env bash
# ==============================================================================
# Script: 05_configure_security.sh
# Purpose: Install CLI management tools, configure UFW firewall and MOTD banner
# Target OS: Debian GNU/Linux 13 (Trixie)
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(dirname "$SCRIPT_DIR")"

echo "=========================================================="
echo " [05] Configuring Security, Firewall, MOTD, and Management CLI"
echo "=========================================================="

if [[ $EUID -ne 0 ]]; then
    echo "[-] Error: This script must be run as root (or with sudo)."
    exit 1
fi

# 1. Install CLI tools to /usr/local/sbin
echo "[+] Installing management CLI tools..."
cp -f "${BASE_DIR}/files/tools/auth-user" /usr/local/sbin/auth-user
cp -f "${BASE_DIR}/files/tools/auth-backup" /usr/local/sbin/auth-backup
chmod 755 /usr/local/sbin/auth-user /usr/local/sbin/auth-backup

# 2. Configure welcome MOTD banner
echo "[+] Configuring MOTD welcome banner in /etc/update-motd.d/00-main-message..."
if [[ -f "${BASE_DIR}/files/00-main-message" ]]; then
    mkdir -p /etc/update-motd.d
    cp -f "${BASE_DIR}/files/00-main-message" /etc/update-motd.d/00-main-message
    chmod +x /etc/update-motd.d/00-main-message
fi

# 3. Configure UFW Firewall rules
echo "[+] Configuring UFW firewall rules for LDAP and Kerberos..."
if command -v ufw >/dev/null 2>&1; then
    # OpenSSH
    ufw allow OpenSSH || ufw allow 22/tcp
    # LDAP / LDAPS
    ufw allow 389/tcp comment "OpenLDAP TCP"
    ufw allow 636/tcp comment "LDAPS TCP"
    # Kerberos KDC & admin
    ufw allow 88/tcp comment "Kerberos KDC TCP"
    ufw allow 88/udp comment "Kerberos KDC UDP"
    ufw allow 464/tcp comment "Kerberos Password Admin TCP"
    ufw allow 464/udp comment "Kerberos Password Admin UDP"
    ufw allow 749/tcp comment "Kerberos kadmin TCP"
    echo "[+] UFW firewall rules configured."
fi

echo "[✔] Authenticator node security and tools setup complete."
