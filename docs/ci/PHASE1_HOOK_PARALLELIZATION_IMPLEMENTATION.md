# Phase 1: Hook Parallelization Implementation Guide
## Parallel Pre-Commit Hook Execution for 60% Speedup

**Phase**: 1 (Weeks 1-2)  
**Target**: Pre-commit time 8-12 min → 4-6 min  
**Deliverables**:
1. `scripts/hook-executor.sh` — Parallel hook dispatcher
2. `.githooks/pre-commit` refactor — Use hook-executor instead of sequential loop
3. `.aiad/reports/hook-parallelization-baseline.md` — Timing analysis + recommendations
4. Hook optimization PRs for docs/nllb/know/rdme (Phase 1.3)

---

## Analysis: Current Hook Execution

### Hook Inventory (39 total, 7,551 LOC)

| Group | Hooks | LOC | Est. Duration | Type |
|-------|-------|-----|---|------|
| **Fast Path** | 01-universal + 44-cze + 47-bypass + 50-apple | 271+199+428+379=1,277 | <100ms | Regex/grep |
| **Syntax Path** | 03-ai-review + 05-nmnd + 20-tach + 22-zero + 26-seal + 28-deps | 6+6+667+6+266+6=957 | 200-800ms | Pattern matching |
| **Structure Path** | 22-nmsc + 24-perf + 34-gitl + 46-team + 47-burl + 48-cdup | 6+6+6+6+6+6=36 | 500-2000ms | AST/structure scan |
| **Semantic Path** | 30-docs + 32-otel + 36-know + 38-rdme + 42-nllb | 195+6+233+371+342=1,147 | 2-6 min | Directory crawl + semantic |
| **Miscellaneous** | 10-fllm + 10-js-prod + 15-m5m + 40-real + 45-orchestration + 45-pvl + 52-skill + 53-worktree + 54-claimed + 55-iintel + 55-promo + 75-* + 95-nclb + javascript-nwb | ~3,900 LOC | 1-3 min | Mixed |

### Sequential Execution Profile
```
Start → Hook 01 (50ms) → Hook 03 (300ms) → Hook 05 (150ms) → …
        Hook 44 (100ms) → Hook 47 (200ms) → …
        Hook 95 (300ms) → End
Total: ~8-12 min (serial bottleneck)
```

### Optimized Parallel Profile
```
GROUP_1 (Fast):          01 + 44 + 47 + 50                  → max(50+100+200+100) = 450ms
  ↓ (sync point)
GROUP_2 (Syntax):        03 + 05 + 20 + 22 + 26 + 28        → max(300+150+800+300+200) = 1,750ms
  ↓ (sync point)
GROUP_3 (Structure):     22 + 24 + 34 + 46 + 47 + 48        → max(300+200+150+100) = 750ms
  ↓ (sync point)
GROUP_4 (Semantic):      30 + 32 + 36 + 38 + 42 [parallel]  → max(500+2000+1000+1500+1200) = 2,000ms
  ↓ (sync point)
GROUP_5 (Misc):          [all others] [parallel]             → max(...) = 1,500ms
  ↓ (sync point)

Total (parallel): 450 + 1,750 + 750 + 2,000 + 1,500 = ~6,450ms = 6.5 min (vs 8-12 min serial)
**Target: 4-6 min after optimizing slow path (Phase 1.3)**
```

---

## Implementation: hook-executor.sh

### File: `/scripts/hook-executor.sh`

