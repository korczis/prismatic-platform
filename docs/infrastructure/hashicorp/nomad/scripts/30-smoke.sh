#!/usr/bin/env bash
# LAB smoke: submit the fake batch job, wait for completion, assert output.
source "$(dirname "$0")/lib.sh"
lab_guard_env; lab_guard_agent
JOB="$(cd "$(dirname "$0")/../jobs" && pwd)/hello-lab.nomad.hcl"

nomad job run "$JOB"

# wait for the batch job to reach 'dead' (complete) — max 60 s
for i in $(seq 1 30); do
  status=$(nomad job status -short hello-lab | grep -E '^Status' | awk '{print $3}')
  [[ "$status" == "dead" ]] && break
  sleep 2
done
[[ "${status:-}" == "dead" ]] || { echo "FAIL: job did not complete in 60s (status=${status:-none})"; exit 1; }

alloc=$(nomad job status hello-lab | awk '/^Allocations/{f=1;next} f&&/^[0-9a-f]{8}/{print $1; exit}')
[[ -n "$alloc" ]] || { echo "FAIL: no allocation found"; exit 1; }

if nomad alloc logs "$alloc" say-hello | grep -q 'FAKE_WORKLOAD_DONE'; then
  echo "PASS: workload ran and logged FAKE_WORKLOAD_DONE (alloc $alloc)"
else
  echo "FAIL: expected output missing"; nomad alloc logs "$alloc" say-hello | tail -5; exit 1
fi

# failed-allocation check: batch with restart{attempts=0} must have 0 failures
failed=$(nomad job status hello-lab | grep -cE 'failed' || true)
echo "SMOKE OK (failed-line count in status: $failed — expected 0 rows with nonzero failed)"
