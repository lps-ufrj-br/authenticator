#!/usr/bin/env bash
# ==============================================================================
# Script: 06_setup_tools.sh
# Purpose: Deploy / update all CLI tools from files/tools/ to /usr/local/sbin
#          and ensure Python CLI dependencies & local root LDAPI ACL
# Target OS: Debian GNU/Linux 13 (Trixie)
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="$(dirname "$SCRIPT_DIR")"
TOOLS_SRC_DIR="${BASE_DIR}/files/tools"
TOOLS_DST_DIR="/usr/local/sbin"
AUTH_ENV_DIR="/etc/lps-auth"
ENV_FILE="${BASE_DIR}/config.env"

if [[ -f "${ENV_FILE}" ]]; then
    # shellcheck disable=SC1090
    source "${ENV_FILE}"
fi

echo "=========================================================="
echo " [06] Installing / Updating Authenticator CLI Tools"
echo " Source: ${TOOLS_SRC_DIR} -> ${TOOLS_DST_DIR}"
echo "=========================================================="

if [[ $EUID -ne 0 ]]; then
    echo "[-] Error: This script must be run as root (or with sudo)." >&2
    exit 1
fi

if [[ ! -d "${TOOLS_SRC_DIR}" ]]; then
    echo "[-] Error: Tools directory not found: ${TOOLS_SRC_DIR}" >&2
    exit 1
fi

# Ensure Python CLI dependencies (typer, rich, pydantic)
if ! python3 -c "import typer, rich, pydantic" >/dev/null 2>&1; then
    echo "[+] Installing Python CLI dependencies (typer, rich, pydantic)..."
    if ! command -v pip3 >/dev/null 2>&1; then
        apt-get update -y && DEBIAN_FRONTEND=noninteractive apt-get install -y python3-pip
    fi
    pip3 install --quiet --break-system-packages typer rich pydantic 2>/dev/null || pip3 install --quiet typer rich pydantic
fi

# Persist resolved auth environment defaults for tools run from any directory
mkdir -p "${AUTH_ENV_DIR}"
cat <<EOF > "${AUTH_ENV_DIR}/.env"
LDAP_BASE_DN=${LDAP_BASE_DN:-dc=lps,dc=ufrj,dc=br}
KERBEROS_REALM=${KERBEROS_REALM:-LPS.UFRJ.BR}
LDAP_LOCAL_URI=${LDAP_LOCAL_URI:-ldapi:///}
EOF
chmod 0644 "${AUTH_ENV_DIR}/.env"

# Ensure local root (uid=0, gid=0 via ldapi:/// EXTERNAL) can manage MDB database
if command -v ldapsearch >/dev/null 2>&1 && command -v ldapmodify >/dev/null 2>&1; then
    if ldapsearch -Q -Y EXTERNAL -H ldapi:/// -b cn=config "(olcDatabase={1}mdb)" olcAccess 2>/dev/null | grep -q "olcDatabase={1}mdb"; then
        if ! ldapsearch -Q -Y EXTERNAL -H ldapi:/// -b cn=config "(olcDatabase={1}mdb)" olcAccess 2>/dev/null | grep -q "gidNumber=0+uidNumber=0,cn=peercred,cn=external,cn=auth"; then
            echo "[+] Enabling local root SASL EXTERNAL manage ACL on olcDatabase={1}mdb..."
            ldapmodify -Q -Y EXTERNAL -H ldapi:/// <<'LDIF' || true
dn: olcDatabase={1}mdb,cn=config
changetype: modify
add: olcAccess
olcAccess: {0}to * by dn.exact=gidNumber=0+uidNumber=0,cn=peercred,cn=external,cn=auth manage by * break
LDIF
        fi
    fi
fi

mkdir -p "${TOOLS_DST_DIR}"

INSTALLED_COUNT=0
for tool_path in "${TOOLS_SRC_DIR}"/*; do
    [[ -f "${tool_path}" ]] || continue
    tool_name="$(basename "${tool_path}")"
    case "${tool_name}" in
        .*|README*|*.md)
            continue
            ;;
    esac

    install -o root -g root -m 0755 "${tool_path}" "${TOOLS_DST_DIR}/${tool_name}"
    echo "[+] Installed: ${TOOLS_DST_DIR}/${tool_name} (root:root 0755)"
    INSTALLED_COUNT=$((INSTALLED_COUNT + 1))
done

echo "[✔] Deployed ${INSTALLED_COUNT} tool(s) to ${TOOLS_DST_DIR}."