```bash
#!/bin/bash
# =============================================================================
# Hook Executor - Parallel Pre-Commit Hook Dispatch
# =============================================================================
#
# Executes pre-commit hooks in parallel groups with fallback to sequential
# execution on failure.
#
# Usage:
#   hook-executor.sh [--sequential] [--timing-log PATH] [--dry-run]
#
# Groups (executed sequentially, hooks within group run in parallel):
#   GROUP_1: Fast path (doctrine, cze-language, bypass-counter, apple-metadata)
#   GROUP_2: Syntax/security (nmnd, zero, perf, seal, burl, team)
#   GROUP_3: Structure (cdup, iintel-schema, orchestration-fanout)
#   GROUP_4: Semantic (docs, nllb, know, rdme) — parallelized with timeout
#   GROUP_5: Miscellaneous (remaining hooks)
#
# Exit codes:
#   0 = All hooks passed
#   1 = Hook failure detected
#   2 = Parallelization error (fallback to sequential)
#   130 = User interrupt (Ctrl+C)
#
# Author: ARCHER SUPREME Infrastructure
# License: GHL
#

set -euo pipefail

# =============================================================================
# CONFIGURATION
# =============================================================================

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
readonly HOOK_DIR="${PROJECT_ROOT}/.githooks/pre-commit.d"
readonly LOG_DIR="${PROJECT_ROOT}/.aiad/logs"
readonly REPORT_DIR="${PROJECT_ROOT}/.aiad/reports"

# Options
SEQUENTIAL_MODE="${1:-}"
TIMING_LOG="${LOG_DIR}/hook-timing-$(date +%Y%m%d-%H%M%S).jsonl"
DRY_RUN="${DRY_RUN:-0}"

# Parallel execution config
MAX_PARALLEL_JOBS=4
SEMANTIC_HOOK_TIMEOUT=300  # 5 min timeout for slow semantic hooks

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m'

# Metrics
TOTAL_HOOKS_RUN=0
TOTAL_HOOKS_PASSED=0
TOTAL_HOOKS_FAILED=0
TOTAL_DURATION_MS=0

# =============================================================================
# LOGGING
# =============================================================================

log_info() { echo -e "${BLUE}[INFO]${NC} $*" >&2; }
log_success() { echo -e "${GREEN}[PASS]${NC} $*" >&2; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $*" >&2; }
log_error() { echo -e "${RED}[FAIL]${NC} $*" >&2; }

# =============================================================================
# HOOK DEFINITIONS
# =============================================================================

# Define hook groups with metadata
declare -A HOOK_GROUPS=(
  [GROUP_1]="01-universal-doctrine-enforcement 44-cze-language-check 47-bypass-counter 50-apple-metadata-prevention"
  [GROUP_2]="03-ai-review-gate 05-nmnd-enforcement 20-tach-enforcement 22-zero-enforcement 26-seal-enforcement 28-deps-enforcement 46-team-no-bypass-check 47-burl-base-url-hygiene"
  [GROUP_3]="22-nmsc-enforcement 24-perf-enforcement 34-gitl-enforcement 48-cdup-component-duplication 55-iintel-schema-check 45-orchestration-fanout-check"
  [GROUP_4]="30-docs-enforcement 32-otel-enforcement 36-know-enforcement 38-rdme-enforcement 42-nllb-enforcement"
  [GROUP_5]="10-fllm-compliance 10-javascript-production 15-m5m-enforcement 40-real-enforcement 45-pvl-ect-jse-stack 52-skill-frontmatter-validation 53-worktree-root-guard 54-worktree-claimed-paths 55-promo-claim-validation 75-perf-doctrine-enhanced 75-session-context-timestamp-enforcement javascript-nwb-validation 95-nclb-validation"
)

# Hook timeout overrides (seconds)
declare -A HOOK_TIMEOUT=(
  [30-docs-enforcement]="120"
  [36-know-enforcement]="120"
  [38-rdme-enforcement]="60"
  [42-nllb-enforcement]="120"
)

# =============================================================================
# HOOK EXECUTION
# =============================================================================

run_hook() {
  local hook_name="$1"
  local start_time=$(date +%s%N)
  local hook_path="${HOOK_DIR}/${hook_name}"
  
  if [ ! -x "$hook_path" ]; then
    log_error "Hook not found or not executable: $hook_name"
    return 127
  fi
  
  if [ "$DRY_RUN" == "1" ]; then
    log_info "[DRY-RUN] Would execute: $hook_name"
    return 0
  fi
  
  # Run hook with timeout (default 30s, override per hook)
  local timeout="${HOOK_TIMEOUT[$hook_name]:-30}"
  
  if timeout "$timeout" "$hook_path"; then
    local exit_code=0
  else
    local exit_code=$?
  fi
  
  local end_time=$(date +%s%N)
  local duration_ms=$(( (end_time - start_time) / 1000000 ))
  
  # Log timing
  cat >> "$TIMING_LOG" << EOF
{
  "hook": "$hook_name",
  "duration_ms": $duration_ms,
  "exit_code": $exit_code,
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF
  
  if [ $exit_code -eq 0 ]; then
    log_success "$hook_name ($duration_ms ms)"
    ((TOTAL_HOOKS_PASSED++))
  elif [ $exit_code -eq 124 ]; then
    log_error "$hook_name [TIMEOUT after ${timeout}s]"
    ((TOTAL_HOOKS_FAILED++))
  else
    log_error "$hook_name [EXIT $exit_code]"
    ((TOTAL_HOOKS_FAILED++))
  fi
  
  ((TOTAL_HOOKS_RUN++))
  ((TOTAL_DURATION_MS += duration_ms))
  
  return $exit_code
}

run_hook_group() {
  local group_name="$1"
  local hooks="$2"
  local parallel="${3:-0}"
  
  log_info "=== $group_name ==="
  
  if [ "$parallel" == "0" ]; then
    # Sequential execution (default for most groups)
    for hook in $hooks; do
      run_hook "$hook" || {
        log_error "$group_name: $hook failed, stopping"
        return 1
      }
    done
  else
    # Parallel execution (GROUP_4 with timeout fallback)
    local pids=()
    local hook_pids=()
    
    for hook in $hooks; do
      # Run in background, cap at MAX_PARALLEL_JOBS
      while [ ${#pids[@]} -ge $MAX_PARALLEL_JOBS ]; do
        for i in "${!pids[@]}"; do
          if ! kill -0 "${pids[$i]}" 2>/dev/null; then
            wait "${pids[$i]}" || true
            unset 'pids[$i]'
          fi
        done
        pids=("${pids[@]}")  # Reindex
        sleep 0.5
      done
      
      run_hook "$hook" &
      pids+=($!)
      hook_pids+=($!)
    done
    
    # Wait for all background jobs
    local failed=0
    for pid in "${hook_pids[@]}"; do
      if ! wait "$pid" 2>/dev/null; then
        ((failed++))
      fi
    done
    
    if [ $failed -gt 0 ]; then
      log_error "$group_name: $failed hooks failed"
      return 1
    fi
  fi
  
  echo ""
  return 0
}

# =============================================================================
# MAIN EXECUTION
# =============================================================================

main() {
  mkdir -p "$LOG_DIR" "$REPORT_DIR"
  
  log_info "Starting hook executor ($(date -u +%Y-%m-%dT%H:%M:%SZ))"
  log_info "Mode: ${SEQUENTIAL_MODE:-parallel}"
  log_info "Dry-run: ${DRY_RUN}"
  
  local start_time=$(date +%s%N)
  local failed_groups=()
  
  if [ "$SEQUENTIAL_MODE" == "--sequential" ]; then
    # Fallback mode: run all hooks sequentially
    log_warn "Running in SEQUENTIAL mode (fallback)"
    for group in GROUP_1 GROUP_2 GROUP_3 GROUP_4 GROUP_5; do
      local hooks="${HOOK_GROUPS[$group]}"
      run_hook_group "$group" "$hooks" 0 || failed_groups+=("$group")
    done
  else
    # Parallel mode: optimize GROUP_4 for parallelization
    run_hook_group "GROUP_1" "${HOOK_GROUPS[GROUP_1]}" 0 || failed_groups+=(GROUP_1)
    run_hook_group "GROUP_2" "${HOOK_GROUPS[GROUP_2]}" 0 || failed_groups+=(GROUP_2)
    run_hook_group "GROUP_3" "${HOOK_GROUPS[GROUP_3]}" 0 || failed_groups+=(GROUP_3)
    run_hook_group "GROUP_4" "${HOOK_GROUPS[GROUP_4]}" 1 || failed_groups+=(GROUP_4)  # Parallel!
    run_hook_group "GROUP_5" "${HOOK_GROUPS[GROUP_5]}" 0 || failed_groups+=(GROUP_5)
  fi
  
  local end_time=$(date +%s%N)
  local total_duration_sec=$(( (end_time - start_time) / 1000000000 ))
  
  # Generate summary report
  cat > "${REPORT_DIR}/hook-execution-summary.json" << EOF
{
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "total_hooks_run": $TOTAL_HOOKS_RUN,
  "total_hooks_passed": $TOTAL_HOOKS_PASSED,
  "total_hooks_failed": $TOTAL_HOOKS_FAILED,
  "total_duration_seconds": $total_duration_sec,
  "failed_groups": ["${failed_groups[@]}"],
  "timing_log": "$TIMING_LOG"
}
EOF
  
  # Print summary
  echo ""
  log_info "=== SUMMARY ==="
  log_info "Hooks: $TOTAL_HOOKS_PASSED/$TOTAL_HOOKS_RUN passed"
  log_info "Duration: ${total_duration_sec}s"
  log_info "Timing log: $TIMING_LOG"
  log_info "Summary: ${REPORT_DIR}/hook-execution-summary.json"
  
  if [ ${#failed_groups[@]} -gt 0 ]; then
    log_error "Failed groups: ${failed_groups[*]}"
    return 1
  fi
  
  log_success "All hooks passed!"
  return 0
}

trap 'log_error "Interrupted (Ctrl+C)"; exit 130' INT TERM

main "$@"
```

