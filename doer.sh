#!/usr/bin/env bash

set -euo pipefail
IFS=$'\n\t'

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
tasks_root="${DOER_TASKS_ROOT:-${script_dir}/tasks}"
state_root="${DOER_STATE_ROOT:-${script_dir}/.state}"
logs_root="${DOER_LOGS_ROOT:-${script_dir}/logs}"
secrets_root="${DOER_SECRETS_ROOT:-${script_dir}/secrets}"

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  CLR_RED=$'\033[31m'
  CLR_GREEN=$'\033[32m'
  CLR_YELLOW=$'\033[33m'
  CLR_BLUE=$'\033[34m'
  CLR_MAGENTA=$'\033[35m'
  CLR_CYAN=$'\033[36m'
  CLR_RESET=$'\033[0m'
else
  CLR_RED="" CLR_GREEN="" CLR_YELLOW="" CLR_BLUE="" CLR_MAGENTA="" CLR_CYAN="" CLR_RESET=""
fi

TAG_OK="${CLR_GREEN}[OK  ]${CLR_RESET}"
CLR_WHITE=$'\033[37m'

TAG_WARN="${CLR_YELLOW}[WARN]${CLR_RESET}"
TAG_ERROR="${CLR_RED}[ERROR]${CLR_RESET}"
TAG_INFO="${CLR_WHITE}[INFO ]${CLR_RESET}"
TAG_DEBUG="${CLR_MAGENTA}[DEBUG]${CLR_RESET}"
TAG_RUN="${CLR_CYAN}[RUN ]${CLR_RESET}"
TAG_OUTPUT="${CLR_BLUE}[OUTPUT]${CLR_RESET}"
TAG_SKIP="${CLR_YELLOW}[SKIP]${CLR_RESET}"
TAG_FAIL="${CLR_RED}[FAIL]${CLR_RESET}"
TAG_ABORT="${CLR_RED}[ABORT]${CLR_RESET}"
TAG_DONE="${CLR_GREEN}[DONE]${CLR_RESET}"
TAG_PEND="${CLR_BLUE}[PEND]${CLR_RESET}"
TAG_LOCK="${CLR_MAGENTA}[LOCK]${CLR_RESET}"
TAG_DOER="${CLR_MAGENTA}[DOER]${CLR_RESET}"

master_log=""

task_requires_env() {
  local file="$1"
  grep -E '^#REQUIRES_ENV:' "$file" 2>/dev/null | sed 's/^#REQUIRES_ENV:[[:space:]]*//'
}

task_requires_secret() {
  local file="$1"
  grep -E '^#REQUIRES_SECRET:' "$file" 2>/dev/null | sed 's/^#REQUIRES_SECRET:[[:space:]]*//'
}

task_requires_bin() {
  local file="$1"
  grep -E '^#REQUIRES_BIN:' "$file" 2>/dev/null | sed 's/^#REQUIRES_BIN:[[:space:]]*//'
}

task_requires_file() {
  local file="$1"
  grep -E '^#REQUIRES_FILE:' "$file" 2>/dev/null | sed 's/^#REQUIRES_FILE:[[:space:]]*//'
}

