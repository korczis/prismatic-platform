# Operator & Team Runbook

**Version**: 1.0.0  
**Classification**: STANDARD OPERATING PROCEDURES (SOP)  
**Doctrine**: GITL v1.4.0 · NMND · ZERO · PERF · SCTX

---

## 1. Daily Execution Routine (5-Minute Standup)

1. **Check Status**: Run `just pm-status` to inspect active WIP and priority triage.
2. **Open Flow Board**: Navigate to [Board 01 · Flow](https://gitlab.com/korczis/prismatic-platform/-/boards/11571379).
3. **Review Blockers & Aging**:
   - Check if any issue in `status/in-progress` has been open $> 5$ days.
   - Check if any issue in `status/review` has an open MR without reviews.
4. **Pull Next Ready Item**:
   - Pull from `status/todo` filtered by `priority/P0` or `priority/P1`.
   - Create worktree: `just wt-new <agent> <slug>`.
   - Claim paths: `just wt-claim <paths>`.
   - Update label to `status/in-progress`.

---

## 2. Weekly Sprint & Milestone Planning

1. **Review Milestone Burn**: Run `just pm-metrics` to inspect throughput and milestone burn velocity.
2. **Audit Ready Buffer**:
   - Ensure `status/todo` contains 15–30 refined, RFC-grade issues (score $\ge 90$).
   - If buffer $< 15$, generate new issues using `just gitl-create-issue`.
3. **Resolve Critical Path Blockers**:
   - Review [Board 04 · Blockers & Risks](https://gitlab.com/korczis/prismatic-platform/-/boards/11571382).
   - Ensure all P0 release blockers are assigned and active.
4. **Enforce Scope Discipline**:
   - Measure Scope Churn. If emergent work $> 15\%$, defer low-priority P3 items to `[REL-08] v1.1.0-backlog`.

---

## 3. Configuration Management & Drift Recovery

### 3.1 Inspecting Configuration Drift
```bash
just pm-drift
```
- If output reports `CLEAN (0 drift)`, GitLab perfectly matches the declarative specification.
- If output reports `DRIFT DETECTED`, run `just pm-plan` to inspect the delta.

### 3.2 Applying Configuration Updates
When modifying `config/gitlab/project-management/*.yml`:
```bash
# 1. Preview changes
just pm-plan

# 2. Apply idempotently
just pm-apply

# 3. Verify zero drift
just pm-drift
```

### 3.3 Adding a New Label or Board
1. Add the definition to `config/gitlab/project-management/boards.yml` or `labels.yml`.
2. Run `python3 -c "import json, scripts.gitlab_pm_reconciler as r; ..."` or edit companion `.json`.
3. Run `just pm-apply`.
4. Run `just pm-test` to verify test suite assertions pass.
