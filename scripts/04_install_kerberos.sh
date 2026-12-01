#!/usr/bin/env bash
# ==============================================================================
# Script: 04_install_kerberos.sh
# Purpose: Install and configure MIT Kerberos KDC and admin-server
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

KERBEROS_REALM="${KERBEROS_REALM:-LPS.UFRJ.BR}"
KERBEROS_KDC="${KERBEROS_KDC:-auth-server.lps.ufrj.br}"
KERBEROS_ADMIN_SERVER="${KERBEROS_ADMIN_SERVER:-auth-server.lps.ufrj.br}"
LDAP_ADMIN_PASSWORD="${LDAP_ADMIN_PASSWORD:-changeme}"

echo "=========================================================="
echo " [04] Installing and Configuring Kerberos KDC"
echo " Realm: ${KERBEROS_REALM} | KDC: ${KERBEROS_KDC}"
echo "=========================================================="

if [[ $EUID -ne 0 ]]; then
    echo "[-] Error: This script must be run as root (or with sudo)."
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive

# Preseed Kerberos debconf selections
echo "[+] Preseeding Kerberos debconf selections..."
debconf-set-selections <<EOF
krb5-config krb5-config/default_realm string ${KERBEROS_REALM}
krb5-config krb5-config/kerberos_servers string ${KERBEROS_KDC}
krb5-config krb5-config/admin_server string ${KERBEROS_ADMIN_SERVER}
krb5-config krb5-config/add_servers boolean true
krb5-kdc krb5-kdc/debconf boolean true
krb5-admin-server krb5-admin-server/newrealm note
EOF

echo "[+] Installing krb5-kdc and krb5-admin-server..."
apt-get install -y --no-install-recommends krb5-kdc krb5-admin-server krb5-user

# Deploy configurations
echo "[+] Deploying krb5.conf and kadm5.acl..."
if [[ -f "${BASE_DIR}/files/krb5.conf" ]]; then
    cp -f "${BASE_DIR}/files/krb5.conf" /etc/krb5.conf
fi

if [[ -f "${BASE_DIR}/files/kadm5.acl" ]]; then
    mkdir -p /etc/krb5kdc
    cp -f "${BASE_DIR}/files/kadm5.acl" /etc/krb5kdc/kadm5.acl
fi

# Create logging directory
mkdir -p /var/log/kerberos
touch /var/log/kerberos/{krb5kdc,kadmin,krb5lib}.log
chmod -R 750 /var/log/kerberos

# Allow krb5-kdc and krb5-admin-server to write logs under Debian 13 systemd ProtectSystem=strict
for svc in krb5-kdc krb5-admin-server; do
    mkdir -p "/etc/systemd/system/${svc}.service.d"
    cat << 'EOF' > "/etc/systemd/system/${svc}.service.d/override.conf"
[Service]
ReadWritePaths=/var/log/kerberos
EOF
done
if [[ ! -f /.dockerenv ]]; then
    systemctl daemon-reload 2>/dev/null || true
fi

# Initialize realm if not already created
if [[ ! -f /etc/krb5kdc/principal ]]; then
    echo "[+] Initializing new Kerberos realm ${KERBEROS_REALM}..."
    kdb5_util create -s -P "${LDAP_ADMIN_PASSWORD}" || true
fi

# Restart Kerberos services
echo "[+] Starting Kerberos services..."
systemctl enable krb5-kdc || true
systemctl restart krb5-kdc || true
systemctl enable krb5-admin-server || true
systemctl restart krb5-admin-server || true

# Setup standard password policies and default admin principals
echo "[+] Configuring standard Kerberos password policies..."
kadmin.local -q "add_policy -minlength 8 -minclasses 3 admin" || true
kadmin.local -q "add_policy -minlength 8 -minclasses 4 host" || true
kadmin.local -q "add_policy -minlength 8 -minclasses 4 service" || true
kadmin.local -q "add_policy -minlength 8 -minclasses 2 user" || true

echo "[+] Creating root/admin and cluster/admin principals..."
kadmin.local -q "add_principal -policy admin -pw ${LDAP_ADMIN_PASSWORD} root/admin" || true
kadmin.local -q "add_principal -policy admin -pw ${LDAP_ADMIN_PASSWORD} cluster/admin" || true

echo "[✔] Kerberos KDC configured and running."
