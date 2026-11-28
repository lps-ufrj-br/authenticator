#!/usr/bin/env bash
# ==============================================================================
# Script: test_in_docker.sh
# Purpose: Validate authenticator (OpenLDAP + Kerberos) and CLI tools in Docker
# Target OS: Debian 13 (Trixie) in Docker
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
IMAGE="debian:trixie"
CONTAINER_NAME="test-authenticator-$(date +%s)"

echo "=========================================================="
echo " Running Authenticator Test in Docker (${IMAGE})"
echo "=========================================================="

if ! command -v docker >/dev/null 2>&1; then
    echo "[-] Error: docker is not installed or not in PATH."
    exit 1
fi

echo "[+] Starting Docker container: ${CONTAINER_NAME}..."
docker run -d --name "${CONTAINER_NAME}" -v "${REPO_DIR}:/workspace" -w /workspace "${IMAGE}" sleep 3600

cleanup() {
    echo "[+] Cleaning up Docker container..."
    docker rm -f "${CONTAINER_NAME}" >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "[+] Step 1: Installing base dependencies..."
docker exec "${CONTAINER_NAME}" bash -c "apt-get update -y && apt-get install -y --no-install-recommends bash sudo curl vim procps python3 python3-pip python3-typer python3-rich debconf-utils"

echo "[+] Step 2: Running OpenLDAP and Kerberos installers..."
docker exec "${CONTAINER_NAME}" bash scripts/03_install_ldap.sh
docker exec "${CONTAINER_NAME}" bash scripts/04_install_kerberos.sh
docker exec "${CONTAINER_NAME}" bash scripts/05_configure_security.sh

echo "[+] Step 3: Validating auth-user CLI tool..."
docker exec "${CONTAINER_NAME}" auth-user --help
docker exec "${CONTAINER_NAME}" auth-user list
docker exec "${CONTAINER_NAME}" auth-user create testuser --password secretpass123 --no-need-change
docker exec "${CONTAINER_NAME}" auth-user list
docker exec "${CONTAINER_NAME}" auth-user delete testuser --force

echo "[+] Step 4: Validating auth-backup CLI tool..."
docker exec "${CONTAINER_NAME}" auth-backup --help
docker exec "${CONTAINER_NAME}" auth-backup dump --target-dir /tmp/test_backup --no-nfs
docker exec "${CONTAINER_NAME}" ls -la /tmp/test_backup

echo "[+] Step 5: Testing MOTD banner output..."
docker exec "${CONTAINER_NAME}" /etc/update-motd.d/00-main-message

echo "=========================================================="
echo " [✔] All Authenticator tests passed successfully in Docker!"
echo "=========================================================="
