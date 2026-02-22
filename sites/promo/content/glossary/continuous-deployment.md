+++
title = "Continuous Deployment"
weight = 18
[extra]
category = "quality"
subcategory = "deployment_automation"
difficulty = "advanced"
technology_type = "deployment_pipeline"
platform_component = "release_automation"
deployment_paradigm = "continuous"
automation_level = "full"
quality_assurance = "automated"
rollback_strategy = "automated"
pipeline_complexity = "high"
organizational_impact = "transformational"
risk_mitigation = "multi_layered"
prerequisite_concepts = ["continuous_integration", "automated_testing", "quality_gates", "infrastructure_as_code"]
use_cases = ["rapid_deployment", "risk_reduction", "fast_feedback", "quality_enforcement"]
benefits = ["reduced_lead_time", "lower_change_failure_rate", "faster_recovery", "increased_deployment_frequency"]
implementation_patterns = ["pipeline_as_code", "quality_gates", "automated_rollback", "monitoring_integration"]
quality_metrics = ["deployment_frequency", "lead_time", "change_failure_rate", "mean_time_to_recovery"]
integration_points = ["git", "ci_pipeline", "quality_gates", "monitoring", "infrastructure"]
related_disciplines = ["devops", "site_reliability_engineering", "quality_assurance", "software_architecture"]
organizational_requirements = "high_trust_automation"
description = "Automated release of validated code changes to production environments after CI passes"
related_terms = ["continuous-integration", "gitlab-ci", "fly-io", "feature-flag", "blue-green-deployment", "quality-gates", "automated-testing", "pipeline-as-code", "infrastructure-as-code", "monitoring"]
+++

## Definition and Overview

Continuous Deployment (CD) is the practice of automatically deploying code changes to production after they pass all automated quality checks in the CI pipeline. Every validated commit is a potential release, eliminating manual release processes and reducing the time from code change to production availability. CD requires high confidence in automated testing and quality enforcement to safely release without human gatekeeping.

Continuous Deployment represents the final stage of the deployment automation spectrum. While Continuous Integration ensures code is built and tested automatically, and Continuous Delivery ensures code is always in a deployable state, Continuous Deployment takes the additional step of automatically releasing every validated change to production. This eliminates the "last mile" of manual intervention that often becomes a bottleneck in software delivery.

The practice is grounded in the principle that smaller, more frequent deployments are inherently safer than large, infrequent releases. Each individual deployment carries less risk because it contains fewer changes, making it easier to identify the cause of any regression. Combined with automated rollback capabilities, CD creates a deployment cadence where the cost of a failed deployment is measured in minutes, not hours or days.

## Technical Deep Dive

### CD Pipeline Stages

A typical Continuous Deployment pipeline follows a linear progression from code change to production:

| Stage | Purpose | Blocking? | Duration |
|-------|---------|-----------|----------|
| Source Control | Trigger on commit/merge | Yes | Instant |
| Build | Compile code, resolve dependencies | Yes | 1-5 min |
| Unit Tests | Test individual components | Yes | 2-10 min |
| Integration Tests | Test component interactions | Yes | 5-15 min |
| Static Analysis | Lint, type check, security scan | Yes | 2-10 min |
| Staging Deploy | Deploy to staging environment | Yes | 2-5 min |
| Staging Validation | Smoke tests, health checks | Yes | 5-15 min |
| Production Deploy | Deploy to production | Yes | 2-5 min |
| Production Validation | Health checks, monitoring | Yes | 5-15 min |

### Deployment Frequency Spectrum

| Practice | Deployment Frequency | Human Gatekeeping |
|----------|---------------------|-------------------|
| Manual Deploy | Monthly to quarterly | Full manual process |
| Continuous Integration | Multiple times daily (build/test only) | Manual deploy decision |
| Continuous Delivery | Always deployable, manual trigger | Human approval required |
| Continuous Deployment | Every commit that passes CI | Fully automated |

### Prerequisites for CD

Continuous Deployment requires several foundational capabilities:

| Prerequisite | Purpose | Prismatic Implementation |
|-------------|---------|------------------------|
| Comprehensive test suite | Catch regressions automatically | 5,532 test files, 100% coverage target |
| Quality gates | Prevent quality degradation | 13 quality domains, zero-tolerance |
| Feature flags | Decouple deploy from release | Runtime feature toggles |
| Automated rollback | Recover from failed deployments | Fly.io automatic rollback |
| Infrastructure as code | Reproducible environments | Docker + fly.toml |
| Monitoring and alerting | Detect production issues quickly | Telemetry, Quality Floor Guardian |
| Database migration safety | Prevent data loss during deploys | Ecto migrations, expand-contract |

