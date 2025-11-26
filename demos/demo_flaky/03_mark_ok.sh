#!/usr/bin/env bash
# Write the flag file so the failure step passes on the next run.
set -euo pipefail

workdir="/tmp/doer-demo-flaky"
flag_file="${workdir}/ok_to_continue"

echo "Marking flag so next run passes failure step."
echo "ok" >"$flag_file"
