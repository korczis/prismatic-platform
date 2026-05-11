# RJ-002 — "TODO: refactor that thing"

**ID**: RJ-002
**Synthetic** (illustrative)
**Severity**: P3
**Type**: refactor
**Pattern**: refactor
**Quality score**: 22 / 100
**Verdict**: rejected

---

## Description

TODO: refactor that thing in the OSINT pipeline

it's getting messy

we should clean it up sometime

---

## Why this is rejected

* **specificity (2/10)**: "that thing" / "messy" — no concrete target
* **evidence_density (1/10)**: "getting messy" is feeling, not measurement
* **architecture_awareness (3/10)**: Vaguely references OSINT pipeline (192 modules)
* **operational_awareness (1/10)**: No runtime impact assessment
* **implementation_precision (1/10)**: "sometime" is not a milestone
* **rollback_clarity (0/10)**: No proposed change → no rollback
* **runtime_intelligence (1/10)**: No state matrix
* **traceability_richness (2/10)**: No ADR / no related commits
* **linked_context_density (0/10)**: No cross-references
* **ai_agent_execution_readiness (2/10)**: Vague enough that any change satisfies it

## Failures

* Uses TODO as title → suggests this should be a code comment, not an issue
* "messy" is subjective — no LOC / cyclomatic-complexity / module-coupling number
* "sometime" violates M5M (Max 5 Minutes — actionable now)
* References pipeline without naming any of its 192 modules

## Remediation steps

1. Replace "TODO" with concrete refactor goal
2. Measure mess: cyclomatic complexity, LOC, coupling
3. Name specific OSINT modules (e.g. `Prismatic.OSINT.AdapterRegistry`)
4. Define refactor success criteria (e.g. "reduce coupling from 18 → < 10")
5. Add `change_surface` estimate (files affected, review complexity)
6. Link to ADR if architectural shift
7. Add regression test plan (refactor without behavior change)

## What score would be after remediation

Estimated 65-72 (draft tier). To reach gold: add doctrine compliance for
NWB (no rollback path needed since refactor preserves behavior),
explicit non-goals, and AI-agent autonomous-execution flags.
