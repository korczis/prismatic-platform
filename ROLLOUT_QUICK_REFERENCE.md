# Hygiene Rollout - Quick Reference Guide

**Campaign**: Code Quality Improvement (Sleep + Atom Violations)
**Duration**: 8 weeks (15 batches)
**Status**: ✅ READY - Batch 1 can start Monday 2025-10-20

---

## TL;DR

- **303 violations** remaining (236 sleep, 67 atom)
- **15 batches** planned (8 sleep, 7 atom)
- **8 weeks** timeline (2-3 batches/week)
- **Quality score**: 73 → 95 target (+22 points)

---

## Quick Stats

```
Sleep Removal:  [--------------------]  0% (0/236)
Atom Policy:    [--------------------]  0% (0/67)
Overall:        [##########----------] 51% (319/622 fixed)
```

**Current**: Week 0 (Baseline)
**Next**: Week 1 - Batch 1 (Critical Path Sleep Removal, 15 modules)

---

## Documents

### Primary Tracking

| Document | Purpose | Update Frequency |
|----------|---------|------------------|
| [HYGIENE_ROLLUP.md](HYGIENE_ROLLUP.md) | Weekly metrics, progress bars, trends | Weekly (Monday) |
| [NEXT_ROLLOUT_PLAN.md](NEXT_ROLLOUT_PLAN.md) | Detailed batch plans, patterns, checklists | Per batch |
| [HygieneBaseline.json](HygieneBaseline.json) | Machine-readable metrics | Per batch (automated) |
| [ROLLOUT_QUARTERMASTER_REPORT.md](ROLLOUT_QUARTERMASTER_REPORT.md) | Campaign overview, readiness assessment | As needed |

### Supporting

| Document | Purpose |
|----------|---------|
| [PR_TITLE.md](PR_TITLE.md) | PR title template |
| [PR_NOTES.md](PR_NOTES.md) | PR description template |
| [CLAUDE.md](CLAUDE.md) | Static analysis enforcement policy |

---

## Batch Schedule

### Sleep Removal (8 Batches)

| Week | Batch | Name | Modules | Priority |
|------|-------|------|---------|----------|
| 1 | Batch 1 | Critical Path | 15 | 🔴 CRITICAL |
| 2 | Batch 2 | Storage Layer | 10 | 🟡 HIGH |
| 3 | Batch 3 | OSINT/Intelligence | 15 | 🟡 HIGH |
| 4 | Batch 4 | Web/LiveView | 10 | 🟢 MEDIUM |
| 5 | Batch 5 | Utilities | 12 | 🟢 MEDIUM |
| 6 | Batch 6 | Agents | 15 | 🟡 HIGH |
| 7 | Batch 7 | MCP/Coordination | 10 | 🟡 HIGH |
| 8 | Batch 8 | Final Cleanup | 10 | 🟢 LOW |

### Atom Policy (7 Batches, Parallel)

| Week | Batch | Name | Modules | Priority |
|------|-------|------|---------|----------|
| 2 | A1 | User Input | 5 | 🔴 CRITICAL |
| 3 | A2 | External API | 5 | 🟡 HIGH |
| 4 | A3 | Config | 5 | 🟢 MEDIUM |
| 5 | A4 | Parsers | 10 | 🟢 MEDIUM |
| 6 | A5 | Routing | 8 | 🟢 MEDIUM |
| 7 | A6 | Storage | 7 | 🟢 MEDIUM |
| 8 | A7 | Cleanup | 27 | 🟢 LOW |

---

## Migration Patterns (Sleep Removal)

### Pattern A: Retry Logic
```elixir
# BEFORE: Blocking retry
Process.sleep(1000)
retry_operation(fun, attempts - 1)

# AFTER: Non-blocking with backoff
backoff = calculate_backoff(attempt)
Process.send_after(self(), {:retry, fun, attempt + 1}, backoff)
```

### Pattern B: Polling
```elixir
# BEFORE: Blocking poll
Process.sleep(500)
poll_until_ready(resource_id)

# AFTER: Event-driven
Process.send_after(self(), {:poll, resource_id, attempt}, 500)
```

### Pattern C: Rate Limiting
```elixir
# BEFORE: Fixed delay
Process.sleep(100)

# AFTER: Circuit breaker / ExRated
ExRated.check_rate("api_calls", 60_000, 10)
```

### Pattern D: Test Mocks
```elixir
# BEFORE: Artificial delay
Process.sleep(100)

# AFTER: Remove (use assert_receive in tests)
# No sleep needed
```

---

## Migration Pattern (Atom Policy)

### Whitelist Validation
```elixir
# BEFORE: Unbounded atom creation (DANGEROUS)
String.to_atom(user_input)

# AFTER: Safe validation
@valid_types ~w(type_a type_b)a

def validate_type(input) do
  try do
    atom = String.to_existing_atom(input)
    if atom in @valid_types, do: {:ok, atom}, else: {:error, :invalid}
  rescue
    ArgumentError -> {:error, :unknown}
  end
end
```

