#!/usr/bin/env bash
#REQUIRES_SECRET: API_TOKEN SECOND_SECRET THIRD_SECRET
# Print multiple secrets loaded from decrypted env.
set -euo pipefail

echo "API_TOKEN=${API_TOKEN}"
echo "SECOND_SECRET=${SECOND_SECRET}"
echo "THIRD_SECRET=${THIRD_SECRET}"
