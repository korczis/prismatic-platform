---
name: env-check
description: Environment validation - check services, dependencies, hooks, configs, and dev environment health
argument-hint: [--services] [--deps] [--hooks] [--full] [--fix]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: infrastructure
---

## Environment Validation for Prismatic Platform

Validates development environment readiness: services, dependencies, hooks, configs.

## Core Operations

### Full Environment Check
```bash
# Complete environment validation
/env-check --full

# Check only services
/env-check --services

# Check only dependencies
/env-check --deps

# Check only git hooks
/env-check --hooks

# Auto-fix issues
/env-check --fix
```

### Service Checks

| Service | Check Command | Required |
|---------|--------------|----------|
| **PostgreSQL** | `pg_isready` | Yes |
| **Redis** | `redis-cli ping` | Optional |
| **Meilisearch** | `curl localhost:7700/health` | Optional |
| **Ollama** | `curl localhost:11434/api/tags` | Optional |
| **Zola** | `zola --version` | For promo site |
| **Node.js** | `node --version` | For TailwindCSS |

### Dependency Checks

```bash
# Elixir/Erlang versions
elixir --version    # Expected: 1.19+
erl -version        # Expected: OTP 27+

# Mix dependencies
mix deps.get
mix deps.compile

# Node dependencies (for promo site)
cd sites/promo && npm install
```

### Git Hook Validation

Checks `.githooks/` directory for required hooks:
- `pre-commit` - Quality gates, compilation, formatting
- `commit-msg` - Conventional commit format
- `pre-push` - Test execution, hook bypass detection

```bash
# Verify hooks are installed
git config core.hooksPath .githooks

# List hook files
ls -la .githooks/
```

### Configuration Validation

| Config | Location | Check |
|--------|----------|-------|
| **Mix config** | `config/config.exs` | Syntax valid |
| **Dev config** | `config/dev.exs` | DB credentials |
| **Test config** | `config/test.exs` | Test DB exists |
| **Runtime** | `config/runtime.exs` | Env vars set |
| **Fly.io** | `fly.toml` | Valid TOML |

### Environment Variables

```bash
# Required for GitLab integration
GITLAB_TOKEN=glpat-xxx
GITLAB_PROJECT_ID=korczis/prismatic-platform

# Optional for Ollama
ANTHROPIC_AUTH_TOKEN=ollama
ANTHROPIC_BASE_URL=http://localhost:11434
```

## Key Paths

- **Git hooks**: `.githooks/` (60+ hook files)
- **Config**: `config/*.exs`
- **Fly config**: `fly.toml`
- **Docker**: `Dockerfile`, `.dockerignore`
- **CI/CD**: `.gitlab-ci.yml`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