### Rollback Strategies

| Strategy | Speed | Data Risk | Complexity |
|----------|-------|-----------|------------|
| Revert deploy (previous version) | Fast (seconds) | Low | Low |
| Database rollback | Slow (minutes) | High | High |
| Feature flag toggle | Instant | None | Moderate |
| Blue-green switch | Instant | Low | Moderate |
| Forward fix | Variable | Low | Moderate |

## Architecture and Implementation

### GitLab CI/CD Pipeline Configuration

```yaml
# .gitlab-ci.yml - Prismatic Platform CD pipeline
stages:
  - build
  - test
  - quality
  - staging
  - production

build:
  stage: build
  script:
    - mix deps.get
    - mix compile --warnings-as-errors

test:
  stage: test
  script:
    - mix test --cover
  artifacts:
    reports:
      coverage_report:
        coverage_format: cobertura
        path: cover/cobertura.xml

quality:
  stage: quality
  script:
    - mix credo --strict
    - mix dialyzer
    - mix quality.gates

deploy_staging:
  stage: staging
  script:
    - flyctl deploy --app prismatic-staging
    - flyctl checks wait --app prismatic-staging
  environment:
    name: staging
    url: https://prismatic-staging.fly.dev

deploy_production:
  stage: production
  script:
    - flyctl deploy --app prismatic-prod
    - flyctl checks wait --app prismatic-prod
  environment:
    name: production
    url: https://prismatic-prod.fly.dev
  when: on_success
```

### Deployment Orchestration in Elixir

```elixir
defmodule PrismaticDeploy.Pipeline do
  @moduledoc """
  Orchestrates the continuous deployment pipeline stages.
  Each stage must pass before the next begins.
  """

  @stages [
    :compile,
    :test,
    :quality_gates,
    :staging_deploy,
    :staging_validate,
    :production_deploy,
    :production_validate
  ]

  @spec execute(map()) :: {:ok, map()} | {:error, atom(), term()}
  def execute(context) do
    Enum.reduce_while(@stages, {:ok, context}, fn stage, {:ok, ctx} ->
      case execute_stage(stage, ctx) do
        {:ok, updated_ctx} ->
          Logger.info("Stage #{stage}: PASSED")
          {:cont, {:ok, updated_ctx}}

        {:error, reason} ->
          Logger.error("Stage #{stage}: FAILED - #{inspect(reason)}")
          trigger_rollback(stage, ctx)
          {:halt, {:error, stage, reason}}
      end
    end)
  end

  defp execute_stage(:quality_gates, ctx) do
    results = for domain <- quality_domains() do
      {domain, check_domain(domain)}
    end

    failures = Enum.filter(results, fn {_, status} -> status != :pass end)

    case failures do
      [] -> {:ok, Map.put(ctx, :quality_results, results)}
      _ -> {:error, {:quality_gate_failures, failures}}
    end
  end

  defp execute_stage(:production_validate, ctx) do
    health_url = "#{ctx.production_url}/health"

    case HTTPoison.get(health_url, [], recv_timeout: 10_000) do
      {:ok, %{status_code: 200}} -> {:ok, ctx}
      {:ok, %{status_code: status}} -> {:error, {:health_check_failed, status}}
      {:error, reason} -> {:error, {:health_check_unreachable, reason}}
    end
  end
end
```

### Quality Gate Integration

```elixir
defmodule PrismaticDeploy.QualityGate do
  @moduledoc """
  Enforces quality gates as a blocking stage in the CD pipeline.
  All 13 quality domains must pass for deployment to proceed.
  """

  @quality_domains [
    :dialyzer, :credo, :compilation, :datetime_precision,
    :guard_functions, :impl_coverage, :memory_safety,
    :performance, :regression_prevention, :timing_patterns,
    :todo_management, :typespec_coverage, :unsafe_map_access
  ]

  @spec check_all() :: :pass | {:fail, [atom()]}
  def check_all do
    failures = Enum.filter(@quality_domains, fn domain ->
      check_domain(domain) != :pass
    end)

    case failures do
      [] -> :pass
      domains -> {:fail, domains}
    end
  end
end
```

### Automated Rollback

