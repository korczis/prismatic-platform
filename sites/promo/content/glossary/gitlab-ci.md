+++
title = "GitLab CI/CD"
weight = 68
[extra]
category = "architecture"
description = "Continuous integration and deployment pipeline for automated quality enforcement"
related_terms = ["quality-gates", "pre-commit-hooks", "session-discipline", "docker", "fly-io", "release", "clean-run"]
+++

## Definition and Overview

GitLab CI/CD is a continuous integration and continuous deployment platform integrated into GitLab that automates the testing, quality enforcement, and deployment of software through declarative pipeline configurations defined in `.gitlab-ci.yml`. Pipelines consist of stages (sequential groups of jobs), jobs (individual task executions), and runners (compute resources executing jobs). GitLab CI/CD provides built-in artifact management, caching, environment management, review apps, and deployment tracking, making it a comprehensive platform for automating the entire software delivery lifecycle from code commit to production deployment.

GitLab CI/CD distinguishes itself from standalone CI tools (Jenkins, CircleCI, GitHub Actions) through its tight integration with GitLab's version control, merge request workflow, issue tracking, and project management features. A single platform handles code hosting, code review, CI/CD execution, artifact storage, container registry, and deployment management. This integration eliminates the configuration complexity and synchronization challenges that arise when using separate tools for each function.

The pipeline is defined as code in `.gitlab-ci.yml`, stored in the repository root and versioned alongside the application code it validates. This approach ensures that pipeline configuration evolves with the codebase, enabling GitOps workflows where every aspect of the delivery process is tracked, reviewed, and auditable through git history.

## Technical Deep Dive

### Pipeline Architecture

A GitLab CI pipeline is a directed acyclic graph (DAG) of stages and jobs:

```
Pipeline
├── Stage: compile
│     └── Job: compile (mix compile --warnings-as-errors --force)
├── Stage: analyze
│     ├── Job: credo (mix credo --strict)
│     └── Job: dialyzer (mix dialyzer)
├── Stage: test
│     └── Job: test (mix test --cover)
├── Stage: quality
│     └── Job: quality_gates (mix quality.gates)
└── Stage: deploy
      ├── Job: staging (fly deploy --app prismatic-staging)
      └── Job: production (fly deploy --app prismatic-prod)
```

Jobs within a stage run in parallel; stages run sequentially. A stage begins only after all jobs in the previous stage succeed. This ensures that expensive operations (testing, deployment) only run against code that has passed cheaper checks (compilation, linting).

### YAML Configuration Patterns

GitLab CI YAML has specific constraints that affect configuration design:

| Pattern | Status | Rationale |
|---------|--------|-----------|
| `- command` | Required | Standard command syntax |
| `- 'cmd; cmd'` | Required | Multi-command in single line |
| `- \|` (literal block) | Forbidden | Exceeds nesting limit in complex configs |
| `- >-` (folded block) | Forbidden | Same nesting constraint |
| `<< EOF` (heredoc) | Forbidden | Not supported in YAML block context |
| Script files | Required for complex logic | `scripts/*.sh` extraction |

The 10-level nesting limit is a GitLab-specific constraint that rejects configurations with deeper YAML structure. Complex logic must be extracted to shell scripts:

```yaml
# CORRECT: Simple commands in YAML, complex logic in scripts
stages:
  - compile
  - test
  - deploy

compile:
  stage: compile
  script:
    - mix deps.get
    - mix compile --warnings-as-errors --force
  cache:
    key: "${CI_COMMIT_REF_SLUG}-deps"
    paths:
      - deps/
      - _build/

test:
  stage: test
  script:
    - mix test --cover
  artifacts:
    reports:
      coverage_report:
        coverage_format: cobertura
        path: cover/cobertura.xml

deploy_staging:
  stage: deploy
  script:
    - scripts/deploy-staging.sh
  only:
    - main
  environment:
    name: staging
    url: https://prismatic-staging.fly.dev
```

### Variables and Secrets

GitLab CI provides variable management for secrets and configuration:

```yaml
variables:
  MIX_ENV: test
  POSTGRES_DB: prismatic_test
  POSTGRES_USER: postgres

# Protected variables (set in GitLab UI, not in YAML)
# GITLAB_TOKEN: glpat-xxx (protected, masked)
# FLY_API_TOKEN: xxx (protected, masked)
# DATABASE_URL: xxx (protected, masked)
```

