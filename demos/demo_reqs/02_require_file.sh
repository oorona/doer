#!/usr/bin/env bash
#REQUIRES_FILE: /tmp/required_file_demo
# Check a required file exists and display it.
set -euo pipefail

echo "Required file contents:"
cat /tmp/required_file_demo
