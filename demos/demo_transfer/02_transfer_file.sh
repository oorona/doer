#!/usr/bin/env bash
#REQUIRES_ENV: BASE_PAYLOAD_DIR
# Copy the demo payload file into the demo_transfer target directory.
set -euo pipefail

payload_file="${BASE_PAYLOAD_DIR:-/tmp}/doer-demo.txt"
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
logs_dir="${script_dir}/../../logs/demo_transfer"
target_dir="${logs_dir}/transfer_target"

mkdir -p "$target_dir"

if [[ ! -f "$payload_file" ]]; then
  echo "Source file not found: ${payload_file}" >&2
  exit 2
fi

target_file="${target_dir}/doer-demo.txt"
cp "$payload_file" "$target_file"
echo "Transferred ${payload_file} -> ${target_file}"