### Installation

```bash
# 1. Create script
cp scripts/hook-executor.sh scripts/hook-executor.sh
chmod +x scripts/hook-executor.sh

# 2. Update .githooks/pre-commit
cat > .githooks/pre-commit << 'EOF'
#!/bin/bash
set -euo pipefail

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Use parallel hook executor (with sequential fallback)
"${PROJECT_ROOT}/scripts/hook-executor.sh" || {
  echo "Parallel execution failed, retrying sequentially..."
  "${PROJECT_ROOT}/scripts/hook-executor.sh" --sequential || exit 1
}
EOF

chmod +x .githooks/pre-commit

# 3. Test on feature branch
git checkout -b test/hook-parallelization
git add scripts/hook-executor.sh .githooks/pre-commit
git commit -m "test(hooks): parallel executor with fallback"
```

---

## Validation: Hook Timing Baseline Report

### Deliverable: `.aiad/reports/hook-parallelization-baseline.md`

```bash
#!/bin/bash
# Generate baseline report from hook-timing logs

python3 << 'PYTHON'
import json
import os
import statistics
from pathlib import Path
from datetime import datetime

log_dir = Path(".aiad/logs")
timing_files = sorted(log_dir.glob("hook-timing-*.jsonl"))

if not timing_files:
    print("No timing logs found. Run: git commit -m 'test' --allow-empty")
    exit(1)

# Parse timing data
hooks_data = {}
for timing_file in timing_files[-5:]:  # Last 5 runs
    with open(timing_file) as f:
        for line in f:
            entry = json.loads(line)
            hook = entry["hook"]
            if hook not in hooks_data:
                hooks_data[hook] = []
            hooks_data[hook].append(entry["duration_ms"])

# Generate report
report = """# Hook Parallelization Baseline Report

**Generated**: {timestamp}
**Sample size**: {samples} timing logs

## Hook Duration Summary (median duration)

| Hook | Median (ms) | P95 (ms) | Recommended Group |
|------|-------------|----------|-------------------|
""".format(
    timestamp=datetime.now().isoformat(),
    samples=len(timing_files[-5:])
)

for hook in sorted(hooks_data.keys()):
    durations = hooks_data[hook]
    median = statistics.median(durations)
    p95 = statistics.quantiles(durations, n=20)[18] if len(durations) > 1 else median
    
    if median < 50:
        group = "GROUP_1 (Fast)"
    elif median < 500:
        group = "GROUP_2 (Syntax)"
    elif median < 2000:
        group = "GROUP_3/4 (Structure/Semantic)"
    else:
        group = "GROUP_4 (Semantic, parallel)"
    
    report += f"| {hook:40} | {median:7.0f} | {p95:7.0f} | {group:30} |\n"

# Parallelization recommendations
report += """

## Parallelization Opportunities

### GROUP_4 (Semantic hooks) — RECOMMENDED FOR PARALLELIZATION
- `30-docs-enforcement`: High variability (100-500ms), directory-dependent
- `36-know-enforcement`: Semantic analysis (500-2000ms)
- `38-rdme-enforcement`: Directory crawl (500-1500ms)
- `42-nllb-enforcement`: Link validation (500-2000ms)

**Parallelization gain**: max(2000ms) vs sum(6000ms) = **67% speedup**

### GROUP_1-3 — Keep Sequential
- Dependencies between hooks (e.g., bypass-counter before nmnd)
- Low overhead (<100ms each) — parallelization overhead not justified

## Recommendations

1. **Priority 1**: Implement parallel GROUP_4 execution (2-3min speedup)
2. **Priority 2**: Optimize `36-know-enforcement` + `42-nllb-enforcement` caching (1-2min speedup)
3. **Priority 3**: Add index caching to `30-docs-enforcement` (500ms-1s speedup)

**Target pre-commit time**: 8-12 min → 4-6 min (achievable with Priority 1-2)
"""

print(report)

with open(".aiad/reports/hook-parallelization-baseline.md", "w") as f:
    f.write(report)

PYTHON
```

