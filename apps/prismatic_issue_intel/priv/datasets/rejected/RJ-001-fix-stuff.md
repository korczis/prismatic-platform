# RJ-001 — "fix stuff"

> 🇨🇿 **Manažerské shrnutí**: Klasický příklad nesmyslného issue. Bez kontextu, bez akceptačních kritérií, bez modulů — anti-pattern.

**ID**: RJ-001
**Synthetic** (illustrative)
**Severity**: unspecified
**Type**: unspecified
**Pattern**: unclear (likely fix)
**Quality score**: 14 / 100
**Verdict**: rejected

---

## Description

fix stuff that's broken

---

## Why this is rejected

* **specificity (1/10)**: Title is meaningless ("stuff")
* **evidence_density (0/10)**: No reproduction, no metrics, no logs
* **architecture_awareness (0/10)**: No affected modules
* **operational_awareness (0/10)**: No runtime state, no env mention
* **implementation_precision (0/10)**: Nothing to implement
* **rollback_clarity (0/10)**: Nothing to revert
* **runtime_intelligence (0/10)**: Empty
* **traceability_richness (0/10)**: No links
* **linked_context_density (0/10)**: Zero cross-references
* **ai_agent_execution_readiness (1/10)**: AI cannot proceed without clarifying questions

## Remediation steps

1. Add concrete title: e.g. "Fix authorization bypass when header contains null byte"
2. Add description with `what` + `why` + `current_behavior` triplet
3. Identify affected modules with file:line
4. Add reproduction command
5. Specify acceptance criteria
6. Link to incident / telemetry event / related PR
7. Declare blast radius
8. Specify rollback steps

## What score would be after remediation

Estimated 60-75 (acceptable→draft tier) with the 8 remediation steps applied.
Reaching gold (>= 90) requires adding: runtime-state matrix, doctrine
compliance, autonomous-execution flags, ADR linkage.
