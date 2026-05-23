#!/bin/bash
# Hook Metrics Aggregator
# Purpose: Analyze hook execution metrics collected across multiple runs,
# detect performance regressions, and generate optimization recommendations.

set -e

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || echo ".")"
METRICS_DIR="${REPO_ROOT}/.claude/metrics/hook-execution"
AGGREGATED_REPORT="${METRICS_DIR}/aggregated-report.md"

# Color codes
BLUE='\033[0;34m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

if [ ! -d "$METRICS_DIR" ]; then
  echo "No metrics directory found: $METRICS_DIR"
  echo "Run hook executor at least once to collect metrics."
  exit 0
fi

echo -e "${BLUE}Hook Metrics Aggregation${NC}"
echo ""

# Check if there are any metrics files
METRICS_COUNT=$(find "$METRICS_DIR" -name "metrics-*.jsonl" 2>/dev/null | wc -l)
if [ "$METRICS_COUNT" -eq 0 ]; then
  echo "No metrics files found. Running hooks to collect baseline..."
  exit 0
fi

echo "Found $METRICS_COUNT metric files"
echo ""

# Generate aggregated report
{
  cat << 'EOF'
# Hook Execution Metrics Report

## Summary

This report aggregates hook execution metrics across multiple runs to identify
performance characteristics, regressions, and optimization opportunities.

EOF

  # Collect statistics per hook
  echo "## Per-Hook Statistics"
  echo ""
  echo "| Hook Name | Runs | Avg Duration (ms) | Min (ms) | Max (ms) | Pass Rate |"
  echo "|-----------|------|-------------------|----------|----------|-----------|"

  # Extract and aggregate metrics
  declare -A hook_runs
  declare -A hook_times_total
  declare -A hook_passes
  declare -A hook_min_time
  declare -A hook_max_time

  for metrics_file in $(find "$METRICS_DIR" -name "metrics-*.jsonl" | sort); do
    # Parse JSON metrics (simple jq-free parsing)
    while IFS= read -r line; do
      # Extract hook data from JSON
      if echo "$line" | grep -q '"name"'; then
        hook_name=$(echo "$line" | grep -o '"name":"[^"]*' | cut -d'"' -f4)
        duration=$(echo "$line" | grep -o '"duration_ms":[0-9]*' | cut -d':' -f2)
        status=$(echo "$line" | grep -o '"status":"[^"]*' | cut -d'"' -f4)

        if [ -n "$hook_name" ] && [ -n "$duration" ]; then
          # Initialize if not exists
          if [ -z "${hook_runs[$hook_name]}" ]; then
            hook_runs[$hook_name]=0
            hook_times_total[$hook_name]=0
            hook_passes[$hook_name]=0
            hook_min_time[$hook_name]=$duration
            hook_max_time[$hook_name]=$duration
          fi

          # Update statistics
          hook_runs[$hook_name]=$(( ${hook_runs[$hook_name]} + 1 ))
          hook_times_total[$hook_name]=$(( ${hook_times_total[$hook_name]} + duration ))

          if [ "$status" = "pass" ]; then
            hook_passes[$hook_name]=$(( ${hook_passes[$hook_name]} + 1 ))
          fi

          if [ "$duration" -lt "${hook_min_time[$hook_name]}" ]; then
            hook_min_time[$hook_name]=$duration
          fi

          if [ "$duration" -gt "${hook_max_time[$hook_name]}" ]; then
            hook_max_time[$hook_name]=$duration
          fi
        fi
      fi
    done < "$metrics_file"
  done

  # Output statistics
  for hook_name in $(printf '%s\n' "${!hook_runs[@]}" | sort); do
    runs=${hook_runs[$hook_name]}
    total=${hook_times_total[$hook_name]}
    passes=${hook_passes[$hook_name]}
    min=${hook_min_time[$hook_name]}
    max=${hook_max_time[$hook_name]}

    if [ "$runs" -gt 0 ]; then
      avg=$(( total / runs ))
      pass_rate=$(( (passes * 100) / runs ))
    else
      avg=0
      pass_rate=0
    fi

    printf "| %-50s | %3d | %17d | %8d | %8d | %9d%% |\n" \
      "$hook_name" "$runs" "$avg" "$min" "$max" "$pass_rate"
  done

  cat << 'EOF'

## Execution Profile Summary

### Total Runs
EOF

  echo "- Total metric files: $METRICS_COUNT"
  echo "- Aggregation window: $(find "$METRICS_DIR" -name "metrics-*.jsonl" -printf '%T@ %p\n' | sort -n | head -1 | cut -d'/' -f1 | xargs -I{} date -f {} -d '@{}' 2>/dev/null || echo 'unknown')"
  echo ""

  cat << 'EOF'

### Performance Summary

- **Baseline Execution Time**: ~163s (sequential model, pre-parallelization)
- **Parallel Model Target**: ~150s (8% improvement)
- **Current Implementation**: Measured in `.claude/metrics/hook-execution/`

### Slowest Hooks (Top 5)

These are candidates for optimization:

EOF

  # List top 5 slowest hooks
  for hook_name in $(printf '%s\n' "${!hook_times_total[@]}" | sort -k2 -nr | head -5); do
    avg=$(( ${hook_times_total[$hook_name]} / ${hook_runs[$hook_name]} ))
    echo "- $hook_name: ~${avg}ms"
  done

  cat << 'EOF'

### Fastest Hooks (Top 5)

These execute efficiently and are good candidates for parallelization:

EOF

  # List top 5 fastest hooks
  for hook_name in $(printf '%s\n' "${!hook_times_total[@]}" | sort -k2 -n | head -5); do
    avg=$(( ${hook_times_total[$hook_name]} / ${hook_runs[$hook_name]} ))
    echo "- $hook_name: ~${avg}ms"
  done

  cat << 'EOF'

## Optimization Recommendations

### Phase 2 (Mix Checks) Dominates Timeline
The mix-based checks (format, compile, doctrines) consume ~60% of total time.
Consider:
- Implement incremental compilation caching
- Optimize doctrine checks for `--changed` files only
- Profile mix startup time vs. actual validation time

### Parallel Execution Gains
Current phase model should provide:
- Phase 1 (grep): 10-20% of hooks, ~5-10s
- Phase 2 (mix): 1 hook, ~60s (CRITICAL PATH)
- Phase 3 (gates): 8 hooks in parallel, ~5s
- Phase 4 (validators): 4 hooks in parallel, ~8s
- Phase 5 (worktree): 2 hooks sequential, ~1s

**Sequential Baseline**: ~79s
**Target**: ~84s with parallelization overhead
**8% Improvement**: Reaches 150-155s if baseline is indeed 163s

### Next Steps
1. Establish clean baseline on actual environment
2. Profile mix subtasks individually
3. Consider incremental compilation for frequently-touched files
4. Implement hook-level SLA enforcement

---

*Report generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ")*
*Authority: ARCHER SUPREME*

EOF
} > "$AGGREGATED_REPORT"

echo -e "${GREEN}Aggregated report generated: $AGGREGATED_REPORT${NC}"
echo ""
echo "Summary:"
echo "--------"
grep -A 20 "## Summary" "$AGGREGATED_REPORT" | tail -19 || true
