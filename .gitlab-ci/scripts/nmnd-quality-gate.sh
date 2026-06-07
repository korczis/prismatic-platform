#!/bin/bash
set -euo pipefail

# GitLab CI: NMND Quality Gate Script
# Authority: ABSOLUTE COMPLIANCE REQUIRED
# This script enforces NMND compliance in GitLab CI/CD pipelines

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
BOLD='\033[1m'
NC='\033[0m' # No Color

echo -e "${PURPLE}⚡ NMND QUALITY GATE${NC}"
echo -e "${PURPLE}Authority: ABSOLUTE COMPLIANCE REQUIRED${NC}"
echo -e "${PURPLE}Environment: GitLab CI/CD${NC}"

# Configuration
ARTIFACTS_DIR="${CI_PROJECT_DIR}/.aiad/evidence"
REPORTS_DIR="${CI_PROJECT_DIR}/.aiad/reports"
NMND_REPORT="${ARTIFACTS_DIR}/nmnd_quality_gate.json"
JUNIT_REPORT="${ARTIFACTS_DIR}/nmnd_junit.xml"
METRICS_FILE="${ARTIFACTS_DIR}/nmnd_metrics.env"

# Create directories
mkdir -p "$ARTIFACTS_DIR"
mkdir -p "$REPORTS_DIR"

# Parse command line arguments
MODE="${1:-validate}"  # validate, fix, report, metrics
ACTION="${2:-enforce}" # enforce, warn, detect

echo -e "\n${BOLD}Configuration:${NC}"
echo -e "  Mode: $MODE"
echo -e "  Action: $ACTION"
echo -e "  Pipeline: ${CI_PIPELINE_SOURCE:-manual}"
echo -e "  Branch: ${CI_COMMIT_REF_NAME:-unknown}"
echo -e "  MR: ${CI_MERGE_REQUEST_IID:-none}"

# ============================================================================
# NMND Validation Phase
# ============================================================================

