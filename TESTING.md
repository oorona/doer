# Testing Plan

Step-by-step checks to verify Doer behavior, debug prompts, state handling, and helpers.

1) List projects  
   - Run: `DOER_TASKS_ROOT=./demos ./doer.sh --list`  
   - Expect: `demo_transfer`, `demo_flaky`, `demo_env`, `demo_db`, `demo_reqs`.

2) Missing project guard  
   - Run: `./doer.sh missing_project`  
   - Expect: error about missing project path.

3) Debug run (demo_transfer)  
- Run: `DOER_TASKS_ROOT=./demos BASE_PAYLOAD_DIR=/tmp ./doer.sh --debug demo_transfer`  
- Press `y` for prompts. Expect tasks run and `[DONE]` with duration.

4) Status after run  
- Run: `DOER_TASKS_ROOT=./demos ./doer.sh --status demo_transfer`  
- Expect: `[LOCK] None` and all tasks `[DONE]`.

5) Clean state  
- Run: `DOER_TASKS_ROOT=./demos ./doer.sh --clean demo_transfer`  
- Then: `DOER_TASKS_ROOT=./demos ./doer.sh --status demo_transfer` shows `[PEND]` for all tasks.
- Full clean (state + logs/archives): `DOER_TASKS_ROOT=./demos ./doer.sh --clean --all demo_transfer`

6) Resume logic + debug failure handling (demo_flaky)  
- Run: `DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_flaky`  
- Let task 2 fail; choose `q`/Enter at the failure prompt to abort. Exit non-zero.  
- Status: `DOER_TASKS_ROOT=./demos ./doer.sh --status demo_flaky` shows task 1 `[DONE]`, task 2 `[FAIL]` (failed marker present).

7) Debug rerun/continue on failure  
- Rerun: `DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_flaky`  
- When task 2 fails, choose `r` to rerun; if it fails again, choose `c` to continue to task 3.  
- Expect: warning about continuing after failure, task 3 runs, run completes.

8) Successful rerun after flag  
- Rerun: `DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_flaky` and press `y` for prompts.  
- Expect: task 2 passes (flag present), task 3 may skip if already done, run completes.

9) Rotate mode  
- Run: `DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_flaky` again.  
- Expect: archive message, fresh run from task 1.

10) Non-debug skip-on-fail (optional)  
- Run: `DOER_TASKS_ROOT=./demos ./doer.sh --on-fail skip demo_transfer` (without `BASE_PAYLOAD_DIR`)  
- Expect: requirement failure messages, tasks continue without marking done.

11) Env/secret requirement validation  
- Env demo: `DOER_TASKS_ROOT=./demos BASE_PATH=/tmp ./doer.sh --debug demo_env` — with BASE_PATH set, tasks pass.  
- Secret demo: run `DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_db` without `DB_PASS` to see requirement prompt; set it (`DOER_TASKS_ROOT=./demos DB_PASS=pass ./doer.sh --debug demo_db`) to pass.

12) Bin/file requirements demo  
- Run: `DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_reqs`  
- Task 1 should pass (requires `echo`); task 2 fails until `/tmp/required_file_demo` exists.  
- Create file: `echo sample > /tmp/required_file_demo`, rerun to pass task 2.

13) Multi-env file demo  
- Run: `DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_env_multi`  
- Expect: env file `demo_env_multi.env` is auto-sourced and printed values for SERVICE_URL/API_HOST/API_PORT/EXTRA_FLAG/FEATURE_NAME.

14) Secrets decrypt happy path (optional)  
- Create a temp env with a secret: `echo "DB_PASS=secret123" > /tmp/demo_db.env`  
- Encrypt it into the demo project: `DOER_TASKS_ROOT=./demos ./generate_secrets.sh demo_db /tmp/demo_db.env`  
- Run: `DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_db` (enter the password you set).  
- Expect: decrypt succeeds, tasks see `DB_PASS`, value check passes (03_assert_secret_value.sh requires `secret123`).  
- Cleanup: remove the temp file and, if you don't want to keep the encrypted secret, `rm -f /tmp/demo_db.env demos/demo_db/demo_db.enc`.

15) Multi-secret decrypt demo (optional)  
- Create a temp env with multiple secrets:  
  `cat <<'EOF' > /tmp/demo_secrets_multi.env`  
  `API_TOKEN=token123`  
  `SECOND_SECRET=second456`  
  `THIRD_SECRET=third789`  
  `EOF`  
