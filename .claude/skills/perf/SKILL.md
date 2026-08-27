---
name: perf
description: Profiling, optimization patterns, and the PERF doctrine gate (page <250ms, render <100ms, LiveView mount <150ms, events <50ms). Load for latency/throughput/memory work or before touching a LiveView render path.
argument-hint: [profile | gate | optimize] [COMPONENT]
allowed-tools: Agent, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: performance-engineering
---

<command-name>perf</command-name>

# /perf — Profiling, Optimization & the PERF Gate

Replaces `perf-profile`, `perf-gate`, `optimize`. Parse the first argument:

- `/perf profile [COMPONENT]` → measure and find the bottleneck
- `/perf gate` → run the PERF doctrine checks (static, pre-commit-style)
- `/perf optimize [COMPONENT]` → apply a known fix pattern for a diagnosed bottleneck

---

## Mode: PROFILE

Pick the tool by what you suspect:

**CPU** — `:fprof`/`:eprof`/`:cprof` (stdlib, no deps):
```elixir
:fprof.trace([:start]); YourModule.fn(); :fprof.trace([:stop])
:fprof.profile(); :fprof.analyse(dest: 'fprof_analysis.txt')
```
Or via just: `just profile server` (runs `mix profile.eprof` against app boot) or `just profile tests` (runs `mix profile.cprof` over the test suite).

**Memory** — `:recon` (declared dep):
```elixir
:recon.proc_count(:memory, 10)              # top 10 processes by memory
:recon.info(pid, [:memory, :message_queue_len, :heap_size])
```

**Database** — `Repo.explain/2` on the suspect query; look for missing indexes, N+1 preload gaps, and full scans.

**Benchmarking** — Benchee (declared dep) for before/after comparison:
```elixir
Benchee.run(%{"before" => fn -> Mod.old() end, "after" => fn -> Mod.new() end},
  time: 10, memory_time: 2, warmup: 2)
```

Report: bottleneck function, % of total time, root cause, and the specific fix — not a generic "optimize this" note.

---

## Mode: GATE (PERF doctrine)

The PERF pillar is a **static grep gate**, not a live latency harness — it flags anti-patterns that tend to cause the slow paths below, not measured milliseconds:

```bash
just validate-perf                                    # standalone, prints violation count
mix check.doctrines --pillar perf --changed            # pre-commit scope
mix check.doctrines --pillar perf                       # full-repo scope
```

What it flags: unbounded `Repo.all(...)` without a `limit`, and the `Enum.count(x) == 0` / `Enum.count(x) > 0` emptiness anti-pattern (use `Enum.empty?/1` or a match on `[]` instead — `Enum.count/1` walks the whole enumerable).

Exemption markers (use sparingly, on the line itself): `PERF:UNBOUNDED_OK`, `PERF:EXEMPT`.

**Runtime SLA reference** (the numbers PERF is a proxy for — no automated harness enforces these in this repo today, verify manually with the profiling tools above):

| Path | Target |
|------|--------|
| Total page load | < 250ms |
| Server-side render | < 100ms |
| LiveView `mount/3` | < 150ms |
| LiveView `handle_event/3` | < 50ms |
| Health check endpoint | < 10ms |

---

## Mode: OPTIMIZE

Apply the fix that matches the diagnosed bottleneck — don't guess blind.

**N+1 queries** — replace per-row `Repo.all` in a loop with `preload:` or an explicit `join`:
```elixir
Repo.all(from u in User, preload: [:posts])   # 1-2 queries instead of 1+N
```

**Hot GenServer state** — move bulk data out of `state` into ETS; keep only metadata/pointers in the process:
```elixir
:ets.new(:cache, [:set, :protected, read_concurrency: true])
```

**Sequential list processing on large inputs** — `Stream` instead of `Enum` to avoid materializing every intermediate list; `Flow`/`Broadway` when the work is IO-bound and parallelizable across many items (declared deps — verify before assuming availability in a given app).

**Repeated `Repo.insert`** — batch with `Repo.insert_all/3` instead of one insert per record.

Always benchmark before/after with Benchee and add a regression test (`assert duration_ms < N`) so the fix cannot silently regress.

---

## Rules
- Profile before optimizing — never apply a "known fix pattern" without first identifying which bottleneck it addresses here.
- `/perf gate` is a fast static check; it does not replace measuring actual latency for a P0 SLA claim.
- Every optimization needs a before/after benchmark, not an estimated percentage.
