# RJ-004 — "Flaky test, retry"

**ID**: RJ-004
**Synthetic** (drawn from anti-patterns seen in CI history)
**Severity**: unspecified
**Type**: bug
**Pattern**: fix
**Quality score**: 18 / 100
**Verdict**: rejected

---

## Description

Test is flaky. Just retry.

---

## Why this is rejected

* **Encourages doctrine bypass**: "just retry" violates TEAM (no bypass)
* **No root cause**: flakiness is a symptom, not a bug
* **No test named**: which test? which app?
* **No reproduction**: how often does it fail?
* **No evidence**: stack trace, timing, race condition hypothesis — none

## Failures

* Promotes "retry until green" anti-pattern → erodes test-suite trust
* Bypasses TACH (every flaky test masks a real concurrency / timing issue)
* No regression test (cannot guarantee non-recurrence without root cause)

## Remediation steps

1. Name the test (file:line + test name)
2. Capture failure rate from CI history
3. Capture full stack trace
4. Hypothesize root cause (race, timing, ETS ordering, async-receive)
5. Add `async: false` or deterministic ordering if applicable
6. Add specific assertion timing instead of `Process.sleep`
7. Document non-recurrence guarantee
8. NEVER use `@tag :flaky` — fix instead

## What score would be after remediation

Estimated 75-85 (acceptable/gold) with proper root-cause analysis,
deterministic fix, and regression test added.
