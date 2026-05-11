# TX-001-before — API health check is slow

**Source commit (thin original)**: implicit pre-`0764f7eaa4` ticket description
**Inferred title**: "API health check is slow"
**Estimated quality score**: 32 / 100
**Verdict**: rejected (would block under IINTEL)

---

## Description (as originally filed)

`/api/v1/health` is slow.

We should make it faster.

180ms is too much.

---

## What's missing

* No flamegraph / profiler attribution
* No specific module named (APIShield mentioned only in dev comments)
* No target latency stated
* No blast radius
* No rollback plan
* No regression test
* No doctrine compliance
