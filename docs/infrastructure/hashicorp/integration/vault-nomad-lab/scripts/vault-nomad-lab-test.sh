#!/usr/bin/env bash
# Positive / negative / leak checks. Never prints secret values.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_env; guard_vault_is_lab; guard_nomad_is_lab

PASS=0; FAIL=0
ok()   { echo "PASS: $*"; PASS=$((PASS+1)); }
bad()  { echo "FAIL: $*"; FAIL=$((FAIL+1)); }

job_status() { nomad job status -short "$1" 2>/dev/null | awk '/^Status/{print $3}'; }

wait_dead() { # job, timeout_s
  local j="$1" t="${2:-60}"
  for _ in $(seq 1 $((t/2))); do
    [[ "$(job_status "$j")" == "dead" ]] && return 0; sleep 2
  done; return 1
}

first_alloc() { nomad job status "$1" 2>/dev/null | awk '/^Allocations/{f=1;next} f&&/^[0-9a-f]{8}/{print $1; exit}'; }

alloc_logs() { # alloc task
  nomad alloc logs "$1" "$2" 2>/dev/null; nomad alloc logs -stderr "$1" "$2" 2>/dev/null
}

expect_job_success() { # job task marker
  local j="$1" task="$2" marker="$3" a
  wait_dead "$j" || { bad "$j did not finish"; return; }
  a=$(first_alloc "$j"); [[ -n "$a" ]] || { bad "$j: no alloc"; return; }
  if alloc_logs "$a" "$task" | grep -q "$marker"; then ok "$j: '$marker'"; else bad "$j: marker '$marker' missing"; fi
  local failed
  failed=$(nomad alloc status "$a" 2>/dev/null | grep -cE 'Failed *= *true' || true)
  [[ "$failed" == "0" ]] && ok "$j: alloc not failed" || bad "$j: alloc failed"
}

expect_negative_permission_failure() { # job task
  local j="$1" task="$2" a status events
  a=$(first_alloc "$j"); [[ -n "$a" ]] || { bad "$j: no alloc"; return; }
  # wait until alloc reaches failed/pending-with-template-error (max 60s)
  for _ in $(seq 1 30); do
    status=$(nomad alloc status "$a" 2>/dev/null || true)
    grep -qiE 'Template failed|permission denied|403' <<<"$status" && break
    grep -qE '^Client Status *= *complete' <<<"$status" && break
    sleep 2
  done
  if alloc_logs "$a" "$task" | grep -q 'NEGATIVE-TEST-BREACH'; then
    bad "CRITICAL: negative job task STARTED — policy did not block the read"; return
  fi
  if grep -qiE 'permission denied|403' <<<"$status"; then
    ok "negative job blocked by Vault permission denied"
  elif grep -qE 'Missing: vault.read\(kv/data/prismatic/lab/prismatic_worker' <<<"$status" \
       && ! grep -qE 'Task Started' <<<"$status"; then
    ok "negative job blocked (template stuck on denied read, task never started)"
  elif grep -qiE 'Template failed' <<<"$status"; then
    echo "INVESTIGATE: template failed for a non-403 reason:"; grep -iE 'Template' <<<"$status" | head -3
    bad "negative job failed for unexpected reason"
  else
    echo "INVESTIGATE: alloc state unclear"; grep -E 'Client Status|Desired' <<<"$status" | head -4
    bad "negative job did not show expected permission failure"
  fi
}

leak_scan() {
  local leaked=0 corpus="fake_lab_secret fake_lab_jwt fake_lab_provider fake_password fake_meilisearch"
  for j in vault-template-worker-lab vault-template-file-lab vault-template-negative-lab; do
    local a; a=$(first_alloc "$j"); [[ -n "$a" ]] || continue
    for task in check-env check-file must-fail; do
      for needle in $corpus; do
        if alloc_logs "$a" "$task" 2>/dev/null | grep -q "$needle"; then
          bad "SECRET LEAK: '$needle' found in $j/$task logs"; leaked=1
        fi
      done
    done
  done
  [[ "$leaked" == "0" ]] && ok "secret leak scan: no fake values in any allocation logs"
}

expect_job_success vault-template-worker-lab check-env  'worker env keys present'
expect_job_success vault-template-file-lab   check-file 'generated secret file exists'
expect_negative_permission_failure vault-template-negative-lab must-fail
leak_scan

echo "Vault+Nomad lab tests passed: $PASS"
echo "Vault+Nomad lab tests failed: $FAIL"
exit $((FAIL>0))
