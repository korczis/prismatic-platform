# prismatic_dev/lib/mix/tasks

> CLI entry points of the substrate.

- `dev.validate.ex` — `mix dev.validate <fast|standard|merge|full>` — the one
  canonical validation CLI (`--plan`, `--explain`, `--base SHA`, `--format json`,
  `--context`, `--skip-tests`, `--fail-fast`, `--only`)
- `dev.env.ex` — `mix dev.env` — worktree env as `KEY=value` lines (`--export`,
  `--format json`, `--cwd PATH`); derived from git + registry, never from inherited env
- `dev.fingerprint.ex` — `mix dev.fingerprint` — versioned build fingerprint table
  (`--explain` lists the compile-config closure, `--format json`, `--env`, `--cwd`)
- `dev.cache.ex` — `mix dev.cache <lookup|publish|restore|verify|gc|doctor>` — the
  content-addressed artifact store CLI (`--kind`, `--key`, `--src`, `--dest`,
  `--execute`, `--format json`)
- `dev.bench.ex` — `mix dev.bench <scenario|all|list|summary> [--repeat N] [--dry-run] [--format json|table]` — turnaround benchmark runner

All tasks run from `apps/prismatic_dev` and never compile other umbrella apps.

Parent: [`../../README.md`](../../README.md)
