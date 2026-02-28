#!/usr/bin/env bash
# Archer Supreme CLI Integration Test
# This test invokes the coordinator CLI for each report type and validates report output.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="${SCRIPT_DIR}/../../../../.."
COORDINATOR="${PROJECT_ROOT}/scripts/dev/archer-supreme-coordinator.sh"
VALIDATOR="${PROJECT_ROOT}/scripts/dev/archer-supreme-report-validate.sh"
REPORT_DIR="${PROJECT_ROOT}/reports/archer_supreme"

failures=0

function clean_reports() {
  rm -rf "${REPORT_DIR}"
  mkdir -p "${REPORT_DIR}"
}

function test_log_strategic() {
  clean_reports
  echo "Testing: log strategic"
  "${COORDINATOR}" log strategic title="Mission Alpha" summary="All objectives met" actions="[Deploy,Secure,Report]"
  local report="${REPORT_DIR}/strategic_report.md"
  if [[ ! -f "$report" ]]; then
    echo "FAIL: Strategic report not generated"
    ((failures++))
    return
  fi
  grep -q "Mission Alpha" "$report" && grep -q "All objectives met" "$report" && grep -q "- Deploy" "$report" || {
    echo "FAIL: Strategic report content invalid"
    ((failures++))
  }
}

function test_log_operational() {
  clean_reports
  echo "Testing: log operational"
  "${COORDINATOR}" log operational title="Ops Night" incidents="[Breach,Patch]" status="Stable"
  local report="${REPORT_DIR}/operational_report.md"
  if [[ ! -f "$report" ]]; then
    echo "FAIL: Operational report not generated"
    ((failures++))
    return
  fi
  grep -q "Ops Night" "$report" && grep -q "Stable" "$report" && grep -q "- Breach" "$report" || {
    echo "FAIL: Operational report content invalid"
    ((failures++))
  }
}

function test_log_health_compliance() {
  clean_reports
  echo "Testing: log health_compliance"
  "${COORDINATOR}" log health_compliance title="Audit Q4" compliance="Full" notes="[Checked,Passed]"
  local report="${REPORT_DIR}/health_compliance_report.md"
  if [[ ! -f "$report" ]]; then
    echo "FAIL: Health compliance report not generated"
    ((failures++))
    return
  fi
  grep -q "Audit Q4" "$report" && grep -q "Full" "$report" && grep -q "- Checked" "$report" || {
    echo "FAIL: Health compliance report content invalid"
    ((failures++))
  }
}

function test_report_validation() {
  echo "Testing: report validation"
  "${VALIDATOR}" || {
    echo "FAIL: Report validation failed"
    ((failures++))
  }
}
function test_cli_unknown_command() {
  echo "Testing: unknown command"
  output=$("${COORDINATOR}" foo 2>&1 || true)
  echo "$output" | grep -q "Usage:" || {
    echo "FAIL: Unknown command did not print usage"
    ((failures++))
  }
}

function test_cli_unknown_type() {
  clean_reports
  echo "Testing: unknown type"
  output=$("${COORDINATOR}" log nonsense title="X" 2>&1 || true)
  echo "$output" | grep -q "Error:" || {
    echo "FAIL: Unknown type did not print error"
    ((failures++))
  }
}

function test_cli_malformed_param() {
  clean_reports
  echo "Testing: malformed param"
  output=$("${COORDINATOR}" log strategic title="X" badparam 2>&1 || true)
  report="${REPORT_DIR}/strategic_report.md"
  if [[ ! -f "$report" ]]; then
    echo "FAIL: Strategic report not generated with malformed param"
    ((failures++))
    return
  fi
  grep -q "X" "$report" || {
    echo "FAIL: Strategic report missing expected content with malformed param"
    ((failures++))
  }
}

function test_cli_invalid_data() {
  clean_reports
  echo "Testing: invalid data"
  output=$("${COORDINATOR}" log strategic foo=1 2>&1 || true)
  echo "$output" | grep -q "Error:" || {
    echo "FAIL: Invalid data did not print error"
    ((failures++))
  }
}

# Run all tests
test_log_strategic
test_log_operational
test_log_health_compliance
test_report_validation

if [[ $failures -eq 0 ]]; then
  echo "All Archer Supreme CLI integration tests PASSED."
  exit 0
else
  echo "$failures Archer Supreme CLI integration test(s) FAILED."
  exit 1
fi