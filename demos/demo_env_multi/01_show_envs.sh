#!/usr/bin/env bash
#REQUIRES_ENV: SERVICE_URL API_HOST API_PORT EXTRA_FLAG FEATURE_NAME
# Print multiple env vars loaded from the project env file.
set -euo pipefail

echo "SERVICE_URL=${SERVICE_URL}"
echo "API_HOST=${API_HOST}"
echo "API_PORT=${API_PORT}"
echo "EXTRA_FLAG=${EXTRA_FLAG}"
echo "FEATURE_NAME=${FEATURE_NAME}"
