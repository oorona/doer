#!/usr/bin/env bash
#REQUIRES_SECRET: DB_PASS
# Assert decrypted DB_PASS matches the expected test value.
set -euo pipefail

expected="secret123"

if [[ "${DB_PASS:-}" != "$expected" ]]; then
  echo "DB_PASS value mismatch (got: '${DB_PASS:-<unset>}' expected: '${expected}')"
  exit 1
fi

echo "DB_PASS matches expected test value."
