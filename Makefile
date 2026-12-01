# ==============================================================================
# Makefile for LPS Authentication Server (OpenLDAP + Kerberos KDC)
# Target OS: Debian GNU/Linux 13 (Trixie)
# ==============================================================================

SHELL := /bin/bash
.DEFAULT_GOAL := help

SCRIPTS_DIR := scripts
ENV_FILE := config.env

# ANSI Color Codes
C_RESET  := \033[0m
C_BOLD   := \033[1m
C_RED    := \033[31m
C_GREEN  := \033[32m
C_YELLOW := \033[33m
C_BLUE   := \033[34m
C_PURPLE := \033[35m
C_CYAN   := \033[36m

# Variables parsed cleanly from config.env (preserving hyphens, stripping quotes)
DEFAULT_HOSTNAME  ?= $(shell awk -F'=' '/^AUTH_HOSTNAME=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "auth-server")
DEFAULT_IP        ?= $(shell awk -F'=' '/^AUTH_SERVER_IP=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "146.164.147.3")
DEFAULT_GATEWAY   ?= $(shell awk -F'=' '/^AUTH_GATEWAY=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "146.164.147.1")
DEFAULT_NETMASK   ?= $(shell awk -F'=' '/^AUTH_NETMASK=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "255.255.255.0")
DEFAULT_DOMAIN    ?= $(shell awk -F'=' '/^DOMAIN_NAME=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "lps.ufrj.br")
DEFAULT_DNS       ?= $(shell awk -F'=' '/^DNS_SERVER_IP=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "146.164.147.2")
DEFAULT_REALM     ?= $(shell awk -F'=' '/^KERBEROS_REALM=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "LPS.UFRJ.BR")
DEFAULT_BASE_DN   ?= $(shell awk -F'=' '/^LDAP_BASE_DN=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "dc=lps,dc=ufrj,dc=br")
DEFAULT_ORG       ?= $(shell awk -F'=' '/^LDAP_ORGANIZATION=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "lps.ufrj.br")
DEFAULT_ADMIN_DN  ?= $(shell awk -F'=' '/^LDAP_ADMIN_DN=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "cn=admin,dc=lps,dc=ufrj,dc=br")
DEFAULT_ADMIN_PW  ?= $(shell awk -F'=' '/^LDAP_ADMIN_PASSWORD=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "changeme")
DEFAULT_BACKUP    ?= $(shell awk -F'=' '/^BACKUP_DIR=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "/mnt/market_place/data")
DEFAULT_LOCAL_DIR ?= $(shell awk -F'=' '/^LOCAL_DATA_DIR=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "files/data")
DEFAULT_NFS_MP    ?= $(shell awk -F'=' '/^NFS_MARKETPLACE=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "10.1.1.202:/volume1/market_place")
DEFAULT_ADMIN     ?= $(shell awk -F'=' '/^ADMIN_USER=/ {gsub(/["$${}]/, ""); split($$2, a, ":-"); print (length(a)>1 ? a[2] : a[1])}' $(ENV_FILE) 2>/dev/null || echo "cluster")

.PHONY: help check-root install network base ldap kerberos security setup-tools resolv configure-env test status dump restore reboot clean

help:
	@echo "=============================================================================="
	@echo "🔐 LPS Authentication Server (OpenLDAP + Kerberos KDC) - Debian 13"
	@echo "=============================================================================="
	@echo "🚀 Main Operations:"
	@printf "  $(C_CYAN)%-20s$(C_RESET) %s\n" "install" "Interactive automated installation (steps 1 through 6)"
	@printf "  $(C_CYAN)%-20s$(C_RESET) %s\n" "setup-tools" "Deploy/update all CLI tools from files/tools/ to /usr/local/sbin"
	@printf "  $(C_CYAN)%-20s$(C_RESET) %s\n" "configure-env" "Prompt and persist configuration to $(ENV_FILE)"
	@printf "  $(C_CYAN)%-20s$(C_RESET) %s\n" "reboot" "Reboot machine to apply kernel and service updates"
	@echo ""
	@echo "📋 Step-by-Step Installation:"
	@printf "  $(C_GREEN)%-20s$(C_RESET) %s\n" "[Step 1] network" "Configure static IP, hostname, DNS & kernel params"
	@printf "  $(C_GREEN)%-20s$(C_RESET) %s\n" "[Step 2] base" "Install base packages & Python CLI dependencies"
	@printf "  $(C_GREEN)%-20s$(C_RESET) %s\n" "[Step 3] ldap" "Install and configure OpenLDAP (slapd)"
	@printf "  $(C_GREEN)%-20s$(C_RESET) %s\n" "[Step 4] kerberos" "Install and configure MIT Kerberos KDC"
	@printf "  $(C_GREEN)%-20s$(C_RESET) %s\n" "[Step 5] security" "Configure firewall (UFW), CLI tools & MOTD"
	@printf "  $(C_GREEN)%-20s$(C_RESET) %s\n" "[Step 6] setup-tools" "Deploy/update auth-user, auth-backup & future tools"
	@echo ""
	@echo "🔧 Operations & Validation:"
	@printf "  $(C_BLUE)%-20s$(C_RESET) %s\n" "resolv" "Write persistent static /etc/resolv.conf without touching IP/hostname"
	@printf "  $(C_BLUE)%-20s$(C_RESET) %s\n" "dump" "Dump LDAP and Kerberos databases via auth-backup"
	@printf "  $(C_BLUE)%-20s$(C_RESET) %s\n" "restore" "Restore LDAP and Kerberos databases from files/data"
	@printf "  $(C_BLUE)%-20s$(C_RESET) %s\n" "status" "Show OpenLDAP and Kerberos service status"
	@printf "  $(C_PURPLE)%-20s$(C_RESET) %s\n" "test" "Run full validation test in Debian 13 Docker"
	@printf "  $(C_BLUE)%-20s$(C_RESET) %s\n" "clean" "Clean temporary files and caches"
	@echo "=============================================================================="

check-root:
	@if [ "$$(id -u)" -ne 0 ]; then \
		echo -e "$(C_RED)❌ Error: This target must be executed as root (or via sudo).$(C_RESET)"; \
		exit 1; \
	fi

configure-env:
	@echo "--- Configuring $(ENV_FILE) ---"
	@read -p "[?] Enter Node Hostname [$(DEFAULT_HOSTNAME)]: " a_host; \
	a_host=$${a_host:-$(DEFAULT_HOSTNAME)}; \
	read -p "[?] Enter Node IP Address [$(DEFAULT_IP)]: " a_ip; \
	a_ip=$${a_ip:-$(DEFAULT_IP)}; \
	read -p "[?] Enter Gateway IP [$(DEFAULT_GATEWAY)]: " a_gw; \
	a_gw=$${a_gw:-$(DEFAULT_GATEWAY)}; \
	read -p "[?] Enter Subnet Netmask [$(DEFAULT_NETMASK)]: " a_mask; \
	a_mask=$${a_mask:-$(DEFAULT_NETMASK)}; \
	read -p "[?] Enter Domain Name [$(DEFAULT_DOMAIN)]: " a_dom; \
	a_dom=$${a_dom:-$(DEFAULT_DOMAIN)}; \
	read -p "[?] Enter Kerberos Realm [$(DEFAULT_REALM)]: " k_realm; \
	k_realm=$${k_realm:-$(DEFAULT_REALM)}; \
	read -p "[?] Enter LDAP Base DN [$(DEFAULT_BASE_DN)]: " l_base; \
	l_base=$${l_base:-$(DEFAULT_BASE_DN)}; \
	{ \
		echo "# Auto-generated config.env"; \
		echo "AUTH_SERVER_IP=\"\$${AUTH_SERVER_IP:-$$a_ip}\""; \
		echo "AUTH_NETMASK=\"\$${AUTH_NETMASK:-$$a_mask}\""; \
		echo "AUTH_GATEWAY=\"\$${AUTH_GATEWAY:-$$a_gw}\""; \
		echo "AUTH_HOSTNAME=\"\$${AUTH_HOSTNAME:-$$a_host}\""; \
		echo "DOMAIN_NAME=\"\$${DOMAIN_NAME:-$$a_dom}\""; \
		echo "DNS_SERVER_IP=\"\$${DNS_SERVER_IP:-$(DEFAULT_DNS)}\""; \
		echo "LDAP_BASE_DN=\"\$${LDAP_BASE_DN:-$$l_base}\""; \
		echo "LDAP_ORGANIZATION=\"\$${LDAP_ORGANIZATION:-$$a_dom}\""; \
		echo "LDAP_ADMIN_DN=\"\$${LDAP_ADMIN_DN:-cn=admin,$$l_base}\""; \
		echo "LDAP_ADMIN_PASSWORD=\"\$${LDAP_ADMIN_PASSWORD:-$(DEFAULT_ADMIN_PW)}\""; \
		echo "KERBEROS_REALM=\"\$${KERBEROS_REALM:-$$k_realm}\""; \
		echo "KERBEROS_KDC=\"\$${KERBEROS_KDC:-$$a_host.$$a_dom}\""; \
		echo "KERBEROS_ADMIN_SERVER=\"\$${KERBEROS_ADMIN_SERVER:-$$a_host.$$a_dom}\""; \
		echo "NFS_MARKETPLACE=\"\$${NFS_MARKETPLACE:-$(DEFAULT_NFS_MP)}\""; \
		echo "BACKUP_DIR=\"\$${BACKUP_DIR:-$(DEFAULT_BACKUP)}\""; \
		echo "LOCAL_DATA_DIR=\"\$${LOCAL_DATA_DIR:-$(DEFAULT_LOCAL_DIR)}\""; \
		echo "ADMIN_USER=\"\$${ADMIN_USER:-$(DEFAULT_ADMIN)}\""; \
	} > $(ENV_FILE); \
	echo "✅ Saved configuration to $(ENV_FILE)"

install: check-root
	@echo "=============================================================================="
	@echo "🚀 Starting Full LPS Authentication Server Setup (Debian 13)"
	@echo "=============================================================================="
	@read -p "[?] Enter Node Hostname [$(DEFAULT_HOSTNAME)]: " in_host; \
	HOST_TO_USE=$${in_host:-$(DEFAULT_HOSTNAME)}; \
	read -p "[?] Enter Node IP Address [$(DEFAULT_IP)]: " in_ip; \
	IP_TO_USE=$${in_ip:-$(DEFAULT_IP)}; \
	read -p "[?] Enter Gateway IP [$(DEFAULT_GATEWAY)]: " in_gw; \
	GW_TO_USE=$${in_gw:-$(DEFAULT_GATEWAY)}; \
	read -p "[?] Enter Subnet Netmask [$(DEFAULT_NETMASK)]: " in_mask; \
	MASK_TO_USE=$${in_mask:-$(DEFAULT_NETMASK)}; \
	read -p "[?] Enter Domain Name [$(DEFAULT_DOMAIN)]: " in_dom; \
	DOM_TO_USE=$${in_dom:-$(DEFAULT_DOMAIN)}; \
	read -p "[?] Enter Kerberos Realm [$(DEFAULT_REALM)]: " in_realm; \
	REALM_TO_USE=$${in_realm:-$(DEFAULT_REALM)}; \
	echo ""; \
	echo "------------------------------------------------------------------------------"; \
	echo "📋 Configuration Summary:"; \
	echo "   Hostname       : $$HOST_TO_USE.$$DOM_TO_USE"; \
	echo "   IP / Netmask   : $$IP_TO_USE / $$MASK_TO_USE"; \
	echo "   Gateway        : $$GW_TO_USE"; \
	echo "   Kerberos Realm : $$REALM_TO_USE"; \
	echo "------------------------------------------------------------------------------"; \
	echo ""; \
	AUTH_SERVER_IP="$$IP_TO_USE" AUTH_HOSTNAME="$$HOST_TO_USE" AUTH_GATEWAY="$$GW_TO_USE" AUTH_NETMASK="$$MASK_TO_USE" \
		DOMAIN_NAME="$$DOM_TO_USE" LDAP_ORGANIZATION="$$DOM_TO_USE" \
		KERBEROS_REALM="$$REALM_TO_USE" KERBEROS_KDC="$$HOST_TO_USE.$$DOM_TO_USE" KERBEROS_ADMIN_SERVER="$$HOST_TO_USE.$$DOM_TO_USE" \
		bash $(SCRIPTS_DIR)/01_setup_network.sh "$$IP_TO_USE" "$$HOST_TO_USE" && \
	bash $(SCRIPTS_DIR)/02_install_base.sh && \
	DOMAIN_NAME="$$DOM_TO_USE" LDAP_ORGANIZATION="$$DOM_TO_USE" \
		bash $(SCRIPTS_DIR)/03_install_ldap.sh && \
	KERBEROS_REALM="$$REALM_TO_USE" KERBEROS_KDC="$$HOST_TO_USE.$$DOM_TO_USE" KERBEROS_ADMIN_SERVER="$$HOST_TO_USE.$$DOM_TO_USE" \
		bash $(SCRIPTS_DIR)/04_install_kerberos.sh && \
	bash $(SCRIPTS_DIR)/05_configure_security.sh && \
	bash $(SCRIPTS_DIR)/06_setup_tools.sh
	@echo ""
	@echo "=============================================================================="
	@echo "🎉 LPS Authentication Server installed successfully! Please reboot (sudo make reboot)."
	@echo "   Use '/usr/local/sbin/auth-user --help' to manage users."
	@echo "   Use '/usr/local/sbin/auth-backup --help' to dump/restore databases."
	@echo "=============================================================================="

network: check-root
	@read -p "[?] Enter Node Hostname [$(DEFAULT_HOSTNAME)]: " in_host; \
	HOST_TO_USE=$${in_host:-$(DEFAULT_HOSTNAME)}; \
	read -p "[?] Enter Node IP Address [$(DEFAULT_IP)]: " in_ip; \
	IP_TO_USE=$${in_ip:-$(DEFAULT_IP)}; \
	bash $(SCRIPTS_DIR)/01_setup_network.sh "$$IP_TO_USE" "$$HOST_TO_USE"

base: check-root
	@bash $(SCRIPTS_DIR)/02_install_base.sh

ldap: check-root
	@bash $(SCRIPTS_DIR)/03_install_ldap.sh

kerberos: check-root
	@bash $(SCRIPTS_DIR)/04_install_kerberos.sh

security: check-root
	@bash $(SCRIPTS_DIR)/05_configure_security.sh

setup-tools: check-root
	@bash $(SCRIPTS_DIR)/06_setup_tools.sh

resolv: check-root
	@systemctl stop systemd-resolved systemd-networkd NetworkManager dhcpcd 2>/dev/null || true
	@systemctl disable systemd-resolved systemd-networkd NetworkManager dhcpcd 2>/dev/null || true
	@if [ -f /etc/dhcpcd.conf ] && ! grep -q "^nohook resolv.conf" /etc/dhcpcd.conf; then echo "nohook resolv.conf" >> /etc/dhcpcd.conf; fi
	@chattr -i /etc/resolv.conf 2>/dev/null || true
	@[ -L /etc/resolv.conf ] && rm -f /etc/resolv.conf || true
	@printf "search lps.ufrj.br\nnameserver 146.164.147.2\nnameserver 1.1.1.1\nnameserver 8.8.8.8\n" > /etc/resolv.conf
	@chmod 0644 /etc/resolv.conf
	@chattr +i /etc/resolv.conf 2>/dev/null || true
	@echo "✅ Persistent /etc/resolv.conf configured and locked (chattr +i)."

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

reboot: check-root
	@echo "🔄 Rebooting machine..."
	@reboot

clean:
	@rm -rf /tmp/test-auth*
