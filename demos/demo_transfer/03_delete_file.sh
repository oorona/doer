#!/usr/bin/env bash
#REQUIRES_ENV: BASE_PAYLOAD_DIR
# Remove the demo payload from /tmp and the transfer target directory.
set -euo pipefail

payload_file="${BASE_PAYLOAD_DIR:-/tmp}/doer-demo.txt"
target_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../../logs/demo_transfer/transfer_target"
target_file="${target_dir}/doer-demo.txt"

if [[ -f "$payload_file" ]]; then
  rm -f "$payload_file"
  echo "Deleted source ${payload_file}"
else
  echo "Source file already missing: ${payload_file}"
fi

if [[ -f "$target_file" ]]; then
  rm -f "$target_file"
  echo "Deleted transferred copy ${target_file}"
else
  echo "Transferred copy already missing: ${target_file}"
fi
