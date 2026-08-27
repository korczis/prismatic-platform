---
name: env-check
description: Validate the local development environment - required services, Elixir/Node dependency versions, git hooks, and config files. Use before starting work in a fresh clone/worktree or when `mix`/`just` commands fail mysteriously.
argument-hint: [--services | --deps | --hooks | --full | --fix]
---

# /env-check — Development Environment Validation

Validates development-environment readiness: services, dependency versions, git hooks,
and config files. Distinct from `health`, which covers running staging/production
systems, not the local machine.

## Core operations

```bash
just health          # dev environment health check: CPU/RAM/disk, Elixir/Node versions,
                      # service reachability, DB connectivity
just doctor           # deeper check: deps.get, mix compile --return-errors, services, DB
```

### Service checks

| Service | Check command | Required |
|---------|---------------|----------|
| PostgreSQL | `pg_isready` | Yes |
| Meilisearch | `curl localhost:7700/health` | Optional |
| Ollama | `curl localhost:11434/api/tags` | Optional (local LLM) |
| Zola | `zola --version` | For `sites/promo` |
| Node.js | `node --version` | For TailwindCSS/esbuild |

There is no Redis dependency in this project — caching goes ETS -> DETS ->
Mnesia/Memento -> Cachex, all in-process; nothing external to check here.

### Dependency checks

```bash
elixir --version        # expect 1.19+
erl -version             # expect OTP 27+

mix deps.get
mix deps.compile

cd sites/promo && npm install   # promo site only
```

### Database bootstrap

```bash
mix ecto.create || true
mix ecto.migrate
```

(See the `db-ops` skill for migration/backup detail beyond a bootstrap check.)

### Git hook validation

```bash
git config core.hooksPath      # should print .githooks
ls -la .githooks/pre-commit.d/  # ~39 pre-commit checks currently installed
```

Checks `.githooks/` for the required hooks: `pre-commit` (quality gates, compilation,
formatting), `commit-msg` (conventional commit format), `pre-push` (tests, hook-bypass
detection).

### Configuration validation

| Config | Location | Check |
|--------|----------|-------|
| Mix config | `config/config.exs` | Syntax valid |
| Dev config | `config/dev.exs` | DB credentials |
| Test config | `config/test.exs` | Test DB exists |
| Runtime | `config/runtime.exs` | Required env vars set |
| Fly.io | `fly.toml`, `fly.staging.toml`, `fly.production.toml` | Valid TOML |

### Environment variables

```bash
# GitLab integration
GITLAB_TOKEN=glpat-xxx
GITLAB_PROJECT_ID=korczis/prismatic-platform

# Local LLM (optional)
ANTHROPIC_AUTH_TOKEN=ollama
ANTHROPIC_BASE_URL=http://localhost:11434
```

## Key paths

- Git hooks: `.githooks/pre-commit.d/` (~39 scripts)
- Config: `config/*.exs`
- Fly configs: `fly.toml`, `fly.staging.toml`, `fly.production.toml`
- Docker: `Dockerfile`, `.dockerignore`
- CI/CD: `.gitlab-ci.yml`

## Rules

- Run `just health` first — it's fast and catches most fresh-clone problems.
- Escalate to `just doctor` only if `just health` passes but `mix compile` or tests
  still fail unexplainably.
- Never silently install missing services — report what's missing and let the user decide.
