# prismatic_dev/lib/prismatic_dev

> Domain modules of the substrate.

- `validation.ex` — `Prismatic.Dev.Validation`, public API of the canonical graph
- `env.ex` — `Prismatic.Dev.Env`, worktree environment resolution derived from git +
  the worktree registry (EPIC 2; owner of the `wt env` layout and port hashing)
- `fingerprint.ex` — `Prismatic.Dev.Fingerprint`, versioned build fingerprint
  (toolchain, dependencies, compile-config closure, project, source tree)
- `cache.ex` — `Prismatic.Dev.Cache`, facade of the content-addressed build cache (EPIC 3)
- [`cache/`](cache/README.md) — store, manifest, checksum, lock, materialize, result cache, GC, doctor
- `bench.ex` — `Prismatic.Dev.Bench`, benchmark harness facade (EPIC 7)
- [`bench/`](bench/README.md) — record, observer, fixture, context, scenarios, store
- [`validation/`](validation/README.md) — graph internals (nodes, profiles, scope, executor)

Parent: [`../README.md`](../README.md)
