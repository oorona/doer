# Installation Guide

## Prerequisites

### Required Software

**Bash 4.0+**
```bash
bash --version
```

**OpenSSL** (for secret encryption/decryption)
```bash
openssl version
```

**Standard Linux Utilities**
- `date` - timestamp generation
- `grep` - pattern matching
- `awk` - text processing
- `find` - file discovery
- `mkdir` - directory creation
- `tee` - output duplication

All of these are typically pre-installed on standard Linux distributions (Debian, Ubuntu, RHEL, CentOS, Fedora).

### Optional Software

**ShellCheck** (for script linting)
```bash
shellcheck --version
```

## Installation

### Clone or Download

```bash
git clone <repository-url> doer
cd doer
```

Or download and extract the archive:

```bash
tar -xzf doer-v2.0.tar.gz
cd doer
```

### Set Permissions

Make the main scripts executable:

```bash
chmod +x doer.sh generate_secrets.sh
```

### Verify Installation

List available projects:

```bash
./doer.sh --list
```

Expected output:
```
[INFO] Available projects:
[INFO]   - template_project
```

## Creating Your First Project

### Copy the Template

```bash
cp -r tasks/template_project tasks/myproject
```

### Rename Configuration Files

```bash
cd tasks/myproject
mv template_project.env.example myproject.env
mv template_project.secrets.example myproject.secrets
```

### Edit Your Task Script

Modify `01_example.sh` or create new numbered scripts:

```bash
#!/usr/bin/env bash
#REQUIRES_ENV: MY_VAR
# This task does something useful
set -euo pipefail

echo "Running with MY_VAR=$MY_VAR"
```

### Configure Environment

Edit `myproject.env` with your variables:

```bash
MY_VAR=some_value
ANOTHER_VAR=another_value
```

### Encrypt Secrets (Optional)

If you have sensitive data, create a secrets file and encrypt it:

```bash
# Create secrets file
echo "API_KEY=your-secret-key" > myproject.secrets

# Encrypt it
cd ../..
./generate_secrets.sh myproject tasks/myproject/myproject.secrets

# Remove the plaintext file
rm tasks/myproject/myproject.secrets
```

### Run Your Project

```bash
./doer.sh myproject
```

Or with debug mode:

```bash
./doer.sh myproject --debug
```

## Running Demo Projects

Demo projects are located in the `demos/` directory. To run them:

```bash
# Set the tasks root to demos
export DOER_TASKS_ROOT=./demos

# List available demos
./doer.sh --list

# Run a demo (some require additional env vars)
BASE_PAYLOAD_DIR=/tmp ./doer.sh demo_transfer --debug
```

### Available Demos

| Demo | Description | Required Env |
|------|-------------|--------------|
| `demo_transfer` | File create/transfer/delete workflow | `BASE_PAYLOAD_DIR` |
| `demo_flaky` | Resume and failure handling | None |
| `demo_env` | Environment variable requirements | `BASE_PATH` |
| `demo_env_multi` | Multiple env vars from file | None (uses .env file) |
| `demo_db` | Secrets requirements | `DB_PASS` or encrypted |
| `demo_reqs` | Binary and file requirements | None (needs `/tmp/required_file_demo`) |
| `demo_secrets_multi` | Multiple secrets decryption | Encrypted file required |

## Uninstallation

To remove Doer:

```bash
# Remove state and logs
rm -rf .state/ logs/

# Remove the installation directory
cd ..
rm -rf doer/
```

## Troubleshooting

### "openssl: command not found"

Install OpenSSL:

```bash
# Debian/Ubuntu
sudo apt-get install openssl

# RHEL/CentOS
sudo yum install openssl
```

### "PBKDF2 not supported"

Older OpenSSL versions may not support PBKDF2. Doer will automatically fall back to legacy encryption, but you can upgrade OpenSSL:

```bash
# Check version
openssl version

# Upgrade if needed (Debian/Ubuntu)
sudo apt-get update && sudo apt-get upgrade openssl
```

### Permission Denied

Ensure scripts are executable:

```bash
chmod +x doer.sh generate_secrets.sh
chmod +x tasks/myproject/*.sh
```

### Lock File Exists

If a previous run crashed, a stale lock may remain:

```bash
# Check status
./doer.sh --status myproject

# Clean state (removes lock)
./doer.sh --clean myproject
```