Protected variables are only available to protected branches and tags, preventing secret exposure in merge request pipelines from untrusted contributors.

### Caching Strategy

Effective caching is critical for Elixir CI pipelines due to the compilation time of large umbrella projects:

```yaml
# Global cache configuration
cache:
  key:
    files:
      - mix.lock
  paths:
    - deps/
    - _build/
    - priv/plts/

# Job-specific cache for Dialyzer PLTs
dialyzer:
  stage: analyze
  cache:
    key: "dialyzer-${CI_COMMIT_REF_SLUG}"
    paths:
      - priv/plts/dialyzer.plt
  script:
    - mix dialyzer
```

Using `mix.lock` as the cache key ensures that caches are invalidated when dependencies change, preventing stale dependency artifacts from causing mysterious build failures.

### Runner Configuration

GitLab runners execute pipeline jobs. The Prismatic Platform uses Docker-based runners:

| Runner Type | Use Case | Characteristics |
|-------------|----------|----------------|
| **Docker executor** | Standard CI jobs | Isolated container per job, reproducible |
| **Shell executor** | Deployment jobs | Direct host access for fly CLI, docker push |
| **Docker-in-Docker** | Container builds | Nested Docker for building release images |

## Architecture and Implementation

### Multi-Environment Deployment

```
┌─────────────────┐     ┌─────────────────┐     ┌─────────────────┐
│    Developer     │     │    Staging       │     │   Production    │
│   Workstation    │     │                 │     │                 │
│                  │     │ prismatic-      │     │ prismatic.      │
│ Pre-commit hooks │────>│ staging.fly.dev │────>│ fly.dev         │
│ Local validation │     │                 │     │                 │
└─────────────────┘     │ Auto-deploy     │     │ Manual trigger  │
        |                │ from main       │     │ after staging   │
        v                └─────────────────┘     └─────────────────┘
┌─────────────────┐
│   GitLab CI     │
│                 │
│ Full pipeline   │
│ on every commit │
└─────────────────┘
```

### Pipeline Implementation

```elixir
defmodule PrismaticCI.PipelineMonitor do
  @moduledoc """
  Monitors GitLab CI pipeline status and triggers quality enforcement.
  """

  @gitlab_api "https://gitlab.com/api/v4"

  @spec check_pipeline_status(String.t(), integer()) :: {:ok, map()} | {:error, term()}
  def check_pipeline_status(project_id, pipeline_id) do
    url = "#{@gitlab_api}/projects/#{project_id}/pipelines/#{pipeline_id}"

    with {:ok, response} <- HTTPClient.get(url, auth_headers()),
         {:ok, data} <- Jason.decode(response.body) do
      {:ok, %{
        status: data["status"],
        duration: data["duration"],
        created_at: data["created_at"],
        stages: data["stages"]
      }}
    end
  end

  @spec get_failed_jobs(String.t(), integer()) :: {:ok, list(map())}
  def get_failed_jobs(project_id, pipeline_id) do
    url = "#{@gitlab_api}/projects/#{project_id}/pipelines/#{pipeline_id}/jobs"

    with {:ok, response} <- HTTPClient.get(url, auth_headers()),
         {:ok, jobs} <- Jason.decode(response.body) do
      failed = Enum.filter(jobs, &(&1["status"] == "failed"))
      {:ok, Enum.map(failed, fn job ->
        %{name: job["name"], stage: job["stage"], failure_reason: job["failure_reason"]}
      end)}
    end
  end
end
```

## Usage in Prismatic Platform

The Prismatic Platform uses GitLab CI as its primary CI/CD platform, enforcing quality across 89 umbrella applications with every commit.

### Pipeline Stages

| Stage | Jobs | Duration | Purpose |
|-------|------|----------|---------|
| **compile** | `mix compile --warnings-as-errors` | 60-120s | Zero-warning compilation |
| **analyze** | `mix credo --strict`, `mix dialyzer` | 120-300s | Static analysis (parallel) |
| **test** | `mix test --cover` | 60-180s | Full test suite with coverage |
| **quality** | `mix quality.gates` | 30-60s | 13-domain quality validation |
| **deploy** | `fly deploy` | 60-180s | Staging/production deployment |

### Milestone Tracking

The platform manages 20 milestones with 102+ issues through GitLab's project management:

