#!/usr/bin/env bash
# Prepare workspace for the flaky demo and reset the flag file.
set -euo pipefail

workdir="/tmp/doer-demo-flaky"
flag_file="${workdir}/ok_to_continue"
mkdir -p "$workdir"
echo "Preparing workspace at ${workdir}"
echo "timestamp=$(date +%s)" >"${workdir}/context.txt"
rm -f "$flag_file"
