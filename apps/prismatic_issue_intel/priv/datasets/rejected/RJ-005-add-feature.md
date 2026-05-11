# RJ-005 — "Add feature"

**ID**: RJ-005
**Synthetic** (illustrative)
**Severity**: P2
**Type**: feature
**Pattern**: feat
**Quality score**: 30 / 100
**Verdict**: rejected

---

## Description

Add new feature for users to manage things better.

Should be implemented soon.

---

## Why this is rejected

* No feature named
* No user research
* No acceptance criteria
* No mockups / ADR
* "things better" — meaningless
* "soon" violates M5M
* No `non_goals` — scope creep guaranteed
* No `change_surface` estimate

## Failures

* Generic enough to map to any feature ever shipped
* No traceability to user feedback, support ticket, sales conversation
* No ADR for architectural shift
* Lacks AI-agent execution readiness — agent has no idea where to start

## Remediation steps

1. Name the feature (e.g. "Per-user OSINT investigation bookmark list")
2. Link source (user feedback / sales / support / metrics gap)
3. Define acceptance criteria (Given/When/Then)
4. Add mockups or LiveView wireframe
5. Link or author ADR for architectural decisions
6. Enumerate explicit non-goals
7. Estimate change surface (files, domains, review complexity)
8. Add doctrine compliance plan (SEAL, FLLM, ZERO)
9. Define test plan

## What score would be after remediation

Estimated 75-88 (acceptable). To reach gold: linked-context graph with
related ADRs, similar past features as `similar_patterns_in`, blast
radius across umbrella apps.