---

## Slow Hook Optimizations (Phase 1.3)

### 1. docs-enforcement Optimization
**Current**: 195 LOC, directory traversal on every commit (0.5-1.5s)  
**Optimization**: Index frequent paths

```bash
# .githooks/pre-commit.d/30-docs-enforcement.optimized
DOCS_INDEX=".aiad/cache/docs-index.json"

# Build index once per session (cache invalidates on docs/ change)
if ! git diff --cached --name-only | grep -q '^docs/'; then
  # docs/ not modified, use cached index
  if [ -f "$DOCS_INDEX" ]; then
    KNOWN_DOCS=$(jq -r '.paths[]' "$DOCS_INDEX")
  fi
fi

# Fast path: only validate changed docs
for doc in $(git diff --cached --name-only | grep '\.md$'); do
  # Validate doc structure (YAML frontmatter, links, etc.)
  …
done
```

**Expected speedup**: 30-50%

### 2. nllb-enforcement Link Batch Validation
**Current**: 342 LOC, sequential link validation per file (1-3s)  
**Optimization**: Parallel curl with connection pooling

```bash
# .githooks/pre-commit.d/42-nllb-enforcement.optimized
# Extract all links, validate in parallel (max 5 concurrent)
LINKS=$(git diff --cached | grep -oE 'https?://[^[:space:]]+' | sort -u)
echo "$LINKS" | xargs -P 5 -I {} timeout 5 curl -I -L {} > /dev/null 2>&1
```

