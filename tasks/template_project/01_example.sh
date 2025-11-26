#!/usr/bin/env bash
#REQUIRES_ENV: SAMPLE_VAR
#REQUIRES_SECRET: SAMPLE_SECRET
#REQUIRES_BIN: echo
#REQUIRES_FILE: /etc/hosts
# Example task template: echoes variables and copies a file.
set -euo pipefail

echo "SAMPLE_VAR=${SAMPLE_VAR:-unset}"
echo "SAMPLE_SECRET length: ${#SAMPLE_SECRET:-0}"
cp /etc/hosts "${SAMPLE_VAR}/hosts.copy"
echo "Copied /etc/hosts to ${SAMPLE_VAR}/hosts.copy"
