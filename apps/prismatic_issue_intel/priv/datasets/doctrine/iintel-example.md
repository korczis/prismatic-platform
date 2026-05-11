# Doctrine: IINTEL — Issue Intelligence Schema violation + remediation

> 🇨🇿 **Manažerské shrnutí**: Issue se score < 60 by neměl být akceptován pod IINTEL pilířem. Remediation: enrich pomocí gold-standard šablon (GS-001..GS-007) nebo mix `issue_intel.create` task.

**Pillar**: IINTEL (Issue Intelligence Schema, #23)
**Severity**: medium (advisory until Phase 3.F + 2 months → blocking)
**Status**: violation + remediation
**Policy**: `.aiad/policies/iintel-issue-intelligence-schema.policy.md`

---

## Violation

An issue is opened with title "Fix login bug" and 3 lines of body. The
`PrismaticIssueIntel.Scorer` returns:

* `total: 38` (rejected tier, threshold 60)
* `dimensions.specificity: 3`
* `dimensions.evidence_density: 2`
* `dimensions.runtime_intelligence: 0`

## Evidence

* `mix issue_intel.score <id>` returns score 38, verdict :rejected
* No `blast_radius`, `runtime_state`, `recovery_playbook` sections
* No linked context (ADR, test, doc, related commits)

## Remediation

1. Run `mix issue_intel.create --title "<better title>" --from-issue <id>`
   to bootstrap a properly-formed issue from the thin original
2. Add the 4 missing canonical sections:
   * Description.what + Description.why + Description.current_behavior
   * BlastRadius
   * RuntimeState (4-quadrant matrix)
   * RecoveryPlaybook
3. Link 3+ context artifacts (ADR / test / doc / commit / telemetry)
4. Run `mix issue_intel.score <id>` — target >= 75 (acceptable)
5. Aim for >= 90 (gold) if work is non-trivial

## Validation

```bash
mix issue_intel.score <id>
mix issue_intel.validate <id>  # full validator suite
mix issue_intel.create --help  # for bootstrap CLI
```

## Why this matters

Thin issues create AI-agent friction (over-asking clarifying questions),
encourage scope creep (vague targets), and erode platform-wide knowledge
graph quality. IINTEL pillar measures + enforces.

## Severity rationale

* **medium (advisory)** during Phase 3.E-F adoption window
* **blocking** from Phase 3.F + 2 months (planned 2026-07-10)
* **escalates to high** if pattern persists across multiple issues from same author