---

## Go/No-Go Decision Gates

### ✅ GO (Proceed to Next Batch)
- All target violations removed
- Quality score ≥ previous week
- Test duration delta ≤ +5%
- Zero compilation warnings
- All tests passing

### ❌ NO-GO (Pause & Remediate)
- Quality score decreased >2 points
- Test duration increased >10%
- Production errors increased
- Unresolved critical bugs

---

## Commands

### Quality Checks
```bash
# Full quality gate suite
mix quality.gates

# Individual checks
mix quality.memory_safety      # String.to_atom
mix quality.timing_patterns    # Process.sleep
mix quality.guard_functions    # Guards
mix quality.todo_triage        # TODOs

# Hygiene scan
mix hygiene.scan
```

### Testing
```bash
# Full test suite
mix test

# With trace (duration)
mix test --trace

# Compilation
mix compile --warnings-as-errors --force
```

### Metrics Collection
```bash
# Baseline (before batch)
mix test --trace > /tmp/test_baseline.txt
mix quality.gates > /tmp/quality_baseline.json

# Validation (after batch)
mix test --trace > /tmp/test_after.txt
mix quality.gates > /tmp/quality_after.json

# Compare
diff /tmp/test_baseline.txt /tmp/test_after.txt
```

---

## Batch Execution Workflow

### Pre-Batch (Day 0)
1. Review batch plan in NEXT_ROLLOUT_PLAN.md
2. Capture baseline metrics
3. Confirm team capacity

### Execution (Days 1-5)
1. **Day 1**: Classify modules by pattern
2. **Day 2**: Migrate low-risk modules (Pattern D)
3. **Day 3**: Migrate medium-risk (Pattern C)
4. **Day 4**: Migrate medium-risk (Pattern A)
5. **Day 5**: Migrate high-risk (Pattern B) + remaining

### Post-Batch (Day 5-6)
1. Run full test suite
2. Capture post-batch metrics
3. Create PR with metrics
4. Update tracking documents
5. Go/no-go decision

### Weekly Rollup (Monday)
1. Update HYGIENE_ROLLUP.md
2. Generate progress visualization
3. Assess next batch readiness
4. Communicate status

---

## Rollback Procedure

### Immediate Rollback (Critical)
```bash
# Revert batch commit
git revert <batch-commit-sha>

# Deploy rollback
git push origin main

# Analyze failure
# Update batch plan
# Re-attempt after fix
```

### Partial Rollback (Performance)
```bash
# Revert specific modules
git revert --no-commit <batch-commit>
git reset HEAD <modules-to-keep>
git commit -m "Partial rollback: keep successful migrations"
```

---

## Key Metrics

### Per-Batch Targets

| Metric | Acceptable Range |
|--------|------------------|
| Quality Score | ≥ Previous week |
| Test Duration | Baseline - 10% to +5% |
| Compilation Time | Baseline - 5% to +2% |
| Active Timers | Baseline - 50% to +10% |
| Scheduler Latency | Baseline - 20% to +10% |

### Campaign Targets (Week 8)

| Metric | Current | Target | Delta |
|--------|---------|--------|-------|
| Sleep Violations | 236 | 0 | -100% |
| Atom Violations | 67 | 0 | -100% |
| Quality Score | 73 | 95 | +22 |
| Overall Hygiene | 51% | 100% | +49% |

---

## Next Steps (This Week)

### Monday 2025-10-20
- [ ] Batch 1 kickoff meeting
- [ ] Confirm team capacity (5 working days)
- [ ] Review 15 target modules

### Tuesday-Friday
- [ ] Execute Batch 1 (see daily breakdown above)
- [ ] Daily standup for progress tracking
- [ ] Capture metrics incrementally

### Friday EOD
- [ ] Create Batch 1 PR
- [ ] Run full validation suite
- [ ] Document metrics

### Monday 2025-10-27
- [ ] Week 1 rollup
- [ ] Update HYGIENE_ROLLUP.md
- [ ] Batch 2 planning
- [ ] Go/no-go decision for Batch 2

---

## Contact & Support

**Quartermaster**: Rollout Quartermaster Agent
**Campaign Status**: 🟢 ACTIVE - On Track
**Last Updated**: 2025-10-19
**Next Review**: 2025-10-26 (Week 1 completion)

---

## Quick Links

- **Tracking**: [HYGIENE_ROLLUP.md](HYGIENE_ROLLUP.md)
- **Plans**: [NEXT_ROLLOUT_PLAN.md](NEXT_ROLLOUT_PLAN.md)
- **Baseline**: [HygieneBaseline.json](HygieneBaseline.json)
- **Report**: [ROLLOUT_QUARTERMASTER_REPORT.md](ROLLOUT_QUARTERMASTER_REPORT.md)
- **Policy**: [CLAUDE.md](CLAUDE.md)

---

_Quick Reference v1.0 - 2025-10-19_
