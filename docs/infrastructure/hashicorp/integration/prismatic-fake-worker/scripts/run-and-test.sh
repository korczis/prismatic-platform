#!/usr/bin/env bash
# Prismatic-shaped fake worker — full test run against the RUNNING integration
# lab (start it first: ../vault-nomad-lab/scripts/vault-nomad-lab-start.sh + bootstrap).
# Tests: batch drain, JSON log shape, service health heartbeat, crash->restart,
# graceful shutdown, secret leak scan. Never prints secret values.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../vault-nomad-lab/scripts" && pwd)/lib.sh"
guard_env; guard_vault_is_lab
WORKER_LAB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$WORKER_LAB_DIR/output"; mkdir -p "$OUT"
cd "$WORKER_LAB_DIR"   # file() in jobspecs resolves relative to CWD

# integration-lab node check (reuses the vault-nomad lab agent)
nomad node status 2>/dev/null | grep -qE '\blab\b.*nomad-vault-lab-node01' \
  || { echo "GUARD FAIL: integration lab agent not running"; exit 1; }

PASS=0; FAIL=0
ok()  { echo "PASS: $*"; PASS=$((PASS+1)); }
bad() { echo "FAIL: $*"; FAIL=$((FAIL+1)); }

first_alloc() { nomad job status "$1" 2>/dev/null | awk '/^Allocations/{f=1;next} f&&/^[0-9a-f]{8}/{print $1; exit}'; }
logs_of()     { nomad alloc logs "$1" fake-worker 2>/dev/null; }

# ---------- 1) BATCH ----------
nomad job validate jobs/prismatic-fake-worker-batch.nomad.hcl >/dev/null && ok "batch: validate"
nomad job run -detach jobs/prismatic-fake-worker-batch.nomad.hcl >/dev/null
for _ in $(seq 1 30); do
  [[ "$(nomad job status -short prismatic-fake-worker-batch | awk '/^Status/{print $3}')" == "dead" ]] && break; sleep 2
done
BA=$(first_alloc prismatic-fake-worker-batch)
logs_of "$BA" > "$OUT/batch.log"
grep -q '"event":"startup"' "$OUT/batch.log" && ok "batch: startup logged" || bad "batch: startup missing"
[[ "$(grep -c '"event":"item_processed"' "$OUT/batch.log")" == "5" ]] && ok "batch: 5 items drained" || bad "batch: item count != 5"
grep -q '"event":"shutdown_complete"' "$OUT/batch.log" && ok "batch: clean completion" || bad "batch: no clean completion"
# JSON shape: every line must parse
if python3 -c 'import json,sys; [json.loads(l) for l in open(sys.argv[1]) if l.strip()]' "$OUT/batch.log" 2>/dev/null; then
  ok "batch: all log lines are valid JSON"
else bad "batch: non-JSON log line found"; fi

# ---------- 2) SERVICE: start + health heartbeat ----------
nomad job validate jobs/prismatic-fake-worker-service.nomad.hcl >/dev/null && ok "service: validate"
nomad job run -detach jobs/prismatic-fake-worker-service.nomad.hcl >/dev/null
sleep 6
SA=$(first_alloc prismatic-fake-worker-service)
[[ -n "$SA" ]] || { bad "service: no alloc"; exit 1; }
h1=$(nomad alloc fs "$SA" alloc/data/health.json 2>/dev/null)
grep -q '"status":"healthy"' <<<"$h1" && ok "service: health file healthy" || bad "service: health file missing"
sleep 4
h2=$(nomad alloc fs "$SA" alloc/data/health.json 2>/dev/null)
[[ "$h1" != "$h2" ]] && ok "service: heartbeat advances" || bad "service: heartbeat stale"

# ---------- 3) SERVICE: crash -> restart policy ----------
pid_kill_marker_before=$(nomad alloc status "$SA" | grep -c 'Restarting' || true)
nomad alloc signal -s SIGKILL "$SA" fake-worker 2>/dev/null || nomad alloc signal -s KILL "$SA" fake-worker
sleep 12
astat=$(nomad alloc status "$SA")
if grep -qE 'Restarting|Restart Signaled|Started' <<<"$astat" && grep -qE 'restart' <<<"$(grep -i 'Restarting' <<<"$astat" || echo restart)"; then
  restarts=$(grep -cE '^.*Restarting.*$' <<<"$astat" || true)
  [[ "$restarts" -gt "$pid_kill_marker_before" ]] && ok "service: task restarted after SIGKILL (restart events: $restarts)" \
    || bad "service: no restart event after SIGKILL"
else bad "service: unexpected state after SIGKILL"; fi
sleep 3
h3=$(nomad alloc fs "$SA" alloc/data/health.json 2>/dev/null)
grep -q '"status":"healthy"' <<<"$h3" && ok "service: healthy again after restart" || bad "service: not healthy after restart"

# ---------- 4) SERVICE: graceful shutdown ----------
nomad job stop -detach prismatic-fake-worker-service >/dev/null
for _ in $(seq 1 15); do
  [[ "$(nomad job status -short prismatic-fake-worker-service | awk '/^Status/{print $3}')" == "dead" ]] && break; sleep 2
done
logs_of "$SA" > "$OUT/service.log"
grep -q '"event":"shutdown_requested"' "$OUT/service.log" && ok "service: SIGTERM trapped (drain started)" || bad "service: drain not logged"
grep -q '"event":"shutdown_complete"' "$OUT/service.log" && ok "service: graceful drain completed (exit 0 path)" || bad "service: no graceful completion"
nomad alloc status "$SA" | grep -q 'Killing' && true   # informational only

# ---------- 5) leak scan (values, not names) ----------
leak=0
for needle in fake_lab_secret fake_password fake_lab_jwt fake_lab_provider fake_meilisearch; do
  grep -q "$needle" "$OUT/batch.log" "$OUT/service.log" 2>/dev/null && { bad "SECRET LEAK: '$needle' in worker logs"; leak=1; }
done
[[ "$leak" == "0" ]] && ok "leak scan: no secret values in worker logs"

echo ""
echo "Fake worker tests passed: $PASS"
echo "Fake worker tests failed: $FAIL"
exit $((FAIL>0))
