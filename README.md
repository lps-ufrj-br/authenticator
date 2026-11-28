# LPS Authentication Server (OpenLDAP + Kerberos KDC)

This repository provides an automated, modular, and robust installation of the core Identity and Authentication Server (`auth-server.lps.ufrj.br` at `146.164.147.3`) for the LPS / Caloba computing cluster. It manages centralized directory services via **OpenLDAP** and enterprise ticket-based authentication via **MIT Kerberos KDC**.

Target Operating System: **Debian GNU/Linux 13 (Trixie)**

---

## Architecture and Features

- **Standardized Modular Architecture**: Follows the cluster standard (`config.env`, `Makefile`, `scripts/01` to `05`).
- **Debconf Unattended Preseeding**: Clean non-interactive installation of `slapd` and `krb5-kdc`/`krb5-admin-server`.
- **Integrated MOTD Banner (`00-main-message`)**: Provides dynamic cluster authentication status, realm overview, and command summaries on SSH login.
- **Dedicated Management CLI Tools**:
  - `/usr/local/sbin/auth-user`: Built with **Python 3, Typer, and Rich**. Atomically creates, lists, deletes, and resets passwords for cluster user principals.
  - `/usr/local/sbin/auth-backup`: Performs hot backups (`slapcat` + `kdb5_util dump`) and full restores of both OpenLDAP and Kerberos KDB to/from shared storage (`/mnt/market_place/data`).
  - Full support for `-h` and `--help` flags.

---

## Directory Structure

```
authenticator/
├── config.env                       # Network IPs, LDAP Base DN, Kerberos Realm, Passwords
├── Makefile                         # Unified targets (make install, make test, make dump, etc.)
├── README.md                        # Documentation and step-by-step manual installation guide
├── scripts/                         # Modular installation sequence
│   ├── 01_setup_network.sh          # Static IP, resolvconf, and kernel panic parameters
│   ├── 02_install_base.sh           # Base system packages, debconf-utils, and Python deps
│   ├── 03_install_ldap.sh           # Unattended OpenLDAP (slapd) installation and LAM
│   ├── 04_install_kerberos.sh       # MIT Kerberos KDC, kadmind, policies, and master realm
│   └── 05_configure_security.sh     # UFW rules (LDAP/Kerberos ports), MOTD banner, CLI tools
├── files/
│   ├── 00-main-message              # MOTD login welcome banner
│   ├── kadm5.acl                    # Kerberos administrative access control list
│   ├── krb5.conf                    # MIT Kerberos client and server configuration
│   ├── data/                        # Initial / reference LDIF and Kerberos dump databases
│   └── tools/
│       ├── auth-user                # User management CLI tool
│       └── auth-backup              # Backup and restore management CLI tool
└── tests/
    └── test_in_docker.sh            # Automated verification in Debian 13 Docker
```

---

## Quick Installation

Clone this repository on the designated authentication server (`146.164.147.3`):

```bash
git clone https://github.com/lps-ufrj-br/authenticator.git
cd authenticator
```

### 1. Interactive Configuration

Review or customize environment variables:

```bash
make configure-env
```

### 2. Full Automated Installation

Run the complete setup as root or with sudo:

```bash
sudo make install
```

---

## Manual Step-by-Step Installation

If you prefer to inspect and execute each step manually:

### Step 1: Network Configuration
Configures static IP (`146.164.147.3`), hostname (`auth-server.lps.ufrj.br`), and kernel panic recovery:
```bash
sudo bash scripts/01_setup_network.sh
```

### Step 2: Base System Utilities
Installs essential system tools, debconf utilities, and Python 3 Typer:
```bash
sudo bash scripts/02_install_base.sh
```

### Step 3: Install OpenLDAP
Preseeds debconf selections and installs `slapd` without blocking interactive prompts:
```bash
sudo bash scripts/03_install_ldap.sh
```

### Step 4: Install MIT Kerberos KDC
Configures `/etc/krb5.conf`, initializes the realm `LPS.UFRJ.BR`, and defines password policies:
```bash
sudo bash scripts/04_install_kerberos.sh
```

### Step 5: Security, MOTD & CLI Tooling
Configures UFW firewall rules, installs `/etc/update-motd.d/00-main-message`, and deploys CLI tools to `/usr/local/sbin`:
```bash
sudo bash scripts/05_configure_security.sh
```

---

## Management Tools

### 1. User Management (`auth-user`)

```
Usage: auth-user [OPTIONS] COMMAND [ARGS]...

Options:
  -h, --help  Show this message and exit.

Commands:
  list            List all Kerberos principals and active cluster accounts.
  create          Create a new Kerberos principal for a user.
  delete          Delete a Kerberos principal.
  reset-password  Reset the password of an existing principal.
```

**Examples:**
```bash
# List all principals
sudo auth-user list

# Create a new user with temporary password and force change on first login
sudo auth-user create joao.silva --password changeme123

# Reset a user's password
sudo auth-user reset-password joao.silva --password tempPass456

# Delete an account
sudo auth-user delete joao.silva --force
```

### 2. Database Backup & Restore (`auth-backup`)

```
Usage: auth-backup [OPTIONS] COMMAND [ARGS]...

Options:
  -h, --help  Show this message and exit.

Commands:
  dump     Dump OpenLDAP (cn=config & dc=lps,dc=ufrj,dc=br) and Kerberos KDB databases.
  restore  Restore OpenLDAP and Kerberos databases from dump files.
```

**Examples:**
```bash
# Dump databases to local directory and sync to /mnt/market_place/data
sudo auth-backup dump

# Restore databases from backup files
sudo auth-backup restore --source-dir /mnt/market_place/data
```

---

## Testing

To run the automated test suite in a clean Debian 13 (Trixie) container:

```bash
make test
```
