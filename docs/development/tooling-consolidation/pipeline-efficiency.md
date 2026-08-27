# Pipeline Efficiency — Before/After (EPIC 5 §9)


## Semantic duplication eliminated (structural, measured in code)

| Metric | Before | After |
|---|---|---|
| Validation vocabularies | 5 (mix aliases, quality-*.sh, wt test, local-gitlab-ci, YAML) | **1** (Profiles registry) |
| `mix format` per commit+push | ≤4× | 1× per profile run |
| Forced full recompiles per commit+push | ≥2× (231 s each) | 0 below FULL; 1× in FULL |
| Doctrine executions per commit+push | 3× | 1× (supersedes-dedup) |
| truth.validate per push | 3× | 1× |
| Local FAST feedback | 231 s floor | **23.5 s measured** (~10×) |
| Worktree cold start | 254 s compile (per MIX_ENV) | **3.3 s seed restore** (APFS clone, ~75×) |
| Changed-file mechanisms | 6 families / 5 diff-filters | 1 (ACMR, NUL-safe) |
| Repo-root mechanisms (target) | 6 / ~300 sites | 1 (EPIC 6 sweep pending) |

## GitLab job surface (from the resolved include audit)

- **Before**: ~26-27 blocking MR jobs; quality:unified/comprehensive run
  `.gitlab-ci/scripts/quality-unified.sh` (a third command set vs local);
  doctrine aggregate advisory due to >30 min runtime; duplicated deps+ecto
  setup ≥6× across templates; junit reports mislabeled to JSON in 3 jobs;
  supply-chain MR rules dead (wrong variable name).
- **After (staged)**: quality:unified → `mix dev.validate standard --ci`;
  quality:comprehensive → `mix dev.validate full --ci --skip-tests`
  (test partitioning stays in test.yml — infrastructure boundary);
  latent defects fixed (variable name, junit labels); local runner and
  local CI delegate to the same graph (`cmd_quick/quality/test/full`).
- **Not collapsed** (legitimate boundaries): security template jobs
  (isolated images), warmup artifact producers, pages/deploy (secrets,
  environments), shellcheck (pinned non-Elixir image), partitioned tests.

## Critical path

Before: warmup:build → quality jobs (each re-verifying deps) → tests.
After: unchanged stage graph, but quality jobs stop re-running each other's
steps (supersedes-dedup inside one graph run); measured wall numbers TBD on
the first reduced-YAML pipeline.
