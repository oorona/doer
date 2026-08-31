# Architecture Overview

This document describes the technical architecture and implementation details of Doer.

## System Components

```
+------------------+     +------------------+     +------------------+
|                  |     |                  |     |                  |
|    doer.sh       |---->|  State Manager   |---->|  .state/<proj>/  |
|  (Orchestrator)  |     |                  |     |  LOCK, *.done    |
|                  |     +------------------+     +------------------+
|                  |
|                  |     +------------------+     +------------------+
|                  |---->| Secret Manager   |---->| tasks/<proj>/    |
|                  |     | (In-Memory)      |     | *.enc            |
|                  |     +------------------+     +------------------+
|                  |
|                  |     +------------------+     +------------------+
|                  |---->|  Task Executor   |---->| tasks/<proj>/    |
|                  |     |                  |     | *.sh             |
|                  |     +------------------+     +------------------+
|                  |
|                  |     +------------------+     +------------------+
|                  |---->|  Logger          |---->| logs/<proj>/     |
+------------------+     | (Tee-based)      |     | *.log            |
                         +------------------+     +------------------+

+------------------+
| generate_secrets |---->  Encryption Utility (standalone)
+------------------+
```

## Core Modules

### 1. CLI Parser

**Location:** `doer.sh` lines 1-150

Handles command-line argument parsing with support for:
- Flag-first syntax (`--debug`, `--on-fail`)
- Utility commands (`--list`, `--status`, `--clean`)
- Project name validation (alphanumeric + `.`, `-`, `_`)

**Key Functions:**
- Argument iteration with shift-based parsing
- Project existence validation
- Dependency checking (`openssl`, `date`, etc.)

### 2. Concurrency Controller

**Location:** `doer.sh` `acquire_lock()` function

Implements PID-based distributed locking:

```
acquire_lock():
    if LOCK file exists:
        read PID from file
        if process PID is running (kill -0):
            abort with error
        else:
            log warning about stale lock
            delete LOCK file
    write current PID to LOCK file
    register trap for cleanup on EXIT/INT/TERM
```

**Stale Lock Detection:**
Uses `kill -0 $pid` to probe if the process exists without sending a signal.

### 3. State Manager

**Location:** `doer.sh` state-related functions

Implements a finite state machine with three modes:

```
                    +--------+
                    | START  |
                    +--------+
                        |
            +-----------+-----------+
            |           |           |
            v           v           v
       +--------+  +--------+  +--------+
       | FRESH  |  | RESUME |  | ROTATE |
       +--------+  +--------+  +--------+
            |           |           |
            +-----------+-----------+
                        |
                        v
                   +--------+
                   |  RUN   |
                   +--------+
```

**Mode Detection Logic:**
```
if no .done markers exist:
    mode = FRESH
elif all tasks have .done markers:
    archive existing markers
    mode = ROTATE (fresh after archive)
else:
    mode = RESUME
```

**State Markers:**
- `<script>.done` - Task completed successfully
- `<script>.failed` - Task failed (removed on success)
- `LOCK` - Contains PID of running process

### 4. Secret Manager

**Location:** `doer.sh` `decrypt_secrets()` function

Implements secure in-memory secret handling:

```
decrypt_secrets():
    for each *.enc file in project directory:
        prompt for password (hidden input)
        attempt PBKDF2 decryption:
            openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000
        if failed:
            attempt legacy decryption:
                openssl enc -d -aes-256-cbc
        source decrypted output via process substitution:
            source <(printf '%s\n' "$decrypted_content")
```

**Security Model:**
- Passwords read with `-s` flag (no echo)
- Decrypted content never written to disk
- Process substitution creates anonymous pipe
- Content exists only in process memory

### 5. Requirement Validator

**Location:** `doer.sh` `validate_requirements()` function

Extracts and validates task metadata:

```
validate_requirements(script):
    # Extract metadata
    env_vars = grep '#REQUIRES_ENV:' script | parse
    secrets = grep '#REQUIRES_SECRET:' script | parse
    binaries = grep '#REQUIRES_BIN:' script | parse
    files = grep '#REQUIRES_FILE:' script | parse

    # Validate each type
    for var in env_vars:
        if [ -z "${!var}" ]: fail

    for secret in secrets:
        if [ -z "${!secret}" ]: fail

    for bin in binaries:
        if ! command -v bin: fail

    for file in files:
        if [ ! -f file ]: fail
```

### 6. Task Executor

**Location:** `doer.sh` `run_tasks()` function

Main execution loop:

```
run_tasks():
    for script in sorted(tasks/<project>/*.sh):
        if .done marker exists:
            log SKIP
            continue

        if debug mode:
            show_prompt_box(script)
            choice = prompt_user()
            if choice == skip: continue
            if choice == abort: exit

        if not validate_requirements(script):
            handle_requirement_failure()
            continue or exit based on settings

        log RUN
        execute script with output capture

        if exit_code == 0:
            create .done marker
            remove .failed marker if exists
            log OK
        else:
            create .failed marker
            if debug mode:
                choice = prompt_user(rerun/continue/abort)
            else:
                handle based on --on-fail setting
```

