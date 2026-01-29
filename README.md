# Doer - Bash Orchestrator v2.0

A production-grade, pure Bash workflow orchestration framework implementing stateful sequential task execution with enterprise-level features including cryptographic secret management, distributed locking, and comprehensive observability.

## Technology Highlights

### Shell Scripting Engineering

Doer demonstrates advanced Bash programming techniques and software engineering principles applied to shell scripting:

- **Pure Bash Implementation** - Zero external runtime dependencies (no Python, Node.js, Ruby, or databases). Runs on any standard Linux environment with only POSIX-compliant utilities.
- **Modular Architecture** - Clean separation of concerns with dedicated functions for state management, secret handling, logging, and task execution.
- **Signal Handling & Process Management** - Robust trap handlers for EXIT, INT, and TERM signals ensuring clean resource cleanup and lock release under all termination scenarios.
- **Process Substitution for Security** - Secrets are decrypted and sourced directly into memory using `source <(...)` patterns, never touching disk in plaintext form.

### Cryptographic Security

Implements secure secret management using industry-standard cryptographic primitives:

- **AES-256-CBC Encryption** - Military-grade symmetric encryption for sensitive configuration data.
- **PBKDF2 Key Derivation** - Password-based key derivation with 100,000 iterations for resistance against brute-force attacks.
- **Automatic Algorithm Detection** - Runtime detection of OpenSSL capabilities with graceful fallback to legacy salt-based derivation for compatibility.
- **In-Memory Secret Handling** - Decrypted secrets exist only in process memory, never written to temporary files or disk storage.

### State Machine Implementation

Sophisticated state management implementing a finite state machine for workflow execution:

- **Persistent State Tracking** - File-based state markers (`.done`, `.failed`) provide durable execution state across process restarts.
- **Three Execution Modes** - Automatic detection and handling of Fresh, Resume, and Rotate modes based on current state analysis.
- **State Archival** - Historical state preservation with timestamped archives for audit trails and debugging.
- **Idempotent Operations** - Safe re-execution with automatic skipping of completed tasks.

### Distributed Systems Patterns

Implements patterns commonly found in distributed systems for reliable execution:

- **PID-Based Locking** - Concurrency control using process ID files with stale lock detection via `kill -0` process probing.
- **Atomic State Transitions** - State markers created atomically to prevent race conditions in state management.
- **Graceful Degradation** - Configurable failure handling with stop or skip behaviors for fault tolerance.

### Observability & Logging

Comprehensive logging infrastructure for operational visibility:

- **Structured Logging** - Tagged log output with semantic prefixes (`[RUN]`, `[OK]`, `[FAIL]`, `[SKIP]`, etc.) for easy parsing and filtering.
- **Dual-Output Architecture** - Simultaneous console display and file logging using `tee`-based stream duplication.
- **Per-Task Isolation** - Individual log files per task execution plus consolidated master logs per run.
- **TTY-Aware Formatting** - Automatic color output detection with `NO_COLOR` environment variable support for CI/CD pipelines.

### Declarative Task Configuration

Tasks support declarative metadata headers for dependency specification:

- **Environment Requirements** - `#REQUIRES_ENV: VAR1 VAR2` for runtime environment validation.
- **Secret Dependencies** - `#REQUIRES_SECRET: SECRET1 SECRET2` for encrypted credential requirements.
- **Binary Dependencies** - `#REQUIRES_BIN: tool1 tool2` for executable availability checking via `command -v`.
- **File Dependencies** - `#REQUIRES_FILE: /path/to/file` for filesystem prerequisite validation.

### Interactive Debugging

Full-featured interactive debug mode for development and troubleshooting:

- **Step-Through Execution** - Per-task prompts with run/skip/abort options.
- **Requirement Re-checking** - On-demand revalidation of task prerequisites.
- **Failure Recovery** - Interactive rerun, continue, or abort choices on task failure.
- **Visual Task Display** - Bordered boxes showing task names and descriptions.

## Use Cases

- **CI/CD Pipeline Orchestration** - Sequential deployment steps with state persistence
- **Infrastructure Automation** - Server provisioning and configuration management
- **Backup Workflows** - Multi-stage backup processes with failure handling
- **Data Processing Pipelines** - Sequential data transformation workflows
- **Scheduled Task Execution** - Cron-triggered workflows with resume capability

## Documentation

- [Installation Guide](docs/installation.md) - Prerequisites and setup instructions
- [Configuration Reference](docs/configuration.md) - Environment variables and settings
- [Architecture Overview](docs/architecture.md) - Technical design and implementation details

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