```elixir
defmodule PrismaticDeploy.Rollback do
  @moduledoc """
  Handles automated rollback when production deployments fail.
  """

  @spec rollback(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def rollback(app_name, context) do
    Logger.warning("Initiating rollback for #{app_name}")

    with {:ok, previous_version} <- get_previous_version(app_name),
         {:ok, _} <- deploy_version(app_name, previous_version),
         :ok <- validate_health(app_name) do
      Logger.info("Rollback to #{previous_version} successful")
      notify_team(:rollback_complete, app_name, context)
      {:ok, previous_version}
    else
      {:error, reason} ->
        Logger.error("Rollback failed: #{inspect(reason)}")
        escalate_to_on_call(app_name, reason)
        {:error, reason}
    end
  end
end
```

## Usage in Prismatic Platform

The Prismatic Platform implements continuous deployment through GitLab CI/CD pipelines deploying to Fly.io infrastructure.

### Pipeline Flow

```
Developer commits -> GitLab CI triggers
  |
  +-- Build: mix compile --warnings-as-errors (ZERO warnings)
  |
  +-- Test: mix test --cover (5,532 test files)
  |
  +-- Quality: 13 domains checked (0 violations)
  |     - Dialyzer, Credo, Compilation
  |     - DateTime, Guard Functions, @impl
  |     - Memory Safety, Performance, Regression
  |     - Timing, TODO, Typespec, Unsafe Map
  |
  +-- Stage: Deploy to prismatic-staging.fly.dev
  |     - Health check validation
  |     - Smoke tests
  |
  +-- Production: Deploy to prismatic-prod.fly.dev
        - Blue-green deployment
        - Health check validation
        - Automatic rollback on failure
```

### Pre-Commit Quality Enforcement

The platform implements a two-layer quality system that catches issues before they reach the CD pipeline:

```bash
# .githooks/pre-commit runs:
# 1. Compile with warnings-as-errors
# 2. Credo strict check on changed files
# 3. Quality gate fast check
# 4. Template validation (promo site)
# 5. Design consistency check
```

### Deployment Metrics

| Metric | Target | Current |
|--------|--------|---------|
| Deploy frequency | Multiple daily | Achieved |
| Lead time (commit to production) | < 30 minutes | ~20 minutes |
| Change failure rate | < 5% | < 2% |
| Mean time to recovery | < 15 minutes | < 10 minutes |
| Quality gate pass rate | 100% | 100% |

## Best Practices

1. **Invest in test quality, not just coverage** -- High test coverage with weak assertions provides false confidence. Tests must catch real regressions to make CD safe.

2. **Make deployments boring** -- The best CD pipeline is one nobody thinks about because it just works. Automate everything, including rollback.

3. **Monitor continuously** -- CD moves the quality assurance focus from pre-deployment gates to post-deployment monitoring. Invest heavily in observability.

4. **Keep deployments small** -- Smaller deployments are easier to reason about, faster to roll back, and less likely to cause issues.

5. **Feature flags for incomplete work** -- Use feature flags to deploy code that is not yet ready for users. This allows trunk-based development with CD.

6. **Maintain environment parity** -- Staging must closely mirror production to catch environment-specific issues before they reach users.

## Common Pitfalls

- **Insufficient test coverage**: Deploying automatically without comprehensive tests turns CD into "Continuous Disaster". Invest in testing before enabling CD.

- **Flaky tests**: Tests that randomly fail cause pipeline fatigue and erode trust. Fix or remove flaky tests immediately.

- **Missing rollback automation**: A CD pipeline without automated rollback is dangerous. Always have a tested rollback path.

- **Database migration coupling**: Tightly coupling application deployments with database migrations creates rollback challenges. Use expand-contract patterns.

- **Alert fatigue**: Too many alerts from production monitoring lead to ignored alerts. Tune thresholds and focus on actionable signals.

## Related Concepts

- [Continuous Integration](@/glossary/continuous-integration.md) -- Quality validation preceding deployment
- [GitLab CI](@/glossary/gitlab-ci.md) -- Pipeline orchestrating the deployment process
- [Feature Flag](@/glossary/feature-flag.md) -- Runtime toggle controlling feature visibility in production
- [Blue-Green Deployment](@/glossary/blue-green-deployment.md) -- Zero-downtime deployment strategy
- [Canary Release](@/glossary/canary-release.md) -- Gradual rollout strategy complementing CD
- [Quality Gates](@/glossary/quality-gates.md) -- Automated checks blocking deployment on failure

## Further Reading

- [Accelerate by Nicole Forsgren](https://itrevolution.com/product/accelerate/) -- Research on CD and organizational performance
- [Architecture](@/architecture/_index.md) -- Deployment architecture
- [Technologies](@/technologies/_index.md) -- Deployment infrastructure
- [Apps](@/apps/_index.md) -- Applications in the CD pipeline

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)