### 7. Logger

**Location:** `doer.sh` logging functions

Implements dual-output logging architecture:

```
# Initialize at run start
exec > >(tee -a "$master_log") 2>&1

# Tagged output functions
log_info()  { echo "[INFO] $*"; }
log_debug() { echo "[DEBUG] $*"; }
log_run()   { echo "[RUN ] $*"; }
log_ok()    { echo "[OK  ] $*"; }
log_fail()  { echo "[FAIL] $*"; }
# ... etc
```

**Color Implementation:**
```
if [ -t 1 ] && [ -z "$NO_COLOR" ]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    # ... etc
else
    RED=''
    GREEN=''
    # ... etc
fi
```

## File System Layout

```
doer/
    doer.sh                 # Main orchestrator (713 lines)
    generate_secrets.sh     # Encryption utility (78 lines)

    tasks/                  # Project definitions
        <project>/
            01_task.sh      # Numbered task scripts
            02_task.sh
            <project>.env   # Plain environment vars
            <project>.enc   # Encrypted secrets

    .state/                 # Runtime state (auto-created)
        <project>/
            LOCK            # PID lock file
            *.done          # Completion markers
            *.failed        # Failure markers
            archive/        # Historical state
                <run_id>/

    logs/                   # Execution logs (auto-created)
        <project>/
            <run_id>_master.log
            <run_id>_<script>.log

    specs/                  # Specifications
        specs.txt

    docs/                   # Documentation
        installation.md
        configuration.md
        architecture.md
```

## Data Flow

### Normal Execution Flow

```
1. Parse CLI arguments
2. Validate project exists
3. Check/acquire lock
4. Load project .env file (if exists)
5. Decrypt secrets (if *.enc exists)
6. Determine run mode (fresh/resume/rotate)
7. For each task script:
   a. Check if already done
   b. Validate requirements
   c. Execute script
   d. Capture output to logs
   e. Update state markers
8. Release lock
9. Log completion
```

### Debug Mode Flow

```
1-6. Same as normal execution
7. For each task script:
   a. Check if already done
   b. Display prompt box with task info
   c. Wait for user input (y/s/q)
   d. If run:
      - Validate requirements
      - If failed: prompt (r/s/q)
      - Execute script
      - If failed: prompt (r/c/q)
      - Update state
   e. If skip: continue to next
   f. If quit: cleanup and exit
8-9. Same as normal execution
```

## Encryption Details

### Encryption Process (generate_secrets.sh)

```
1. Check OpenSSL PBKDF2 support
2. Prompt for password (twice, verify match)
3. If PBKDF2 supported:
   openssl enc -aes-256-cbc -pbkdf2 -iter 100000 -salt \
       -in plaintext.env -out project.enc
4. Else (legacy):
   openssl enc -aes-256-cbc -salt \
       -in plaintext.env -out project.enc
```

### Decryption Process (doer.sh)

```
1. Prompt for password
2. Attempt PBKDF2 decryption:
   decrypted=$(openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 \
       -in project.enc -pass pass:$password)
3. If failed, attempt legacy:
   decrypted=$(openssl enc -d -aes-256-cbc \
       -in project.enc -pass pass:$password)
4. Source into environment:
   source <(printf '%s\n' "$decrypted")
```

## Signal Handling

Traps are registered for clean shutdown:

```bash
trap cleanup EXIT INT TERM

cleanup() {
    if [ -f "$LOCK_FILE" ]; then
        rm -f "$LOCK_FILE"
    fi
}
```

This ensures the lock file is removed even if:
- Script exits normally
- User presses Ctrl+C (SIGINT)
- Process is terminated (SIGTERM)

## Performance Considerations

- **Minimal Dependencies:** No startup overhead from interpreters
- **File-Based State:** Fast filesystem operations vs. database queries
- **Stream Processing:** Logs written incrementally, not buffered
- **Sequential Execution:** Intentionally simple, no parallel task complexity

## Extensibility Points

### Adding New Requirement Types

1. Add extraction function in `doer.sh`:
   ```bash
   task_requires_newtype() {
       grep -h '^#REQUIRES_NEWTYPE:' "$1" | sed 's/#REQUIRES_NEWTYPE://' | tr ' ' '\n'
   }
   ```

2. Add validation in `validate_requirements()`:
   ```bash
   for item in $(task_requires_newtype "$script"); do
       # validation logic
   done
   ```

### Custom Log Handlers

The tee-based logging can be extended by modifying the `exec` redirect:

```bash
exec > >(tee -a "$master_log" | custom_handler) 2>&1
```

### Alternative State Backends

Replace file operations with external storage:
- Redis for distributed state
- SQLite for queryable state
- S3 for cloud state persistence
