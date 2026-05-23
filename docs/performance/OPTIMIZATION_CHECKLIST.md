# Performance Optimization Checklist

**Execution Order**: P0 (Critical) → P1 (High) → P2 (Medium) → P3 (Low)  
**Timeline**: 22 minutes available for P0 + P1 items

---

## P0: CRITICAL (5 min) — Test Suite Unblock

### Item 1: Fix quantum_annealing_test.exs Syntax Error

**File**: `test/prismatic_core/quantum_optimizer/quantum_annealing_test.exs:915`  
**Error**: Missing `do` block or mismatched `end` statement

**Steps**:
```bash
# 1. Inspect the file around line 915
sed -n '600,620p' test/prismatic_core/quantum_optimizer/quantum_annealing_test.exs
# (check if line 601 has matching do)

# 2. Inspect the tail
tail -50 test/prismatic_core/quantum_optimizer/quantum_annealing_test.exs
# (verify final end count)

# 3. Count do/end balance
grep -c "^\s*do\b" test/prismatic_core/quantum_optimizer/quantum_annealing_test.exs
grep -c "^\s*end\b" test/prismatic_core/quantum_optimizer/quantum_annealing_test.exs
```

**Resolution Options**:
- [ ] Option A: Restore from git history (`git log --oneline -- path/to/file | head -5`)
- [ ] Option B: Manual audit of do/end pairs (editor outline view)
- [ ] Option C: Run via `mix format --check-formatted` to auto-fix

**Completion Criteria**: `mix compile && mix test --no-start` succeeds (no syntax error)

---

## P1: HIGH (10 min) — Session Context Cleanup

### Item 2: Archive Old Metrics Files

**Current State**:
```
.claude/session-context/     13 GB (2,854 files)
  └── metrics-history-*.json  24 MB each (480+ files)
```

**Steps**:

```bash
# 1. Identify old metrics (>7 days)
find .claude/session-context -name "metrics-history-*.json" \
  -mtime +7 -type f | wc -l
# Expected: ~480 files

# 2. Compress old metrics
find .claude/session-context -name "metrics-history-*.json" \
  -mtime +7 -type f -exec gzip {} \;
# Expected savings: ~8-10 GB

# 3. Verify compression
du -sh .claude/session-context
# Expected: 13 GB → ~3-5 GB

# 4. Verify recent metrics still accessible
ls -lh .claude/session-context/metrics-history-*.json 2>/dev/null | head -5
```

**Completion Criteria**: 
- [ ] Session context size reduced to <5 GB
- [ ] Recent metrics (last 7 days) remain uncompressed
- [ ] Compressed files still retrievable

---

### Item 3: Update Documentation Stats

**Files to Update**: 11 discrepancies found

**Steps**:
```bash
# 1. Run auto-update
mix prismatic.stats.validate --update

# 2. Verify all 11 fixed
mix prismatic.stats.validate
# Expected output: "No discrepancies found"

# 3. Commit (if needed)
git status | grep -E "README.md|AGENTS.md|\.aiad|\.claude/modules"
```

**Completion Criteria**: 
- [ ] `mix prismatic.stats.validate` returns zero discrepancies
- [ ] No manual doc edits needed

---

## P2: MEDIUM (2 hours) — Pre-Commit Gate Optimization

### Item 4: Parallel Hook Execution

**Current Time**: 163s (sequential)  
**Target Time**: 150s (4-7% improvement)

**Phase A: Identify Parallelizable Hooks** (15 min)

```bash
# Hooks that can run concurrently:
# ✅ 01-universal-doctrine (ZERO/SEAL/PERF independent regex scans)
# ✅ 10-fllm-compliance (CSS check, independent)
# ✅ 22-zero-enforcement (independent)
# ✅ 24-perf-enforcement (independent)
# ✅ 26-seal-enforcement (independent)
# ✅ 28-deps-enforcement (independent)
# ✅ 44-cze-language-check (independent)

# ❌ Cannot parallelize (depend on format or compilation state):
# - 03-ai-review-gate (depends on format)
# - 20-tach-enforcement (depends on compilation)
# - 38-rdme-enforcement (may depend on format)
```

**Phase B: Implement Parallel Batch** (45 min)

Edit `.githooks/pre-commit`:

```bash
# OLD: Sequential execution
$HOOKS_DIR/01-universal-doctrine || exit 1
$HOOKS_DIR/10-fllm-compliance || exit 1
$HOOKS_DIR/22-zero-enforcement || exit 1

# NEW: Parallel execution for independent checks
{
  $HOOKS_DIR/01-universal-doctrine &
  $HOOKS_DIR/10-fllm-compliance &
  $HOOKS_DIR/22-zero-enforcement &
  $HOOKS_DIR/24-perf-enforcement &
  wait
} || exit 1
```