validate_nmnd_compliance() {
    echo -e "\n${BOLD}🔍 NMND COMPLIANCE VALIDATION${NC}"
    echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    # Run comprehensive NMND validation.
    # The current task is `mix nmnd` (the legacy nmnd.validate/fix/report
    # subtasks no longer exist) and it emits the JSON report on stdout, so we
    # capture it to the report file. The first `{`-anchored line onward is
    # extracted to tolerate any leading mix preamble; `|| true` keeps a
    # non-zero exit (violations present) from aborting under `set -e` — the
    # gate decision is made downstream from the parsed counts.
    echo -e "${BLUE}Running NMND validation suite...${NC}"

    # Capture stdout (compile preamble + report) and stderr to separate logs so
    # a CI failure is diagnosable. Previously stderr was sent to /dev/null and
    # stdout was piped straight into sed, which hid the actual cause when
    # `mix nmnd` produced no JSON (crash, compile error, OOM).
    local nmnd_raw="${ARTIFACTS_DIR}/nmnd_raw_stdout.log"
    local nmnd_err="${ARTIFACTS_DIR}/nmnd_stderr.log"

    # Pre-compile separately so the scan's stdout is not polluted with mix's
    # per-app "==> app" / "Generated app" / "Compiling N files" progress. On CI
    # that compile output (95 apps, cold cache) preceded the JSON and defeated
    # the brace extraction below — `mix nmnd` itself exited 0 with a valid
    # report, but the report file came out empty. Output is discarded here;
    # any genuine compile error still surfaces when the scan re-runs.
    mix compile >/dev/null 2>&1 || true

    local mix_exit=0
    set +e
    mix nmnd --report json >"$nmnd_raw" 2>"$nmnd_err"
    mix_exit=$?
    set -e
    # Extract from the first bare top-level "{" line to EOF. awk (not sed) so we
    # can strip a trailing CR and surrounding whitespace before comparing — a
    # stricter `/^{$/` sed anchor failed on CI even though the report was valid,
    # because the brace line carried invisible bytes the trace doesn't render.
    # Every emitted line is also CR-stripped so jq never chokes on CRLF. Nested
    # braces are indented (never a bare "{"), so the first match is always the
    # report's outermost object.
    # Slice from the first "{" CHARACTER to EOF via index() (not an exact
    # `s == "{"` match, nor `/^{/`) so a leading ANSI color escape on the brace
    # line — which mix/Logger emits on CI's non-TTY runner — does not defeat the
    # match. The exact-equality form produced an empty report despite `mix nmnd`
    # exit 0, failing the gate. Preamble lines (==> app / Compiling / Generated)
    # never contain "{"; pretty-printed JSON puts the outer "{" on its own line,
    # so the first "{" is always the report's outermost object. Every emitted
    # line is CR-stripped so jq never chokes on CRLF.
    awk '
      f { line = $0; sub(/\r$/, "", line); print line; next }
      {
        p = index($0, "{")
        if (p > 0) { f = 1; line = substr($0, p); sub(/\r$/, "", line); print line }
      }
    ' "$nmnd_raw" > "$NMND_REPORT" 2>/dev/null || true

    if [[ -s "$NMND_REPORT" ]] && jq empty "$NMND_REPORT" >/dev/null 2>&1; then
        echo -e "${GREEN}✅ NMND scan completed${NC}"
    else
        echo -e "${RED}❌ NMND scan did not produce a valid JSON report${NC}"
        echo -e "${YELLOW}   mix nmnd exit code: ${mix_exit}${NC}"
        echo -e "${YELLOW}   --- mix stderr (last 50 lines) ---${NC}"
        tail -n 50 "$nmnd_err" 2>/dev/null || echo "   (no stderr captured)"
        echo -e "${YELLOW}   --- mix stdout (first 20 lines) ---${NC}"
        head -n 20 "$nmnd_raw" 2>/dev/null || echo "   (no stdout captured)"
        echo -e "${YELLOW}   --- mix stdout (last 20 lines) ---${NC}"
        tail -n 20 "$nmnd_raw" 2>/dev/null
        echo -e "${YELLOW}   --- bytes around first brace line (od -c) ---${NC}"
        grep -n '{' "$nmnd_raw" 2>/dev/null | head -1 | cut -d: -f1 | xargs -I{} sed -n '{}p' "$nmnd_raw" 2>/dev/null | od -c | head -3
        return 1
    fi

    # Parse results. Current schema (mix nmnd --report json):
    #   .summary.{total,blocking,warning,architecture}, .compliance.percentage
    # mapped onto the gate's critical/high/medium tiers (blocking == critical).
    if [[ -f "$NMND_REPORT" ]]; then
        TOTAL_VIOLATIONS=$(jq -r '.summary.total // 0' "$NMND_REPORT" 2>/dev/null || echo "0")
        CRITICAL_VIOLATIONS=$(jq -r '.summary.blocking // 0' "$NMND_REPORT" 2>/dev/null || echo "0")
        HIGH_VIOLATIONS=$(jq -r '.summary.warning // 0' "$NMND_REPORT" 2>/dev/null || echo "0")
        MEDIUM_VIOLATIONS=$(jq -r '.summary.architecture // 0' "$NMND_REPORT" 2>/dev/null || echo "0")
        COMPLIANCE_STATUS=$(jq -r 'if (.summary.blocking // 0) > 0 then "non_compliant" else "compliant" end' "$NMND_REPORT" 2>/dev/null || echo "unknown")
    else
        echo -e "${RED}❌ NMND report not generated${NC}"
        # Numeric defaults — downstream `[ "$VAR" -gt 0 ]` checks (lines ~174,
        # 247, 252, 257, 269, 380) trigger an arithmetic error under
        # `set -euo pipefail` if any of these are strings like "unknown",
        # which silently kills the script before it can report the missing
        # report. Keep COMPLIANCE_STATUS as a string — only numeric vars need
        # numeric defaults.
        TOTAL_VIOLATIONS="0"
        CRITICAL_VIOLATIONS="0"
        HIGH_VIOLATIONS="0"
        MEDIUM_VIOLATIONS="0"
        COMPLIANCE_STATUS="unknown"
    fi

    echo -e "\n${BOLD}📊 VALIDATION RESULTS:${NC}"
    echo -e "  Total violations: $TOTAL_VIOLATIONS"
    echo -e "  Critical: $CRITICAL_VIOLATIONS"
    echo -e "  High: $HIGH_VIOLATIONS"
    echo -e "  Medium: $MEDIUM_VIOLATIONS"
    echo -e "  Status: $COMPLIANCE_STATUS"

    # Export metrics for GitLab CI
    cat > "$METRICS_FILE" << EOF
NMND_TOTAL_VIOLATIONS=$TOTAL_VIOLATIONS
NMND_CRITICAL_VIOLATIONS=$CRITICAL_VIOLATIONS
NMND_HIGH_VIOLATIONS=$HIGH_VIOLATIONS
NMND_MEDIUM_VIOLATIONS=$MEDIUM_VIOLATIONS
NMND_COMPLIANCE_STATUS=$COMPLIANCE_STATUS
NMND_VALIDATION_TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
EOF

    # Generate JUnit report for GitLab
    generate_junit_report

    # Determine gate status
    determine_gate_status "$ACTION"
}

