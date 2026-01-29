#!/usr/bin/env bash

set -euo pipefail
IFS=$'\n\t'

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
tasks_root="${DOER_TASKS_ROOT:-${script_dir}/tasks}"

usage() {
  echo "Usage: $0 <project_name> [env_file]" >&2
  echo "Encrypts env_file (default: tasks/<project>/<project>.env) into tasks/<project>/<project>.enc (or DOER_TASKS_ROOT)" >&2
  exit 1
}

require_cmd() {
  local cmd="$1"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "[ERROR] Missing dependency: ${cmd}" >&2
    exit 1
  fi
}

openssl_supports_pbkdf2() {
  openssl enc -aes-256-cbc -pbkdf2 -iter 1 -k test -P >/dev/null 2>&1
}

main() {
  require_cmd openssl

  if [[ $# -lt 1 || $# -gt 2 ]]; then
    usage
  fi

  local project="$1"
  local env_file="${2:-${tasks_root}/${project}/${project}.env}"

  if [[ ! -f "$env_file" ]]; then
    echo "[ERROR] Env file not found: ${env_file}" >&2
    exit 1
  fi

  local project_dir="${tasks_root}/${project}"
  if [[ ! -d "$project_dir" ]]; then
    echo "[ERROR] Project directory not found: ${project_dir}" >&2
    exit 1
  fi

  local output_file="${project_dir}/${project}.enc"

  read -r -s -p "Enter encryption password: " pass1 || true
  echo
  read -r -s -p "Confirm password: " pass2 || true
  echo

  if [[ "$pass1" != "$pass2" ]]; then
    echo "[ERROR] Passwords do not match." >&2
    exit 1
  fi

  local openssl_args
  if openssl_supports_pbkdf2; then
    openssl_args=(-aes-256-cbc -pbkdf2 -iter 100000 -salt -in "$env_file" -out "$output_file" -pass pass:"$pass1")
  else
    echo "[WARN] OpenSSL missing -pbkdf2/-iter support; using legacy key derivation." >&2
    openssl_args=(-aes-256-cbc -salt -in "$env_file" -out "$output_file" -pass pass:"$pass1")
  fi

  if openssl enc "${openssl_args[@]}"; then
    echo "[OK] Encrypted secrets written to ${output_file}"
  else
    echo "[ERROR] Encryption failed." >&2
    exit 1
  fi

  unset pass1 pass2
}

main "$@"
