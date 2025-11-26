#!/usr/bin/env bash
# Intentionally fail once until the flag file exists.
set -euo pipefail

workdir="/tmp/doer-demo-flaky"
flag_file="${workdir}/ok_to_continue"

if [[ -f "$flag_file" ]]; then
  echo "Flag found, passing after previous failure."
  exit 0
fi

echo "Intentional failure to exercise resume/rotate. Create ${flag_file} to pass next time."
exit 2
