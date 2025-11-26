#!/usr/bin/env bash
#REQUIRES_ENV: BASE_PAYLOAD_DIR
# Create a demo payload file in /tmp with timestamped content.
set -euo pipefail

payload_dir="${BASE_PAYLOAD_DIR:-/tmp}"
payload_file="${payload_dir}/doer-demo.txt"

echo "demo payload generated at $(date)" >"$payload_file"
echo "Created ${payload_file}"
if command -v stat >/dev/null 2>&1; then
  echo "Size: $(stat -c%s "$payload_file") bytes"
fi