- Encrypt it: `DOER_TASKS_ROOT=./demos ./generate_secrets.sh demo_secrets_multi /tmp/demo_secrets_multi.env`  
- Run: `DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_secrets_multi` (enter the password you set).  
- Expect: decrypt succeeds and the script prints all three secrets.  
- Cleanup: `rm -f /tmp/demo_secrets_multi.env demos/demo_secrets_multi/demo_secrets_multi.enc`.

16) Secrets failure messaging (optional)  
- Create dummy secrets alongside the demo project: `echo dummy > demos/demo_transfer/demo_transfer.enc`  
- Run: `DOER_TASKS_ROOT=./demos ./doer.sh demo_transfer`  
- Expect: decrypt error with PBKDF2/iter hint; no lock left (`--status` shows `[LOCK] None`).  
- Remove the dummy secret so later runs succeed: `rm -f demos/demo_transfer/demo_transfer.enc`

17) Env override sanity (optional)  
- Run: `DOER_TASKS_ROOT=./demos DOER_STATE_ROOT=/tmp/doer-state DOER_LOGS_ROOT=/tmp/doer-logs ./doer.sh demo_transfer`  
- Expect: state/logs under the overridden paths.

18) Shellcheck (optional, if installed)  
- Run: `shellcheck doer.sh generate_secrets.sh tasks/template_project/*.sh demos/*/*.sh`

## Quick Command Sequence
```
DOER_TASKS_ROOT=./demos ./doer.sh --list
./doer.sh missing_project || true
DOER_TASKS_ROOT=./demos BASE_PAYLOAD_DIR=/tmp ./doer.sh --debug demo_transfer
DOER_TASKS_ROOT=./demos ./doer.sh --status demo_transfer
DOER_TASKS_ROOT=./demos ./doer.sh --clean demo_transfer
DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_flaky            # fail task 2, abort at prompt
DOER_TASKS_ROOT=./demos ./doer.sh --status demo_flaky
DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_flaky            # rerun, choose r then c on failure
DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_flaky            # rerun, should pass task 2 now
DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_flaky            # rotate: fresh run
DOER_TASKS_ROOT=./demos ./doer.sh --on-fail skip demo_transfer  # non-debug skip mode; leave env unset to see requirement handling
DOER_TASKS_ROOT=./demos ./doer.sh --clean --all demo_transfer
DOER_TASKS_ROOT=./demos BASE_PATH=/tmp ./doer.sh --debug demo_env
DOER_TASKS_ROOT=./demos ./doer.sh --status demo_env
DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_db || true       # run without DB_PASS to see requirement prompt
DOER_TASKS_ROOT=./demos DB_PASS=pass ./doer.sh --debug demo_db
DOER_TASKS_ROOT=./demos ./doer.sh --status demo_db
DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_reqs             # file requirement fails until you create /tmp/required_file_demo
echo sample > /tmp/required_file_demo
DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_reqs             # rerun to pass both tasks
DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_env_multi        # multi-env file; prints all vars from env file
echo "DB_PASS=secret123" > /tmp/demo_db.env
DOER_TASKS_ROOT=./demos ./generate_secrets.sh demo_db /tmp/demo_db.env  # enter password twice
DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_db               # enter same password; decrypt + run
rm -f /tmp/demo_db.env demos/demo_db/demo_db.enc
cat <<'EOF' > /tmp/demo_secrets_multi.env
API_TOKEN=token123
SECOND_SECRET=second456
THIRD_SECRET=third789
EOF
DOER_TASKS_ROOT=./demos ./generate_secrets.sh demo_secrets_multi /tmp/demo_secrets_multi.env
DOER_TASKS_ROOT=./demos ./doer.sh --debug demo_secrets_multi    # enter same password; decrypt + run
rm -f /tmp/demo_secrets_multi.env demos/demo_secrets_multi/demo_secrets_multi.enc
echo dummy > demos/demo_transfer/demo_transfer.enc              # optional: force decrypt failure path
DOER_TASKS_ROOT=./demos ./doer.sh demo_transfer || true         # expect PBKDF2/iter hint; no lock afterward
DOER_TASKS_ROOT=./demos ./doer.sh --status demo_transfer
rm -f demos/demo_transfer/demo_transfer.enc
DOER_TASKS_ROOT=./demos DOER_STATE_ROOT=/tmp/doer-state DOER_LOGS_ROOT=/tmp/doer-logs ./doer.sh demo_transfer  # env override
DOER_TASKS_ROOT=./demos ./doer.sh --clean --all demo_flaky
DOER_TASKS_ROOT=./demos ./doer.sh --clean --all demo_env
DOER_TASKS_ROOT=./demos ./doer.sh --clean --all demo_db
DOER_TASKS_ROOT=./demos ./doer.sh --clean --all demo_reqs
```