# ============================================================================
# NMND Fixing Phase
# ============================================================================

fix_nmnd_violations() {
    echo -e "\n${BOLD}🔧 NMND AUTOMATED FIXING${NC}"
    echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    # Run automated fixing
    echo -e "${BLUE}Running NMND automated fixes...${NC}"

    if mix nmnd --fix; then
        echo -e "${GREEN}✅ NMND fixes applied${NC}"

        # Re-validate after fixes
        echo -e "${BLUE}Re-validating after fixes...${NC}"
        validate_nmnd_compliance
    else
        echo -e "${RED}❌ NMND fixing failed${NC}"
        return 1
    fi
}

# ============================================================================
# NMND Reporting Phase
# ============================================================================

generate_nmnd_report() {
    echo -e "\n${BOLD}📊 NMND COMPREHENSIVE REPORTING${NC}"
    echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    # The current `mix nmnd` task only emits summary/detailed/json — it has no
    # html/markdown/prometheus formatters. We derive those artifacts from the
    # JSON report produced during validation ($NMND_REPORT) so this remains a
    # pure presentation step with no dependency on removed subtasks.
    local total="${TOTAL_VIOLATIONS:-0}" crit="${CRITICAL_VIOLATIONS:-0}"
    local high="${HIGH_VIOLATIONS:-0}" med="${MEDIUM_VIOLATIONS:-0}"

    # Markdown report (also used for MR comments) — the task's detailed format.
    MARKDOWN_REPORT="$REPORTS_DIR/nmnd_report.md"
    {
        echo "# NMND Quality Gate Report"
        echo ""
        echo "- Total violations: ${total}"
        echo "- Blocking (critical): ${crit}"
        echo "- Warning (high): ${high}"
        echo "- Architecture (medium): ${med}"
        echo "- Status: ${COMPLIANCE_STATUS:-unknown}"
        echo ""
        echo '```'
        mix nmnd --report detailed 2>/dev/null || true
        echo '```'
    } > "$MARKDOWN_REPORT" 2>/dev/null \
        && echo -e "${GREEN}✅ Markdown report generated: $MARKDOWN_REPORT${NC}" \
        || echo -e "${YELLOW}⚠️ Markdown report generation failed${NC}"

    if [[ -f "$MARKDOWN_REPORT" && -n "${CI_MERGE_REQUEST_IID:-}" ]]; then
        post_mr_comment "$MARKDOWN_REPORT"
    fi

    # HTML report for GitLab Pages — minimal wrapper around the markdown body.
    HTML_REPORT="$REPORTS_DIR/nmnd_report.html"
    {
        echo "<!DOCTYPE html><html><head><meta charset=\"utf-8\"><title>NMND Quality Gate</title></head><body><pre>"
        sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g' "$MARKDOWN_REPORT" 2>/dev/null || true
        echo "</pre></body></html>"
    } > "$HTML_REPORT" 2>/dev/null \
        && echo -e "${GREEN}✅ HTML report generated: $HTML_REPORT${NC}" \
        || echo -e "${YELLOW}⚠️ HTML report generation failed${NC}"

    # Prometheus metrics derived from the parsed counts.
    PROMETHEUS_REPORT="$ARTIFACTS_DIR/nmnd_metrics.txt"
    {
        echo "# HELP nmnd_violations_total NMND doctrine violations by tier"
        echo "# TYPE nmnd_violations_total gauge"
        echo "nmnd_violations_total{tier=\"all\"} ${total}"
        echo "nmnd_violations_total{tier=\"blocking\"} ${crit}"
        echo "nmnd_violations_total{tier=\"warning\"} ${high}"
        echo "nmnd_violations_total{tier=\"architecture\"} ${med}"
    } > "$PROMETHEUS_REPORT" 2>/dev/null \
        && echo -e "${GREEN}✅ Prometheus metrics generated: $PROMETHEUS_REPORT${NC}" \
        || echo -e "${YELLOW}⚠️ Prometheus metrics generation failed${NC}"
}

