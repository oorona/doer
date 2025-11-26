#!/usr/bin/env bash
#REQUIRES_SECRET: DB_PASS
#REQUIRES_BIN: echo
# Validate DB secret availability (dummy check).
set -euo pipefail

if [[ -z "${DB_PASS:-}" ]]; then
  echo "DB_PASS not set"
  exit 1
fi

echo "DB_PASS is set (length ${#DB_PASS})"
