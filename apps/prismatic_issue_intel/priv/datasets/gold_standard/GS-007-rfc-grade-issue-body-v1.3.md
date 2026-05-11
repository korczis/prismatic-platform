# GS-007 — RFC-grade issue body v1.3.0 with linked-context graph

> 🇨🇿 **Manažerské shrnutí**: GITL doktrína v1.3.0 zavádí RFC-grade body se 22+ sekcemi, scoring matricí a linked-context grafem. Snapshot suite (43 assertions) zajišťuje stabilitu rendereru.

**ID**: GS-007
**Source commits**: `5055aa1788` + `b67351688b` + `e02655006e` (GITL v1.3.0 triad)
**Severity**: P1
**Type**: feature
**Pattern**: feat
**Quality score**: 90 / 100
**Verdict**: gold

---

## Description

### What

Bump `scripts/gitl-create-issue.sh` from v1.2.0 (rich-body) to v1.3.0
(RFC-grade body). The new body contains 22+ canonical sections:
problem → blast-radius → runtime-state → recovery → non-goals →
autonomous-execution → linked-context (ADR/doc/commit/test/incident)
→ doctrine-compliance → score-self-report.

Render-stability locked by snapshot test suite with 43 assertions.

### Why

Pre-v1.3.0 issues were thin even when "rich-body" claimed to be
comprehensive. AI consumers (Claude, Codex) lacked: rollback playbook,
runtime-state quadrants, autonomous-execution flags, doctrine compliance
state. This information asymmetry caused agents to either over-ask
clarifying questions or proceed with incomplete context.

### Current behavior

* `scripts/gitl-create-issue.sh` emits RFC-grade body
* 43 snapshot assertions guarantee body stability across renders
* IINTEL pillar (#23) tracks per-issue quality score
* Backward-compatible: v1.2.0 issues still render via `--legacy`

---

## Affected modules

| Module | File | Confidence |
|--------|------|-----------|
| `scripts/gitl-create-issue.sh` | `scripts/gitl-create-issue.sh:1` | high |
| Snapshot test suite | `test/gitl/snapshot/rfc_body_test.exs` | high |
| GITL doctrine v1.3.0 doc | `.aiad/policies/gitl-integration.policy.md` | high |
| User reference (bilingual) | `docs/gitl/issue-generation-user-reference.md` | high |

## Blast radius

* **Affected systems**: GitLab issue creation, GitHub mirror, AI consumer pipelines, scoring dashboards
* **Worst case**: Snapshot drift breaks CI for unrelated PRs (mitigated: snapshot suite gates GITL changes only)
* **Transitive count**: ~50 (each app that creates GitLab issues)
* **External impact**: enhanced
* **Data at risk**: none

## Runtime state

| Scenario | Expected | Risk |
|----------|----------|------|
| Cold startup | Bash script — no state | low |
| Hot reload | Snapshot tests re-run on script change | low |
| Missing config | `GITLAB_PROJECT_ID` required | medium |
| Partial outage | GitLab API down → script retries 3x | low |

## Recovery playbook

```bash
# If RFC-grade body breaks downstream parsers:
git revert 5055aa1788  # GITL v1.3.0 → v1.2.0 fallback
# Snapshot suite resets:
git checkout HEAD~3 -- test/gitl/snapshot/
mix test test/gitl/snapshot/
```

* **Estimated recovery**: 5 min
* **Manual intervention**: false

## Explicit non-goals

* Migrate existing issues to RFC-grade body (separate effort)
* Cross-platform GitHub native support (GitLab-first)
* Auto-score historical issues (Phase 4+ in Issue Intel pipeline)

## Autonomous execution

* `safe_for_autonomous_implementation`: true
* `requires_human_review`: true
* `requires_production_validation`: false
* `requires_migration_supervision`: false

## Linked context

* **ADR**: ADR-0150 — GITL v1.3.0 RFC-grade body
* **Snapshot test**: `test/gitl/snapshot/rfc_body_test.exs`
* **Doc**: `docs/gitl/issue-generation-user-reference.md`
* **Policy**: `.aiad/policies/gitl-integration.policy.md`
* **Memory**: implicit (5055aa1788, b67351688b, e02655006e)

## Doctrine compliance

* GITL: compliant (defines its own standard)
* IINTEL: compliant (advisory mode)
* DOCS: compliant (full user reference)
* CZE: compliant (bilingual doc)
* TACH: compliant (43 snapshot assertions)

---

## Quality score breakdown

| Dimension | Score | Notes |
|-----------|------:|-------|
| specificity | 10 | 22+ sections + 43 assertions enumerated |
| evidence_density | 9 | Snapshot count + section count |
| architecture_awareness | 9 | Bash boundary + Elixir snapshot harness |
| operational_awareness | 8 | GITLAB_PROJECT_ID + retry policy |
| implementation_precision | 9 | 4 files / 3 commits itemized |
| rollback_clarity | 8 | Revert + snapshot reset |
| runtime_intelligence | 7 | Stateless script — limited matrix |
| traceability_richness | 10 | ADR + snapshot + doc + policy |
| linked_context_density | 10 | 5 cross-links |
| ai_agent_execution_readiness | 10 | Self-documenting standard |
| **Total (weighted)** | **90** | gold |
