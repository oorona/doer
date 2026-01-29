# Configuration Reference

## Environment Variables

### Path Overrides

Doer uses sensible defaults for all paths, but you can override them via environment variables:

| Variable | Default | Description |
|----------|---------|-------------|
| `DOER_TASKS_ROOT` | `./tasks` | Root directory containing project folders |
| `DOER_STATE_ROOT` | `./.state` | Directory for state markers and locks |
| `DOER_LOGS_ROOT` | `./logs` | Directory for execution logs |
| `DOER_SECRETS_ROOT` | `./secrets` | Directory for encrypted secret files |

**Example:**

```bash
export DOER_TASKS_ROOT=/opt/workflows/tasks
export DOER_STATE_ROOT=/var/lib/doer/state
export DOER_LOGS_ROOT=/var/log/doer
./doer.sh myproject
```

### Output Control

| Variable | Values | Description |
|----------|--------|-------------|
| `NO_COLOR` | `1` | Disable colored output (useful for CI/CD pipelines) |

**Example:**

```bash
NO_COLOR=1 ./doer.sh myproject
```

## Project Configuration Files

### Environment File (`<project>.env`)

Plain text file with environment variables. Auto-sourced before task execution.

**Location:** `tasks/<project>/<project>.env`

**Format:**
```bash
# Comments are supported
VARIABLE_NAME=value
ANOTHER_VAR=another value
PATH_VAR=/some/path

# Quotes are optional but recommended for values with spaces
QUOTED_VAR="value with spaces"
```

### Encrypted Secrets (`<project>.enc`)

AES-256-CBC encrypted file containing sensitive environment variables.

**Location:** `tasks/<project>/<project>.enc` (or any `*.enc` file in project directory)

**Creating encrypted secrets:**

```bash
# Create a plaintext secrets file
cat > myproject.secrets << 'EOF'
DB_PASSWORD=supersecret
API_KEY=abc123xyz
EOF

# Encrypt it
./generate_secrets.sh myproject myproject.secrets

# Remove plaintext
rm myproject.secrets
```

**Multiple secret files:**

You can have multiple `*.enc` files per project. Each file will prompt for its password separately.

## Task Script Configuration

### Metadata Headers

Task scripts can declare dependencies using special comment headers:

```bash
#!/usr/bin/env bash
#REQUIRES_ENV: VAR1 VAR2 VAR3
#REQUIRES_SECRET: API_KEY DB_PASSWORD
#REQUIRES_BIN: curl jq docker
#REQUIRES_FILE: /etc/myapp/config.yaml /tmp/data.json
# Task description shown in debug mode and status
set -euo pipefail

# Your task code here
```

### Requirement Types

| Header | Purpose | Validation |
|--------|---------|------------|
| `#REQUIRES_ENV:` | Environment variables | Checks if variable is set and non-empty |
| `#REQUIRES_SECRET:` | Decrypted secrets | Checks if variable exists after secret decryption |
| `#REQUIRES_BIN:` | Executable binaries | Uses `command -v` to verify availability in PATH |
| `#REQUIRES_FILE:` | File paths | Checks if file exists using `-f` test |

### Task Descriptions

The first comment line after the shebang and requirement headers becomes the task description:

```bash
#!/usr/bin/env bash
#REQUIRES_ENV: BASE_PATH
# Initialize the database with seed data
set -euo pipefail
```

This description appears in:
- Debug mode prompt boxes
- Status output (`--status`)

Maximum recommended length: 70 characters (for display formatting).

## CLI Options

### Execution Flags

| Flag | Short | Description |
|------|-------|-------------|
| `--debug` | `-d` | Enable interactive step-by-step mode |
| `--on-fail stop` | | Stop execution on task failure (default) |
| `--on-fail skip` | | Continue to next task on failure (no `.done` marker) |

### Utility Commands

| Command | Description |
|---------|-------------|
| `--list` | List all available projects |
| `--status <project>` | Show project status (lock state, task completion) |
| `--clean <project>` | Remove state markers and lock file |
| `--clean --all <project>` | Remove state, archives, and logs |

## State Management

### State Directory Structure

```
.state/<project>/
    LOCK                    # PID of running instance
    01_task.sh.done         # Completion marker
    01_task.sh.failed       # Failure marker
    archive/
        20240115-093042/    # Archived state from previous run
            01_task.sh.done
            02_task.sh.done
```

### Execution Modes

| Mode | Trigger | Behavior |
|------|---------|----------|
| **Fresh** | No state markers exist | Execute all tasks from beginning |
| **Resume** | Some tasks marked done | Skip completed, execute remaining |
| **Rotate** | All tasks marked done | Archive state, start fresh |

## Logging

### Log Directory Structure

```
logs/<project>/
    20240115-093042_master.log       # Combined output for entire run
    20240115-093042_01_task.sh.log   # Individual task output
    20240115-093042_02_task.sh.log
```

### Log Tags

| Tag | Color | Meaning |
|-----|-------|---------|
| `[DOER]` | Magenta | Run metadata |
| `[INFO]` | White | Informational |
| `[DEBUG]` | Magenta | Debug prompts |
| `[RUN]` | Cyan | Task starting |
| `[OUTPUT]` | Blue | Task output |
| `[OK]` | Green | Task succeeded |
| `[DONE]` | Green | Run completed |
| `[WARN]` | Yellow | Warnings |
| `[SKIP]` | Yellow | Task skipped |
| `[FAIL]` | Red | Task failed |
| `[ERROR]` | Red | Errors |
| `[ABORT]` | Red | Run aborted |
| `[LOCK]` | Magenta | Lock status |
| `[PEND]` | Blue | Pending tasks |

## Project Naming

Valid project names:
- Alphanumeric characters (`a-z`, `A-Z`, `0-9`)
- Dots (`.`)
- Hyphens (`-`)
- Underscores (`_`)

**Examples:**
- `deploy_api`
- `backup-daily`
- `v2.migration`
- `Project_2024`

**Invalid:**
- `my project` (spaces)
- `deploy/api` (slashes)
- `backup@daily` (special characters)
