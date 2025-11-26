#!/usr/bin/env bash
#REQUIRES_SECRET: DB_PASS
#REQUIRES_BIN: echo
# Simulate DB connection using a secret.
set -euo pipefail

echo "Connecting with secret of length ${#DB_PASS}"
echo "select 1 from dual;"  # placeholder
