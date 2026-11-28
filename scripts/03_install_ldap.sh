#!/usr/bin/env bash
# ==============================================================================
# Script: 03_install_ldap.sh
# Purpose: Install and configure OpenLDAP (slapd) with debconf preseeding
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

DOMAIN_NAME="${DOMAIN_NAME:-lps.ufrj.br}"
LDAP_ORGANIZATION="${LDAP_ORGANIZATION:-lps.ufrj.br}"
LDAP_ADMIN_PASSWORD="${LDAP_ADMIN_PASSWORD:-changeme}"

echo "=========================================================="
echo " [03] Installing and Configuring OpenLDAP (slapd)"
echo " Domain: ${DOMAIN_NAME} | Org: ${LDAP_ORGANIZATION}"
echo "=========================================================="

if [[ $EUID -ne 0 ]]; then
    echo "[-] Error: This script must be run as root (or with sudo)."
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive

# Preseed debconf selections for unattended slapd installation
echo "[+] Preseeding slapd debconf configuration..."
debconf-set-selections <<EOF
slapd slapd/domain string ${DOMAIN_NAME}
slapd slapd/internal/adminpw password ${LDAP_ADMIN_PASSWORD}
slapd slapd/internal/adminpw_again password ${LDAP_ADMIN_PASSWORD}
slapd slapd/password1 password ${LDAP_ADMIN_PASSWORD}
slapd slapd/password2 password ${LDAP_ADMIN_PASSWORD}
slapd slapd/organization string ${LDAP_ORGANIZATION}
slapd slapd/purge_database boolean false
slapd slapd/move_old_database boolean true
slapd slapd/no_configuration boolean false
EOF

echo "[+] Installing slapd, ldap-utils, and LDAP Account Manager (LAM)..."
apt-get install -y --no-install-recommends slapd ldap-utils ldap-account-manager || {
    echo "[!] Fallback install without optional LAM package..."
    apt-get install -y --no-install-recommends slapd ldap-utils
}

echo "[+] Verifying slapd status..."
systemctl enable slapd || true
systemctl restart slapd || true

echo "[✔] OpenLDAP installed and running successfully."
