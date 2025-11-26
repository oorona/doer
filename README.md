# Doer (Bash Orchestrator) v2.0

Pure Bash sequential task runner with state, locks, secrets, logging, and interactive debug mode.

## Usage
- Run: `./doer.sh <project_name> [--debug|-d]`
- Failure handling: `--on-fail stop|skip` (default stop; skip continues on non-debug failure without marking done)
- List projects: `./doer.sh --list`
- Show status: `./doer.sh --status <project_name>`
- Clean state: `./doer.sh --clean <project_name>`
- Clean all: `./doer.sh --clean --all <project_name>` (state markers, archives, and logs)
- Projects live under `tasks/<project_name>/` with numbered `*.sh` scripts.
- Logs: `logs/<project>/RUNID_<script>.log`
- Master log per run: `logs/<project>/<run_id>_master.log` (contains console output, prompts, script output)
- Project env file (optional): `env/<project>.env` auto-sourced before secrets/tasks.
- State: `.state/<project>/` markers and `LOCK`.
- Debug: prompts per task: `y` run, `s` skip (no marker), `q` abort (removes lock).
- Task metadata (per script, optional):
  - `#REQUIRES_ENV: VAR1 VAR2`
  - `#REQUIRES_SECRET: SECRET1 SECRET2`
  - `#REQUIRES_BIN: tool1 tool2`
  - `#REQUIRES_FILE: /path/to/file1 /path/to/file2`
  - First non-require comment is used as the description shown in debug/status.
- Template project: `tasks/template_project/` contains `01_example.sh`, `template_project.env.example`, and `template_project.secrets.example` as a starting point (copy/rename for new projects).
- Per-project files live alongside tasks (e.g., under `tasks/<project>` or `DOER_TASKS_ROOT/<project>`):
  - `<project>.env` (plain env vars, auto-sourced)
  - `<project>.enc` (encrypted secrets for that project; supports multiple `*.enc`)
  - `template_project.env.example`, `template_project.secrets.example` as references

## Secrets
- Encrypt an env file: `./generate_secrets.sh <project> path/to/.env`
- Decryption happens in-memory via `openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000`.

## Demo Projects
- Location: set `DOER_TASKS_ROOT=./demos` to run sample projects.
- `demo_transfer`: create file -> copy to target -> delete both (happy path).
- `demo_flaky`: prep -> intentional failure -> finish. Use this to test resume/rotate and debug continue-after-fail.
- `demo_env`: requires env vars (e.g., BASE_PATH) and files.
- `demo_env_multi`: loads multiple env vars from a project env file and prints them.
- `demo_db`: requires secrets (e.g., DB_PASS).
- `demo_secrets_multi`: loads multiple secrets from a single encrypted file and prints them.
- `demo_reqs`: demonstrates `REQUIRES_BIN` and `REQUIRES_FILE`.

## Debug Prompt Keys
- `y` = run the task now
- `s` = skip this task (no `.done` marker created)
- `q` = abort the run immediately (lock removed)

## Notes
- Project names must be alphanumeric plus `.`, `-`, or `_`.
- If secrets decryption fails, ensure password is correct and `openssl` supports `-pbkdf2 -iter 100000`.
- Demo scripts use `/tmp/*` for scratch space.
- Console output uses colors when attached to a TTY; set `NO_COLOR=1` to disable.

## Manual Tests
1) Fresh run: `./doer.sh demo_transfer`
2) Debug prompts: `./doer.sh demo_transfer --debug`
3) Resume after failure: `./doer.sh demo_flaky --debug`, choose `n` on failure, rerun to see resume.
4) Rotation: complete all tasks then rerun to see archive of `.done` markers.

## Lint
- If available: `shellcheck doer.sh generate_secrets.sh tasks/demo_transfer/*.sh tasks/demo_flaky/*.sh`
