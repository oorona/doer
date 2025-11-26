#!/usr/bin/env bash
#REQUIRES_ENV: BASE_PATH
#REQUIRES_FILE: /etc/hosts
# Use BASE_PATH for a dummy copy operation.
set -euo pipefail

src_file="/etc/hosts"
dest="${BASE_PATH}/hosts.copy"
cp "$src_file" "$dest"
echo "Copied ${src_file} to ${dest}"