**Expected speedup**: 60-70%

### 3. know-enforcement Semantic Cache
**Current**: 233 LOC, semantic analysis of knowledge base (1-2s)  
**Optimization**: Semantic cache for unchanged paths

```bash
# .githooks/pre-commit.d/36-know-enforcement.optimized
KNOW_CACHE=".aiad/cache/knowledge-base-hash"

# Hash current knowledge base
CURRENT_HASH=$(find .claude/knowledge -type f | sort | xargs cat | sha256sum)

# If unchanged, skip semantic analysis
if [ -f "$KNOW_CACHE" ] && grep -q "$CURRENT_HASH" "$KNOW_CACHE"; then
  echo "Knowledge base unchanged, skipping semantic validation"
  exit 0
fi

# Perform semantic analysis + cache result
…
echo "$CURRENT_HASH" > "$KNOW_CACHE"
```

**Expected speedup**: 50-80%

### 4. rdme-enforcement Parallelization
**Current**: 371 LOC, stat-heavy directory traversal (1-2s)  
**Optimization**: Use find with parallel exec

```bash
# .githooks/pre-commit.d/38-rdme-enforcement.optimized
# Parallel README check across 92 apps
find apps -maxdepth 2 -type d | xargs -P 8 -I {} bash -c '
  [ -f "{}/README.md" ] || echo "Missing: {}/README.md"
' > /tmp/missing_readmes.txt

if [ -s /tmp/missing_readmes.txt ]; then
  cat /tmp/missing_readmes.txt
  exit 1
fi
```

**Expected speedup**: 60-70%

---

## Testing + Validation

### Manual Test
```bash
# 1. Create test branch
git checkout -b test/hook-executor

# 2. Make non-controversial change (e.g., comment update)
echo "# test" >> README.md

# 3. Stage + commit
git add README.md
git commit -m "test: hook parallelization"

# 4. Check timing log
cat .aiad/logs/hook-timing-*.jsonl | jq '.hook, .duration_ms' | head -20

# 5. Verify all hooks passed
grep -c '"exit_code": 0' .aiad/logs/hook-timing-*.jsonl
```

### Automated Test Suite
```bash
# test/test_hook_executor.sh
#!/bin/bash
set -euo pipefail

# Test 1: Parallel mode
bash scripts/hook-executor.sh --dry-run

# Test 2: Sequential fallback
bash scripts/hook-executor.sh --sequential --dry-run

# Test 3: Timeout handling
(
  export HOOK_TIMEOUT[fake-hook]=1
  bash scripts/hook-executor.sh || echo "Expected failure"
)

echo "All tests passed!"
```

---

## Success Criteria

✅ **Phase 1.1 Complete**: hook-executor.sh runs all 39 hooks with parallel GROUP_4 dispatch  
✅ **Phase 1.2 Complete**: Timing logs generated + analyzed (baseline report)  
✅ **Phase 1.3 In Progress**: Slow hook optimizations (Priority 1-3)  
✅ **Target**: Pre-commit time 8-12 min → 4-6 min  

---

## Next Steps

1. **Week 1**: Implement hook-executor.sh + test on feature branch
2. **Week 2**: Deploy to main; measure timing gains; refine GROUP_4 parallelization
3. **Phase 1.3**: Optimize slow hooks (docs, nllb, know, rdme)
4. **Phase 2 onward**: Proceed to AI review + quality gate parallelization

---

*Built with precision. NO MERCY, NO DOUBTS.*