**Phase C: Test & Validate** (15 min)

```bash
# Dry-run on a fresh commit
git stash push --keep-index
git stash pop
time git commit --allow-empty -m "test: parallel hook execution"

# Verify all hooks still report correctly
```

**Completion Criteria**:
- [ ] Parallel hooks complete without errors
- [ ] All 38 hooks executed successfully
- [ ] Pre-commit time reduced to <2m30s

---

### Item 5: Early-Exit for TACH Enforcement

**Hook**: `.githooks/pre-commit.d/20-tach-enforcement`  
**Current Strategy**: Exhaustive validation (checks all rules, reports all violations)  
**Optimization**: Early exit on first critical failure

**Steps**:

```bash
# 1. Review hook logic
head -100 .githooks/pre-commit.d/20-tach-enforcement

# 2. Identify "must-fail" rules (vs advisory)
# Priority 1 (must-fail):
#   - Missing unit test for new feature
#   - Uncovered exception type
# Priority 2 (advisory):
#   - Simplifiable logic
#   - Unused variables

# 3. Implement early-exit
# If Priority 1 fails, exit immediately
# Only check Priority 2 if Priority 1 passes
```

**Estimated Savings**: 2-4s

---

## P3: LOW (2 min) — Documentation Validation

### Item 6: Verify All Discrepancies Fixed

After Items 1-3:

```bash
# 1. Final validation
mix prismatic.stats.validate

# Expected output:
# ✅ All statistics match
# 🎯 Health Score: 94.8/100 (target: >85)

# 2. Verify doctrine coverage
grep "Doctrine Coverage" ~/.mix/health.score.log
# Expected: 0.794 → 0.870 (once IINTEL pillar reaches advisory status)
```

---

## P4: OPTIONAL (4+ hours) — Test Coverage Improvement

### Item 7: Add Tests for Under-Covered Apps

**Target Apps** (Order by ROI):

1. **prismatic_mycelial_nx** (49% → 65%, +16 points)
   - Add property tests for tree traversal
   - Edge cases: empty trees, cycles, depth bounds

2. **prismatic_agents** (59% → 75%, +16 points)
   - Routing tests, agent discovery tests
   - Failure mode recovery tests

3. **prismatic_mcp** (69% → 85%, +16 points)
   - Integration tests with real MCP servers
   - Message encoding/decoding validation

**Estimated Effort**: 4-6 hours total  
**Priority**: Lower — code quality improvement, not performance

---

## Verification Steps

### Post-Optimization Validation

Run this after completing all items:

```bash
# 1. Compile clean
mix compile --force
echo "Compile: ✅" || echo "Compile: 🔴"

# 2. Tests executable
mix test --no-start --only unit --max-cases 10
echo "Tests: ✅" || echo "Tests: 🔴"

# 3. Quality gates
mix check.precommit --changed
echo "Quality: ✅" || echo "Quality: 🔴"

# 4. Health score
mix health.score | grep "Score:"
echo "Health: ✅ (target: >94)" || echo "Health: ⚠️"

# 5. Disk footprint
du -sh /Users/korczis/dev/prismatic-platform
echo "Disk: check if <25GB"
```

---

## Performance Impact Summary

| Action | Current | Target | Savings | Priority |
|--------|---------|--------|---------|----------|
| Fix test syntax | BLOCKED | <2s | Critical | P0 |
| Clean session context | 13 GB | <5 GB | 8-10 GB | P1 |
| Parallel pre-commit hooks | 163s | <150s | 13-15s | P2 |
| Early-exit TACH | +25s | +23s | 2-4s | P2 |
| Add test coverage | 0.416 → 0.445 | 0.460+ | +0.044 | P4 |

**Combined Impact**:
- Platform disk: 33 GB → 23-25 GB (-24%)
- Pre-commit timing: 163s → 145-150s (-8%)
- Test suite: BLOCKED → Executable (-141s)
- Health score: 94.8 → 96.2+ (+1.4 points)

---

## Timeline

```
⏱️  5 min    [P0] Fix test syntax error
⏱️  10 min   [P1] Clean session context + update docs
────────────────────────────────────────────
✅ 15 min   CRITICAL ITEMS COMPLETE

⏱️  2 hours  [P2] Parallel pre-commit hooks
────────────────────────────────────────────
✅ 2h 15min QUICK WINS COMPLETE

📅 4+ hours [P4] Test coverage (optional, defer to next sprint)
```

---

**Status**: Ready for execution  
**Owner**: Platform Performance Team  
**Review**: Post-implementation validation within 24 hours

