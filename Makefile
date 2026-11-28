# ==============================================================================
# Makefile for LPS Authentication Server (OpenLDAP + Kerberos KDC)
# Target OS: Debian GNU/Linux 13 (Trixie)
# ==============================================================================

SHELL := /bin/bash
.DEFAULT_GOAL := help

ENV_FILE := config.env
include $(ENV_FILE)
export

.PHONY: help install configure-env test status dump restore clean

help:
	@echo "======================================================================"
	@echo " LPS Authentication Server (OpenLDAP + Kerberos KDC)"
	@echo "======================================================================"
	@echo "Available targets:"
	@echo "  make install        - Interactively configure and run full setup (01-05)"
	@echo "  make configure-env  - Prompt and generate $(ENV_FILE)"
	@echo "  make test           - Run full validation test in Debian 13 Docker"
	@echo "  make dump           - Dump LDAP and Kerberos databases via auth-backup"
	@echo "  make restore        - Restore LDAP and Kerberos databases from files/data"
	@echo "  make status         - Show LDAP and Kerberos service status"
	@echo "  make clean          - Clean temporary files and caches"
	@echo "======================================================================"

configure-env:
	@echo "--- Configuring $(ENV_FILE) ---"
	@read -p "Enter Auth Server IP [$(AUTH_SERVER_IP)]: " a_ip; \
	a_ip=$${a_ip:-$(AUTH_SERVER_IP)}; \
	read -p "Enter Auth Hostname [$(AUTH_HOSTNAME)]: " a_host; \
	a_host=$${a_host:-$(AUTH_HOSTNAME)}; \
	read -p "Enter Kerberos Realm [$(KERBEROS_REALM)]: " k_realm; \
	k_realm=$${k_realm:-$(KERBEROS_REALM)}; \
	read -p "Enter LDAP Base DN [$(LDAP_BASE_DN)]: " l_base; \
	l_base=$${l_base:-$(LDAP_BASE_DN)}; \
	echo "# Auto-generated config.env" > $(ENV_FILE); \
	echo "AUTH_SERVER_IP=\"$$a_ip\"" >> $(ENV_FILE); \
	echo "AUTH_NETMASK=\"$(AUTH_NETMASK)\"" >> $(ENV_FILE); \
	echo "AUTH_GATEWAY=\"$(AUTH_GATEWAY)\"" >> $(ENV_FILE); \
	echo "AUTH_HOSTNAME=\"$$a_host\"" >> $(ENV_FILE); \
	echo "DOMAIN_NAME=\"$(DOMAIN_NAME)\"" >> $(ENV_FILE); \
	echo "DNS_SERVER_IP=\"$(DNS_SERVER_IP)\"" >> $(ENV_FILE); \
	echo "LDAP_BASE_DN=\"$$l_base\"" >> $(ENV_FILE); \
	echo "LDAP_ORGANIZATION=\"$(LDAP_ORGANIZATION)\"" >> $(ENV_FILE); \
	echo "LDAP_ADMIN_DN=\"$(LDAP_ADMIN_DN)\"" >> $(ENV_FILE); \
	echo "LDAP_ADMIN_PASSWORD=\"$(LDAP_ADMIN_PASSWORD)\"" >> $(ENV_FILE); \
	echo "KERBEROS_REALM=\"$$k_realm\"" >> $(ENV_FILE); \
	echo "KERBEROS_KDC=\"$(KERBEROS_KDC)\"" >> $(ENV_FILE); \
	echo "KERBEROS_ADMIN_SERVER=\"$(KERBEROS_ADMIN_SERVER)\"" >> $(ENV_FILE); \
	echo "BACKUP_DIR=\"$(BACKUP_DIR)\"" >> $(ENV_FILE); \
	echo "LOCAL_DATA_DIR=\"$(LOCAL_DATA_DIR)\"" >> $(ENV_FILE); \
	echo "[✔] Saved configuration to $(ENV_FILE)"

install:
	@if [ "$$(id -u)" -ne 0 ]; then \
		echo "[-] Error: 'make install' must be run as root (or with sudo)."; \
		exit 1; \
	fi
	@echo "Starting full installation for LPS Authentication Server..."
	@bash scripts/01_setup_network.sh
	@bash scripts/02_install_base.sh
	@bash scripts/03_install_ldap.sh
	@bash scripts/04_install_kerberos.sh
	@bash scripts/05_configure_security.sh
	@echo "======================================================================"
	@echo "[✔] LPS Authentication Server installed successfully!"
	@echo "Use '/usr/local/sbin/auth-user --help' to manage users."
	@echo "Use '/usr/local/sbin/auth-backup --help' to dump/restore databases."
	@echo "======================================================================"

test:
	@bash tests/test_in_docker.sh

dump:
	@if command -v auth-backup >/dev/null 2>&1; then \
		auth-backup dump; \
	else \
		python3 files/tools/auth-backup dump; \
	fi

restore:
	@if command -v auth-backup >/dev/null 2>&1; then \
		auth-backup restore --source-dir files/data --force; \
	else \
		python3 files/tools/auth-backup restore --source-dir files/data --force; \
	fi

status:
	@systemctl status slapd --no-pager || true
	@systemctl status krb5-kdc --no-pager || true
	@systemctl status krb5-admin-server --no-pager || true

clean:
	@rm -rf /tmp/test-auth*