validate_requirements() {
  local file="$1"
  local name="$2"
  local fail_marker="$3"
  local debug_mode="$4"
  local on_fail_mode="$5"

  local missing_env=()
  local missing_secret=()
  local missing_bin=()
  local missing_file=()

  local envs
  envs="$(task_requires_env "$file")"
  if [[ -n "$envs" ]]; then
    local IFS=$' \t\n'
    for var in $envs; do
      if [[ -z "${!var-}" ]]; then
        missing_env+=("$var")
      fi
    done
  fi

  local secrets
  secrets="$(task_requires_secret "$file")"
  if [[ -n "$secrets" ]]; then
    local IFS=$' \t\n'
    for var in $secrets; do
      if [[ -z "${!var-}" ]]; then
        missing_secret+=("$var")
      fi
    done
  fi

  local bins
  bins="$(task_requires_bin "$file")"
  if [[ -n "$bins" ]]; then
    local IFS=$' \t\n'
    for b in $bins; do
      if ! command -v "$b" >/dev/null 2>&1; then
        missing_bin+=("$b")
      fi
    done
  fi

  local files
  files="$(task_requires_file "$file")"
  if [[ -n "$files" ]]; then
    local IFS=$' \t\n'
    for f in $files; do
      if [[ ! -e "$f" ]]; then
        missing_file+=("$f")
      fi
    done
  fi

  if (( ${#missing_env[@]} + ${#missing_secret[@]} + ${#missing_bin[@]} + ${#missing_file[@]} == 0 )); then
    return 0
  fi

  touch "$fail_marker"

  printf "%s Requirements not met for %s\n" "$TAG_ERROR" "$name"
  (( ${#missing_env[@]} )) && printf "%s Missing env: %s\n" "$TAG_ERROR" "${missing_env[*]}"
  (( ${#missing_secret[@]} )) && printf "%s Missing secrets: %s\n" "$TAG_ERROR" "${missing_secret[*]}"
  (( ${#missing_bin[@]} )) && printf "%s Missing binaries: %s\n" "$TAG_ERROR" "${missing_bin[*]}"
  (( ${#missing_file[@]} )) && printf "%s Missing files: %s\n" "$TAG_ERROR" "${missing_file[*]}"

  if [[ "$debug_mode" == "1" ]]; then
    local choice
    while :; do
      choice="$(prompt_debug "${TAG_DEBUG} Requirements missing. Choose: r=rerun check, s=skip task, q=abort run > ")"
      case "${choice:-q}" in
        r|R) return 3 ;;
        s|S) printf "%s %s (User requested skip due to missing requirements)\n" "$TAG_SKIP" "$name"; return 2 ;;
        q|Q|n|N|'') return 1 ;;
        *) printf "%s Unrecognized input '%s'. Choose r/s/q.\n" "$TAG_WARN" "$choice" ;;
      esac
    done
  else
    if [[ "$on_fail_mode" == "skip" ]]; then
      printf "%s Continuing after missing requirements (on-fail=skip)\n" "$TAG_WARN"
      return 2
    fi
    return 1
  fi
}

script_description() {
  local file="$1"
  local line
  while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    if [[ "$line" =~ ^#REQUIRES_ ]]; then
      continue
    fi
    if [[ "$line" =~ ^#! ]]; then
      continue
    fi
    if [[ "$line" =~ ^\#\ ?(.*) ]]; then
      echo "${BASH_REMATCH[1]}"
      return
    fi
  done <"$file"
  echo ""
}

format_label() {
  local name_padded="$1"
  local desc="$2"
  local max_width=70
  if [[ -z "$desc" ]]; then
    echo "$name_padded"
    return
  fi
  local prefix="${name_padded} | "
  local combined="${prefix}${desc}"
  if (( ${#combined} <= max_width )); then
    echo "$combined"
    return
  fi
  local wrapped
  wrapped="$(echo "$desc" | fold -s -w $((max_width - ${#prefix})))"
  local first=true
  while IFS= read -r line; do
    if $first; then
      echo "${prefix}${line}"
      first=false
    else
      printf "%*s%s\n" "${#prefix}" "" "$line"
    fi
  done <<<"$wrapped"
}

print_prompt_box() {
  local name_line="$1"
  local desc="$2"
  local max_width=70

  local lines=()
  lines+=("$name_line")

  if [[ -n "$desc" ]]; then
    local wrapped
    wrapped="$(echo "$desc" | fold -s -w "$max_width")"
    while IFS= read -r line; do
      lines+=("$line")
    done <<<"$wrapped"
  fi

  local max_len=0
  for line in "${lines[@]}"; do
    (( ${#line} > max_len )) && max_len=${#line}
  done

  local border="+$(printf '%*s' "$max_len" "" | tr ' ' -)+"
  printf "%s %s\n" "$TAG_DEBUG" "$border"
  for line in "${lines[@]}"; do
    printf "%s |%-*s|\n" "$TAG_DEBUG" "$max_len" "$line"
  done
  printf "%s %s\n" "$TAG_DEBUG" "$border"
}

usage() {
  cat >&2 <<'EOF'
Usage:
  ./doer.sh [flags] <project_name>
  ./doer.sh --list
  ./doer.sh --clean [--all] <project_name>  # remove state markers (and logs/archives with --all)
  ./doer.sh --status <project_name>         # show lock/state info and task completion status

Flags:
  --debug, -d   Enable interactive mode (y=run, s=skip task, q=abort run)
  --list        Show available projects under tasks/
  --clean       Delete state markers for project to force fresh run (LOCK removed)
  --status      Show completion and lock status for a project
  --on-fail     Behavior on task failure (default stop): stop|skip

Env overrides:
  DOER_TASKS_ROOT, DOER_STATE_ROOT, DOER_LOGS_ROOT, DOER_SECRETS_ROOT
EOF
  exit 1
}

require_cmd() {
  local cmd="$1"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    printf "%s Missing dependency: %s\n" "$TAG_ERROR" "$cmd" >&2
    exit 1
  fi
}

cleanup() {
  if [[ -n "${lock_file:-}" && -f "${lock_file:-}" ]]; then
    local current_pid
    current_pid="$(cat "$lock_file" 2>/dev/null || true)"
    if [[ "$current_pid" == "$$" ]]; then
      rm -f "$lock_file"
    fi
  fi
}

prompt_debug() {
  local prompt="$1"
  local line
  # Read full line, then collapse to first non-space character to avoid stray CR/LF issues.
  IFS= read -r -p "$prompt" line || true
  local response="${line:0:1}"
  response="$(printf '%s' "${response:-}" | tr -d '[:space:]')"
  echo "${response:-}"
}

load_project_env() {
  local project_dir="$1"
  local project_name="$2"
  local env_file="${project_dir}/${project_name}.env"
  if [[ -f "$env_file" ]]; then
    printf "%s Loading env file %s\n" "$TAG_INFO" "$env_file"
    # shellcheck disable=SC1090
    source "$env_file"
  fi
}

decrypt_secrets() {
  local project_dir="$1"
  local project_name="$2"
  local secret_files=()

  while IFS= read -r -d '' f; do
    secret_files+=("$f")
  done < <(find "$project_dir" -maxdepth 1 -type f -name '*.enc' -print0 | LC_COLLATE=C sort -z)

  if [[ ${#secret_files[@]} -eq 0 ]]; then
    printf "%s No secrets file found for project '%s', continuing without decryption.\n" "$TAG_WARN" "$project_name"
    return 0
  fi

  for secret_file in "${secret_files[@]}"; do
    local label
    label="$(basename "$secret_file")"
    read -r -s -p "Enter password for secrets '${project_name}:${label}': " secret_pw || true
    echo

    local secret_env
    if ! secret_env="$(openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 -in "$secret_file" -pass pass:"$secret_pw" 2>/dev/null)"; then
      if ! secret_env="$(openssl enc -d -aes-256-cbc -in "$secret_file" -pass pass:"$secret_pw" 2>/dev/null)"; then
        printf "%s Failed to decrypt secrets file '%s'. Ensure password is correct and OpenSSL supports required cipher/KDF (pbkdf2 or legacy).\n" "$TAG_ERROR" "$secret_file" >&2
        exit 1
      fi
    fi

    # shellcheck disable=SC1090
    source <(printf '%s\n' "$secret_env")
    unset secret_pw secret_env
  done
}

ensure_directories() {
  local project="$1"
  mkdir -p "${state_root}/${project}" "${logs_root}/${project}" "${state_root}/${project}/archive"
}

acquire_lock() {
  local project="$1"
  lock_file="${state_root}/${project}/LOCK"

  if [[ -f "$lock_file" ]]; then
    local existing_pid
    existing_pid="$(cat "$lock_file" 2>/dev/null || true)"
    if [[ "$existing_pid" =~ ^[0-9]+$ ]] && kill -0 "$existing_pid" >/dev/null 2>&1; then
      printf "%s Another run is active for project '%s' (PID %s).\n" "$TAG_ERROR" "$project" "$existing_pid" >&2
      exit 1
    fi
    printf "%s Stale lock found for project '%s', removing it.\n" "$TAG_WARN" "$project"
    rm -f "$lock_file"
  fi

  echo "$$" >"$lock_file"
  trap cleanup EXIT INT TERM
}

archive_state_if_needed() {
  local project="$1"
  local run_id="$2"
  local state_dir="${state_root}/${project}"
  local archive_dir="${state_dir}/archive/${run_id}"

  mkdir -p "$archive_dir"
  find "$state_dir" -maxdepth 1 -type f -name '*.done' -print0 | while IFS= read -r -d '' marker; do
    mv "$marker" "$archive_dir"/
  done
}

determine_run_mode() {
  local project="$1"
  local -n scripts_ref=$2

  local state_dir="${state_root}/${project}"
  local total_tasks=${#scripts_ref[@]}
  local done_count=0

  for script_path in "${scripts_ref[@]}"; do
    local marker="${state_dir}/$(basename "$script_path").done"
    [[ -f "$marker" ]] && ((done_count++))
  done

  if ((done_count == 0)); then
    echo "fresh"
  elif ((done_count < total_tasks)); then
    echo "resume"
  else
    echo "rotate"
  fi
}

run_tasks() {
  local project="$1"
  local debug_mode="$2"
  local on_fail_mode="$3"
  local run_id="$4"
  shift 4
  local scripts=("$@")

  local state_dir="${state_root}/${project}"
  local logs_dir="${logs_root}/${project}"

  local max_name_len=0
  for script_path in "${scripts[@]}"; do
    local base
    base="$(basename "$script_path")"
    (( ${#base} > max_name_len )) && max_name_len=${#base}
  done

  for script_path in "${scripts[@]}"; do
    local script_name
    script_name="$(basename "$script_path")"
    local marker="${state_dir}/${script_name}.done"
    local fail_marker="${state_dir}/${script_name}.failed"
    local log_file="${logs_dir}/${run_id}_${script_name}.log"
    local desc
    desc="$(script_description "$script_path")"
    local name_padded
    printf -v name_padded "%-*s" "$max_name_len" "$script_name"
    local label
    label="$(format_label "$name_padded" "$desc")"
    local prompt_label="$name_padded"

    if [[ -f "$marker" ]]; then
      printf "%s %s (Already completed)\n" "$TAG_SKIP" "$name_padded"
      continue
    fi

    if [[ "$debug_mode" == "1" ]]; then
      local choice
      if [[ -n "$desc" ]]; then
        print_prompt_box "$name_padded" "$desc"
      fi
      while :; do
        choice="$(prompt_debug "${TAG_DEBUG} Run '${prompt_label}'? (y=run, s=skip task, q=abort run) > ")"
        case "${choice:-y}" in
          y|Y|"") break ;;
          s|S)
        printf "%s %s (User requested)\n" "$TAG_SKIP" "$name_padded"
            continue 2
            ;;
          q|Q)
            printf "%s %s (User requested)\n" "$TAG_ABORT" "$name_padded"
            exit 1
            ;;
          *)
            printf "%s Unrecognized input '%s'. Choose y/s/q.\n" "$TAG_WARN" "$choice"
            ;;
        esac
      done
    fi

    local rerun="1"
    while [[ "$rerun" == "1" ]]; do
      rerun="0"
      while :; do
        if validate_requirements "$script_path" "$name_padded" "$fail_marker" "$debug_mode" "$on_fail_mode"; then
          break
        else
          local req_status=$?
          if [[ "$req_status" -eq 2 ]]; then
            break 2
          elif [[ "$req_status" -eq 3 ]]; then
            continue
          else
            exit 1
          fi
        fi
      done
      printf "%s %s ...\n" "$TAG_RUN" "$name_padded"
      local start_ts
      start_ts=$(date +%s)

      local tmp_log
      tmp_log="$(mktemp)"
      set +e
      bash "$script_path" >"$tmp_log" 2>&1
      local task_status=$?
      set -e

      while IFS= read -r line || [[ -n "$line" ]]; do
        printf "%s %s\n" "$TAG_OUTPUT" "$line"
      done <"$tmp_log"
      cp "$tmp_log" "$log_file"
      rm -f "$tmp_log"

      local end_ts
      end_ts=$(date +%s)
      local duration=$((end_ts - start_ts))

      if [[ $task_status -eq 0 ]]; then
        touch "$marker"
        rm -f "$fail_marker"
        printf "%s %s (Completed in %ss)\n" "$TAG_OK" "$name_padded" "$duration"
      else
        touch "$fail_marker"
        printf "%s %s (Exit %s)\n" "$TAG_FAIL" "$name_padded" "$task_status"
        if [[ "$debug_mode" == "1" ]]; then
          local cont_choice
          while :; do
            cont_choice="$(prompt_debug "${TAG_DEBUG} Task failed. Choose: r=rerun, c=continue next, q=abort > ")"
            case "${cont_choice:-q}" in
              r|R) rerun="1"; break ;;
              c|C) printf "%s Continuing after failure (user choice)\n" "$TAG_WARN"; break ;;
              q|Q|n|N|'') exit "$task_status" ;;
              *) printf "%s Unrecognized input '%s'. Choose r/c/q.\n" "$TAG_WARN" "$cont_choice" ;;
            esac
          done
        else
          if [[ "$on_fail_mode" == "skip" ]]; then
            printf "%s Continuing after failure (on-fail=skip)\n" "$TAG_WARN"
            break
          fi
          exit "$task_status"
        fi
      fi
    done
  done
}

main() {
  local debug_mode="0"
  local project=""
  local mode="run"
  local on_fail_mode="stop"
  local clean_all="0"

  if [[ $# -lt 1 ]]; then
    usage
  fi

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -d|--debug) debug_mode="1"; shift ;;
      --on-fail)
        shift
        on_fail_mode="${1:-}"
        shift || true
        ;;
      --list) mode="list"; shift ;;
      --clean) mode="clean"; shift ;;
      --all) clean_all="1"; shift ;;
      --status) mode="status"; shift ;;
      --help|-h) usage ;;
      -*)
        printf "%s Unknown flag: %s\n" "$TAG_ERROR" "$1" >&2
        usage
        ;;
      *)
        if [[ -z "$project" ]]; then
          project="$1"
        else
          printf "%s Unexpected extra argument '%s'\n" "$TAG_ERROR" "$1" >&2
          usage
        fi
        shift
        ;;
    esac
  done

  if [[ "$mode" == "run" && -z "$project" ]]; then
    usage
  fi

  if [[ "$on_fail_mode" != "stop" && "$on_fail_mode" != "skip" ]]; then
    printf "%s Invalid --on-fail value '%s' (use 'stop' or 'skip').\n" "$TAG_ERROR" "$on_fail_mode" >&2
    exit 1
  fi

  if [[ -n "$project" && "$project" =~ [^A-Za-z0-9._-] ]]; then
    printf "%s Project name '%s' contains invalid characters. Use letters, numbers, dot, dash, underscore.\n" "$TAG_ERROR" "$project" >&2
    exit 1
  fi

  require_cmd openssl
  require_cmd date
  require_cmd grep
  require_cmd awk

  # Guard against missing/wrongly-typed roots.
  for dir in "$tasks_root" "$state_root" "$logs_root"; do
    if [[ -e "$dir" && ! -d "$dir" ]]; then
      printf "%s Path exists but is not a directory: %s\n" "$TAG_ERROR" "$dir" >&2
      exit 1
    fi
  done

  if [[ "$mode" == "list" ]]; then
    if [[ ! -d "$tasks_root" ]]; then
      printf "%s No tasks directory found at %s\n" "$TAG_INFO" "$tasks_root" >&2
      exit 0
    fi
    find "$tasks_root" -maxdepth 1 -mindepth 1 -type d -printf "%f\n" | LC_COLLATE=C sort
    exit 0
  fi

  if [[ -z "$project" ]]; then
    printf "%s Project name is required.\n" "$TAG_ERROR" >&2
    usage
  fi

  local tasks_dir="${tasks_root}/${project}"
  local project_dir="$tasks_dir"
  local state_dir="${state_root}/${project}"

  if [[ "$mode" == "clean" ]]; then
    local state_dir="${state_root}/${project}"
    if [[ ! -d "$state_dir" ]]; then
      printf "%s No state directory to clean for project '%s'.\n" "$TAG_INFO" "$project" >&2
      exit 0
    fi
    if [[ "$clean_all" == "1" ]]; then
      rm -rf "$state_dir" "${logs_root}/${project}"
      printf "%s Cleaned state (including archives) and logs for project '%s'.\n" "$TAG_OK" "$project"
    else
      rm -f "${state_dir}"/*.done "${state_dir}"/*.failed "${state_dir}/LOCK"
      printf "%s Cleaned state markers and lock for project '%s'.\n" "$TAG_OK" "$project"
    fi
    exit 0
  fi

  if [[ "$mode" == "status" ]]; then
    local tasks_dir="${tasks_root}/${project}"
    local state_dir="${state_root}/${project}"
    if [[ ! -d "$tasks_dir" ]]; then
      printf "%s Project '%s' not found at %s\n" "$TAG_ERROR" "$project" "$tasks_dir" >&2
      exit 1
    fi
    mapfile -t scripts < <(find "$tasks_dir" -maxdepth 1 -type f -name '*.sh' -print | LC_COLLATE=C sort)
    if [[ ${#scripts[@]} -eq 0 ]]; then
      printf "%s No task scripts found in %s\n" "$TAG_INFO" "$tasks_dir" >&2
      exit 0
    fi

    local max_name_len=0
    for script_path in "${scripts[@]}"; do
      local base
      base="$(basename "$script_path")"
      (( ${#base} > max_name_len )) && max_name_len=${#base}
    done
    local lock_file="${state_dir}/LOCK"
    if [[ -f "$lock_file" ]]; then
      local pid
      pid="$(cat "$lock_file" 2>/dev/null || true)"
      if [[ "$pid" =~ ^[0-9]+$ ]] && kill -0 "$pid" >/dev/null 2>&1; then
        printf "%s Active lock held by PID %s\n" "$TAG_LOCK" "$pid"
      else
        printf "%s Stale lock present (PID %s)\n" "$TAG_LOCK" "$pid"
      fi
    else
      printf "%s None\n" "$TAG_LOCK"
    fi
    for script_path in "${scripts[@]}"; do
      local script_name
      script_name="$(basename "$script_path")"
      local marker="${state_dir}/${script_name}.done"
      local fail_marker="${state_dir}/${script_name}.failed"
      local desc
      desc="$(script_description "$script_path")"
      local name_padded
      printf -v name_padded "%-*s" "$max_name_len" "$script_name"
      local label="$name_padded"
      [[ -n "$desc" ]] && label="${name_padded} | ${desc}"
      if [[ -f "$marker" ]]; then
        printf "%s %s\n" "$TAG_DONE" "$label"
      elif [[ -f "$fail_marker" ]]; then
        printf "%s %s\n" "$TAG_FAIL" "$label"
      else
        printf "%s %s\n" "$TAG_PEND" "$label"
      fi
    done
    exit 0
  fi

  if [[ ! -d "$tasks_dir" ]]; then
    printf "%s Project '%s' not found at %s\n" "$TAG_ERROR" "$project" "$tasks_dir" >&2
    exit 1
  fi

  if [[ ! -d "$tasks_dir" ]]; then
    printf "%s Project '%s' not found at %s\n" "$TAG_ERROR" "$project" "$tasks_dir" >&2
    exit 1
  fi

  ensure_directories "$project"

  mapfile -t scripts < <(find "$tasks_dir" -maxdepth 1 -type f -name '*.sh' -print | LC_COLLATE=C sort)
  if [[ ${#scripts[@]} -eq 0 ]]; then
    printf "%s No task scripts found in %s\n" "$TAG_ERROR" "$tasks_dir" >&2
    exit 1
  fi

  acquire_lock "$project"

  local run_id
  run_id="$(date +%Y%m%d-%H%M%S)"
  master_log="${logs_root}/${project}/${run_id}_master.log"
  exec > >(tee -a "$master_log") 2>&1
  local mode
  mode="$(determine_run_mode "$project" scripts)"

  if [[ "$mode" == "rotate" ]]; then
    archive_state_if_needed "$project" "$run_id"
    printf "%s Previous run markers archived. Starting fresh.\n" "$TAG_INFO"
  elif [[ "$mode" == "resume" ]]; then
    printf "%s Resuming run for project '%s'.\n" "$TAG_INFO" "$project"
  else
    printf "%s Fresh run for project '%s'.\n" "$TAG_INFO" "$project"
  fi

  printf "%s Run ID: %s | Project: %s | Mode: %s | OnFail: %s\n" "$TAG_DOER" "$run_id" "$project" "$([[ "$debug_mode" == "1" ]] && echo "DEBUG" || echo "NORMAL")" "$on_fail_mode"
  printf "%s\n" "----------------------------------------------------------------"

  set -a
  load_project_env "$project_dir" "$project"
  decrypt_secrets "$project_dir" "$project"
  set +a
  local run_start
  run_start=$(date +%s)
  run_tasks "$project" "$debug_mode" "$on_fail_mode" "$run_id" "${scripts[@]}"
  local run_end
  run_end=$(date +%s)
  printf "%s\n" "----------------------------------------------------------------"
  printf "%s Completed run in %ss\n" "$TAG_DONE" "$((run_end - run_start))"
}

main "$@"