# ============================================================================
# GitLab Integration Functions
# ============================================================================

generate_junit_report() {
    local junit_file="$JUNIT_REPORT"

    cat > "$junit_file" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<testsuites>
  <testsuite name="NMND Compliance" tests="1" failures="$([ "$CRITICAL_VIOLATIONS" -gt 0 ] && echo 1 || echo 0)" errors="0" time="0">
    <testcase name="NMND Quality Gate" classname="NMND.Compliance">
$(if [ "$CRITICAL_VIOLATIONS" -gt 0 ]; then
cat << EOT
      <failure message="Critical NMND violations detected">
        Critical violations: $CRITICAL_VIOLATIONS
        High violations: $HIGH_VIOLATIONS
        Medium violations: $MEDIUM_VIOLATIONS
        Total violations: $TOTAL_VIOLATIONS

        NMND compliance status: $COMPLIANCE_STATUS

        Action required: Fix all critical violations before deployment.
      </failure>
EOT
fi)
    </testcase>
  </testsuite>
</testsuites>
EOF

    echo -e "${GREEN}✅ JUnit report generated: $junit_file${NC}"
}

post_mr_comment() {
    local markdown_file="$1"

    if [[ ! -f "$markdown_file" ]]; then
        echo -e "${YELLOW}⚠️ Markdown report not found for MR comment${NC}"
        return
    fi

    # Check if GitLab API token is available
    if [[ -z "${GITLAB_TOKEN:-}" ]]; then
        echo -e "${YELLOW}⚠️ GITLAB_TOKEN not available, skipping MR comment${NC}"
        return
    fi

    # Prepare comment body
    local comment_body
    comment_body=$(cat << EOF
## 🛡️ NMND Quality Gate Report

**Pipeline:** [$CI_PIPELINE_ID]($CI_PIPELINE_URL)
**Commit:** [\`${CI_COMMIT_SHORT_SHA}\`]($CI_PROJECT_URL/-/commit/$CI_COMMIT_SHA)

$(cat "$markdown_file")

---
*Generated by NMND Quality Gate in GitLab CI*
EOF
)

    # Post comment to MR
    local api_url="${CI_API_V4_URL}/projects/${CI_PROJECT_ID}/merge_requests/${CI_MERGE_REQUEST_IID}/notes"

    curl -s -X POST \
        -H "PRIVATE-TOKEN: $GITLAB_TOKEN" \
        -H "Content-Type: application/json" \
        -d "{\"body\": $(echo "$comment_body" | jq -R -s .)}" \
        "$api_url" > /dev/null

    echo -e "${GREEN}✅ MR comment posted${NC}"
}

determine_gate_status() {
    local action="$1"

    echo -e "\n${BOLD}🚪 QUALITY GATE DECISION${NC}"
    echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    case "$action" in
        "enforce")
            # NMND blocking ratchet: grandfather legacy debt, block only NEW
            # blocking violations. Baseline tracked in
            # .aiad/baselines/nmnd-blocking.count (monotonic decrease, same model
            # as ZERO's zero-bare-rescue.count). A missing baseline defaults to 0
            # (strict) so a fresh checkout never silently disables the gate.
            local baseline_file="${NMND_BASELINE_FILE:-.aiad/baselines/nmnd-blocking.count}"
            local baseline=0
            if [[ -f "$baseline_file" ]]; then
                local raw_baseline
                raw_baseline="$(tr -d '[:space:]' < "$baseline_file")"
                if [[ "$raw_baseline" =~ ^[0-9]+$ ]]; then
                    baseline="$raw_baseline"
                else
                    # Fail loudly rather than silently coercing a malformed
                    # baseline (comment/blank/corrupt write) to 0 (strict),
                    # which would spuriously block on legacy debt.
                    echo -e "${RED}❌ NMND baseline file is malformed${NC}"
                    echo -e "${RED}   $baseline_file = '$raw_baseline' (expected a plain integer)${NC}"
                    exit 1
                fi
            fi

            if [[ "$CRITICAL_VIOLATIONS" -gt "$baseline" ]]; then
                echo -e "${RED}❌ QUALITY GATE: FAILED${NC}"
                echo -e "${RED}   NEW blocking NMND violations: $CRITICAL_VIOLATIONS > baseline $baseline${NC}"
                echo -e "${RED}   Introduced $((CRITICAL_VIOLATIONS - baseline)) new blocking violation(s).${NC}"
                echo -e "${RED}   PIPELINE BLOCKED — fix the new violations (do not raise the baseline).${NC}"
                exit 1
            fi

            if [[ "$CRITICAL_VIOLATIONS" -lt "$baseline" ]]; then
                echo -e "${GREEN}✅ QUALITY GATE: PASSED (ratchet improved)${NC}"
                echo -e "${GREEN}   Blocking violations reduced: $CRITICAL_VIOLATIONS < baseline $baseline${NC}"
                echo -e "${YELLOW}   ↓ Lock in the gain: echo $CRITICAL_VIOLATIONS > $baseline_file${NC}"
            else
                echo -e "${GREEN}✅ QUALITY GATE: PASSED (at grandfathered baseline)${NC}"
                echo -e "${GREEN}   Blocking violations at baseline: $CRITICAL_VIOLATIONS${NC}"
            fi

            # Warning + architecture severities are legacy debt — advisory only,
            # never hard-block (Phase 1). Tracked separately if/when ratcheted.
            if [[ "${HIGH_VIOLATIONS:-0}" -gt 0 || "${MEDIUM_VIOLATIONS:-0}" -gt 0 ]]; then
                echo -e "${YELLOW}   Advisory (non-blocking): ${HIGH_VIOLATIONS:-0} warning + ${MEDIUM_VIOLATIONS:-0} architecture${NC}"
            fi
            exit 0
            ;;
        "warn")
            if [[ "$CRITICAL_VIOLATIONS" -gt 0 ]]; then
                echo -e "${YELLOW}⚠️ QUALITY GATE: WARNING (Critical violations found)${NC}"
                echo -e "${YELLOW}   Critical violations: $CRITICAL_VIOLATIONS${NC}"
                echo -e "${YELLOW}   High violations: $HIGH_VIOLATIONS${NC}"
                echo -e "${YELLOW}   PIPELINE CONTINUES WITH WARNING${NC}"
            else
                echo -e "${GREEN}✅ QUALITY GATE: PASSED${NC}"
                echo -e "${GREEN}   No critical NMND violations${NC}"
            fi
            exit 0
            ;;
        "detect")
            echo -e "${BLUE}ℹ️ QUALITY GATE: DETECTION MODE${NC}"
            echo -e "${BLUE}   Total violations: $TOTAL_VIOLATIONS${NC}"
            echo -e "${BLUE}   Critical: $CRITICAL_VIOLATIONS, High: $HIGH_VIOLATIONS, Medium: $MEDIUM_VIOLATIONS${NC}"
            echo -e "${BLUE}   PIPELINE CONTINUES (DETECTION ONLY)${NC}"
            exit 0
            ;;
        *)
            echo -e "${RED}❌ Unknown action: $action${NC}"
            exit 1
            ;;
    esac
}

# ============================================================================
# Metrics Collection
# ============================================================================

collect_nmnd_metrics() {
    echo -e "\n${BOLD}📈 NMND METRICS COLLECTION${NC}"
    echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    # Collect additional platform metrics
    local metrics_extended="$ARTIFACTS_DIR/nmnd_extended_metrics.json"

    cat > "$metrics_extended" << EOF
{
    "pipeline": {
        "id": "$CI_PIPELINE_ID",
        "source": "$CI_PIPELINE_SOURCE",
        "branch": "$CI_COMMIT_REF_NAME",
        "commit": "$CI_COMMIT_SHA",
        "mr_iid": "${CI_MERGE_REQUEST_IID:-null}",
        "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
    },
    "nmnd": {
        "total_violations": $TOTAL_VIOLATIONS,
        "critical_violations": $CRITICAL_VIOLATIONS,
        "high_violations": $HIGH_VIOLATIONS,
        "medium_violations": $MEDIUM_VIOLATIONS,
        "compliance_status": "$COMPLIANCE_STATUS"
    },
    "environment": {
        "runner": "${RUNNER_ID:-unknown}",
        "executor": "${CI_RUNNER_EXECUTABLE_ARCH:-unknown}",
        "elixir_version": "$(elixir --version | grep 'Elixir' | awk '{print $2}' || echo 'unknown')",
        "mix_env": "${MIX_ENV:-dev}"
    }
}
EOF

    echo -e "${GREEN}✅ Extended metrics collected: $metrics_extended${NC}"

    # Push metrics to monitoring system (if configured)
    if [[ -n "${MONITORING_ENDPOINT:-}" ]]; then
        push_metrics_to_monitoring "$metrics_extended"
    fi
}

push_metrics_to_monitoring() {
    local metrics_file="$1"

    echo -e "${BLUE}Pushing metrics to monitoring endpoint...${NC}"

    if curl -s -X POST \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer ${MONITORING_TOKEN:-}" \
        -d "@$metrics_file" \
        "$MONITORING_ENDPOINT/nmnd" > /dev/null; then
        echo -e "${GREEN}✅ Metrics pushed to monitoring system${NC}"
    else
        echo -e "${YELLOW}⚠️ Failed to push metrics to monitoring system${NC}"
    fi
}

# ============================================================================
# Main Execution Logic
# ============================================================================

main() {
    echo -e "\n${BOLD}🚀 NMND QUALITY GATE EXECUTION${NC}"
    echo -e "${BOLD}Started at: $(date)${NC}"

    case "$MODE" in
        "validate")
            validate_nmnd_compliance
            ;;
        "fix")
            fix_nmnd_violations
            ;;
        "report")
            validate_nmnd_compliance
            generate_nmnd_report
            ;;
        "metrics")
            validate_nmnd_compliance
            collect_nmnd_metrics
            ;;
        "full")
            validate_nmnd_compliance
            if [[ "$CRITICAL_VIOLATIONS" -gt 0 && "$ACTION" == "fix" ]]; then
                fix_nmnd_violations
            fi
            generate_nmnd_report
            collect_nmnd_metrics
            ;;
        *)
            echo -e "${RED}❌ Unknown mode: $MODE${NC}"
            echo -e "${YELLOW}Available modes: validate, fix, report, metrics, full${NC}"
            exit 1
            ;;
    esac

    echo -e "\n${BOLD}🏁 NMND QUALITY GATE COMPLETE${NC}"
    echo -e "${BOLD}Completed at: $(date)${NC}"
}

# Execute main function
main "$@"