| Milestone | Priority | Status | Key Deliverables |
|-----------|----------|--------|------------------|
| MVP Prismatic Perimeter | P0 | Complete | Security ratings, compliance |
| SPARKLINE Contract Lock | P0 | Complete | Canonicalization, contracts |
| Vision Analysis | P1 | Active | Safety-critical vision core |
| Czech Registry Autocrawler | P1 | Active | 3NL OSINT adapters |
| AI Drift MVP | P2 | Active | HR decision monitoring |

### Session Discipline Integration

GitLab CI integration is mandatory for session discipline:

```elixir
# Every session MUST:
# 1. Create GitLab issue for work items
# 2. Commit and push continuously
# 3. Ensure all CI pipelines pass
# 4. Update issues with progress

defmodule PrismaticSession.GitLabTracker do
  @moduledoc """
  Tracks session work through GitLab issues and pipeline monitoring.
  """

  @spec create_session_issue(String.t(), String.t()) :: {:ok, integer()} | {:error, term()}
  def create_session_issue(title, description) do
    PrismaticCI.GitLabAPI.create_issue(%{
      title: title,
      description: description,
      labels: ["session-work", "automated"]
    })
  end

  @spec verify_pipeline_passing() :: :ok | {:error, :pipeline_failed}
  def verify_pipeline_passing do
    case PrismaticCI.PipelineMonitor.latest_status() do
      {:ok, %{status: "success"}} -> :ok
      {:ok, %{status: status}} -> {:error, {:pipeline_status, status}}
      error -> error
    end
  end
end
```

## Best Practices

**Extract complex logic to scripts.** Keep `.gitlab-ci.yml` simple with short command lists. Move multi-step processes, conditional logic, and error handling into scripts under `scripts/`. This avoids YAML nesting limits and makes logic testable independently.

**Cache aggressively with smart keys.** Use `mix.lock` hash as cache key for dependency caches, and branch-specific keys for build caches. This ensures caches invalidate on dependency changes while remaining stable for repeated pushes to the same branch.

**Use staged deployment.** Always deploy to staging first, validate, then deploy to production. Configure production deployment as a manual trigger requiring explicit approval after staging verification.

**Parallelize independent jobs.** Run Credo and Dialyzer in parallel within the analyze stage rather than sequentially. This reduces total pipeline duration by running independent checks concurrently.

**Monitor pipeline metrics.** Track pipeline duration trends, failure rates, and flaky job frequency. A gradually slowing pipeline indicates accumulating technical debt in tests or dependencies.

## Common Pitfalls

**YAML nesting beyond 10 levels.** GitLab silently rejects configurations exceeding the nesting limit. Complex nested conditions and includes can hit this limit. Flatten configuration with includes and extract logic to scripts.

**Committing secrets in CI YAML.** Never place API keys, tokens, or credentials in `.gitlab-ci.yml`. Use GitLab CI variables (Settings > CI/CD > Variables) with protected and masked flags.

**Ignoring CI cache invalidation.** Stale caches cause false successes (passing with old dependencies) or mysterious failures. Ensure cache keys change when dependencies change, and periodically clear caches to verify clean builds.

**Missing artifact configuration.** Without artifact declarations, test results, coverage reports, and build outputs are lost after job completion. Configure artifacts for anything needed by downstream jobs or developers.

**Not restricting deployment to protected branches.** Deployment jobs should run only from protected branches (typically `main`). Without this restriction, any branch push could trigger an unintended deployment.

## Related Concepts

- [Quality Gates](@/glossary/quality-gates.md) -- Enforcement pipeline executed within CI on every commit
- [Continuous Integration](@/glossary/continuous-integration.md) -- Development practice that GitLab CI implements
- [GitOps](@/glossary/gitops.md) -- Operational framework using git-driven CI/CD pipelines
- [Pre-Commit Hooks](@/glossary/pre-commit-hooks.md) -- Local enforcement complementing server-side CI checks
- [Clean Run](@/glossary/clean-run.md) -- Zero-warning compilation standard enforced in CI pipeline
- [Credo](@/glossary/credo.md) -- Static analysis tool running in the CI analyze stage
- [Dialyzer](@/glossary/dialyzer.md) -- Type analysis tool running in the CI analyze stage

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Umbrella applications validated by the CI pipeline

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)