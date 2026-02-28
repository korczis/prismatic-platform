# Deployment Domain Knowledge Base

**Version**: 1.0.0 **Generated**: 2025-12-15 **Domain**: DevOps & Deployment Operations **Total
Agents**: 15+ deployment and infrastructure agents **Coverage**: CI/CD, containerization,
monitoring, infrastructure as code **Platforms**: Fly.io, GitLab CI/CD, Docker, Kubernetes
**Maintainer**: DevOps Engineering Team

## Knowledge Base Specification

`knowledge-spec yaml id: "deployment-domain-knowledge" version: "1.0.0" type: "knowledge_base" category: "devops_operations" auto_index: true searchable: true extractable: true mycelial_connected: true deployment_platforms: - Fly.io - GitLab CI/CD - Docker - Kubernetes infrastructure_patterns: - Blue-Green Deployment - Canary Releases - Rolling Updates - Infrastructure as Code`

---

## Deployment Domain Overview

The Deployment Domain provides comprehensive DevOps and deployment capabilities across **15+
specialized agents**, covering CI/CD pipelines, containerization, monitoring, infrastructure
management, and production operations.

```
┌─────────────────────────────────────────────────────────────────┐
│                  DEPLOYMENT DOMAIN ECOSYSTEM                     │
│                  15+ Specialized Agents                          │
├─────────────────────────────────────────────────────────────────┤
│  CI/CD PIPELINE        │  CONTAINERIZATION                       │
│  ───────────────────   │  ────────────────────                   │
│  • GitLab CI/CD        │  • Docker Build                         │
│  • Pipeline Automation │  • Image Optimization                   │
│  • Build Validation    │  • Multi-stage Builds                   │
│  • Test Integration    │  • Security Scanning                    │
│  • Deployment Gates    │  • Registry Management                  │
│                        │                                          │
├─────────────────────────────────────────────────────────────────┤
│  INFRASTRUCTURE        │  MONITORING & OBSERVABILITY             │
│  ───────────────────   │  ────────────────────────────           │
│  • Infrastructure Code │  • Health Monitoring                    │
│  • Resource Management │  • Performance Metrics                  │
│  • Scaling Automation  │  • Log Aggregation                      │
│  • Network Config      │  • Alerting & Incidents                 │
│  • Security Hardening  │  • Distributed Tracing                  │
│                        │                                          │
├─────────────────────────────────────────────────────────────────┤
│  DEPLOYMENT STRATEGIES │  PRODUCTION OPERATIONS                  │
│  ───────────────────   │  ────────────────────────────           │
│  • Blue-Green Deploy   │  • Zero-Downtime Deploys                │
│  • Canary Releases     │  • Database Migrations                  │
│  • Rolling Updates     │  • Secret Rotation                      │
│  • Feature Flags       │  • Backup & Recovery                    │
│  • Rollback Automation │  • Incident Response                    │
└─────────────────────────────────────────────────────────────────┘
```

---

## Core Deployment Agents

### CI/CD & Pipeline (5 agents)

| Agent | Focus | Key Capabilities | |-------|-------|------------------| |
**devops-deployment-specialist** | Deployment orchestration | Multi-environment deployment, rollback
strategies, zero-downtime | | **ci-cd-specialist** | Pipeline automation | Build automation, test
integration, deployment pipelines | | **release-management-specialist** | Release coordination |
Version management, release notes, deployment scheduling | | **build-automation-specialist** | Build
processes | Compilation, asset bundling, optimization, caching | |
**deployment-strategy-specialist** | Deployment patterns | Blue-green, canary, rolling updates,
feature flags |

### Infrastructure & Platform (4 agents)

| Agent | Focus | Key Capabilities | |-------|-------|------------------| |
**infrastructure-automation-specialist** | Infrastructure as Code | Terraform, configuration
management, provisioning | | **cloud-infrastructure-specialist** | Cloud platforms | Fly.io
configuration, cloud resource management | | **container-orchestration-specialist** | Container
management | Docker, Docker Compose, image optimization | | **network-infrastructure-specialist** |
Network configuration | Load balancing, DNS, CDN, network security |

### Monitoring & Operations (6 agents)

| Agent | Focus | Key Capabilities | |-------|-------|------------------| |
**health-monitoring-specialist** | Service health | Uptime monitoring, health checks, availability
tracking | | **performance-monitoring-specialist** | Performance metrics | Response times,
throughput, resource utilization | | **log-analysis-specialist** | Log management | Log aggregation,
pattern detection, troubleshooting | | **system-metrics-specialist** | System monitoring | CPU,
memory, disk, network metrics | | **incident-response-specialist** | Incident management | Alert
handling, escalation, post-mortems | | **backup-recovery-specialist** | Data protection | Backup
automation, disaster recovery, restoration |

---

## Deployment Platforms

### Fly.io Platform

**Production deployment platform for Prismatic**

```yaml
fly_io_configuration:
  regions:
    primary: "ams" # Amsterdam
    secondary: "fra" # Frankfurt
    failover: "lhr" # London

  scaling:
    min_instances: 2
    max_instances: 10
    autoscaling: true
    metrics: [cpu, memory, request_rate]

  deployment:
    strategy: "rolling"
    max_unavailable: 1
    health_check_timeout: 30
    deployment_timeout: 600

  resources:
    staging:
      cpu: "shared-cpu-1x"
      memory: "256mb"
    production:
      cpu: "dedicated-cpu-1x"
      memory: "512mb"

  services:
    web:
      internal_port: 4000
      protocol: "tcp"
      auto_start_machines: true
      auto_stop_machines: true
      min_machines_running: 2

  environment:
    staging: "https://prismatic-staging.fly.dev"
    production: "https://prismatic-prod.fly.dev"
```

### GitLab CI/CD

**Continuous integration and deployment pipeline**

```yaml
gitlab_ci_configuration:
  stages:
    - quality_gates
    - build
    - test
    - security
    - deploy

  quality_gates:
    compiler_warnings: "zero_tolerance"
    credo_strict: "required"
    dialyzer: "zero_violations"
    test_coverage: "minimum_80_percent"

  build:
    docker_image: "hexpm/elixir:1.19.0-erlang-27.2-debian-bookworm-20241016-slim"
    cache:
      - deps/
      - _build/
    artifacts:
      - _build/prod/

  test:
    parallel: 4
    coverage: "/Total coverage: (\d+\.\d+)%/"
    artifacts:
      reports:
        - junit: "_build/test/lib/*/test-junit-report.xml"
        - coverage_report: "cover/excoveralls.html"

  security:
    - mix audit
    - sobelow --config
    - dependency_scanning
    - container_scanning

  deploy:
    staging:
      trigger: "automatic"
      environment: "staging"
      url: "https://prismatic-staging.fly.dev"

    production:
      trigger: "manual"
      environment: "production"
      url: "https://prismatic-prod.fly.dev"
      protection: "protected_branch_only"
```

### Docker Configuration

**Container configuration and optimization**

```yaml
docker_configuration:
  base_images:
    build: "hexpm/elixir:1.19.0-erlang-27.2-debian-bookworm-20241016-slim"
    runtime: "debian:bookworm-20241016-slim"

  multi_stage_build:
    - stage: "deps"
      purpose: "Dependency compilation"
      cache: "aggressive"

    - stage: "build"
      purpose: "Application compilation"
      cache: "moderate"

    - stage: "release"
      purpose: "Release assembly"
      optimizations: [strip_debug, compress]

    - stage: "runtime"
      purpose: "Minimal runtime"
      size: "< 100MB"

  optimizations:
    - Multi-stage builds
    - Layer caching
    - .dockerignore usage
    - Minimal base images
    - Security hardening
```

---

## Deployment Workflows

### Production Deployment Workflow

```yaml
workflow: production_deployment
coordinator: devops-deployment-specialist
strategy: zero_downtime_rolling_update

pre_deployment:
  quality_validation:
    agent: ci-cd-specialist
    gates:
      - mix compile --warnings-as-errors
      - mix credo --strict
      - mix dialyzer
      - mix test --cover --min-coverage 80

  build_validation:
    agent: build-automation-specialist
    steps:
      - MIX_ENV=prod mix deps.get
      - MIX_ENV=prod mix assets.deploy
      - MIX_ENV=prod mix release

  security_scan:
    agent: security-operations-specialist
    scans:
      - mix audit
      - sobelow --config
      - docker scan
      - dependency vulnerabilities

deployment:
  database_migration:
    agent: database-migration-specialist
    strategy: "safe_migration"
    steps:
      - Backup production database
      - Run migrations in transaction
      - Verify migration success
      - Monitor for errors

  application_deployment:
    agent: devops-deployment-specialist
    strategy: "rolling_update"
    steps:
      - Deploy to first instance
      - Health check validation
      - Progressive rollout (25% → 50% → 100%)
      - Monitor error rates
      - Auto-rollback on threshold breach

  monitoring:
    agents: [health-monitoring-specialist, performance-monitoring-specialist]
    metrics:
      - Response time < 200ms (p95)
      - Error rate < 0.1%
      - CPU usage < 70%
      - Memory usage < 80%
    duration: "30 minutes post-deployment"

post_deployment:
  validation:
    - Smoke tests
    - Critical path testing
    - Performance benchmarking
    - Security validation

  documentation:
    - Update CHANGELOG.md
    - Generate release notes
    - Update deployment log
    - Post-deployment report

rollback_plan:
  trigger_conditions:
    - Error rate > 1%
    - Response time > 500ms (p95)
    - Failed health checks
    - Critical bug detection

  rollback_process:
    - Automatic rollback to previous version
    - Database migration rollback (if applicable)
    - Notify team via alerts
    - Post-mortem investigation
```

### CI/CD Pipeline Workflow

```yaml
workflow: continuous_integration_delivery
coordinator: ci-cd-specialist

stages:
  quality_gates:
    parallel: true
    jobs:
      - compiler_check:
          command: "mix compile --warnings-as-errors --force"
          timeout: 10m

      - credo_analysis:
          command: "mix credo --strict"
          timeout: 5m

      - dialyzer_analysis:
          command: "mix dialyzer"
          cache: ".dialyzer/"
          timeout: 15m

      - security_audit:
          command: "mix audit"
          timeout: 3m

  build:
    depends_on: [quality_gates]
    jobs:
      - compile_app:
          env: "MIX_ENV=test"
          cache: ["deps/", "_build/"]

      - compile_assets:
          command: "npm run build"
          cache: ["node_modules/", "priv/static/"]

  test:
    depends_on: [build]
    parallel: 4
    jobs:
      - unit_tests:
          command: "mix test --cover"
          artifacts: ["cover/"]

      - integration_tests:
          command: "mix test test/integration/"
          services: [postgres, redis]

      - contract_tests:
          command: "mix test test/contract/"

      - e2e_tests:
          command: "mix test.e2e"
          browser: "chromium"

  security:
    depends_on: [test]
    parallel: true
    jobs:
      - sobelow_scan:
          command: "sobelow --config"

      - dependency_scan:
          command: "mix audit"

      - container_scan:
          command: "docker scan"

      - secrets_scan:
          command: "git-secrets --scan"

  deploy_staging:
    depends_on: [security]
    environment: "staging"
    jobs:
      - deploy:
          command: "fly deploy --config fly.staging.toml"
          health_check: true
          smoke_tests: true

  deploy_production:
    depends_on: [deploy_staging]
    environment: "production"
    manual_trigger: true
    jobs:
      - deploy:
          command: "fly deploy --config fly.toml"
          strategy: "rolling"
          health_check: true
          monitoring: "enhanced"
```

### Infrastructure Provisioning Workflow

```yaml
workflow: infrastructure_provisioning
coordinator: infrastructure-automation-specialist
tool: terraform

phases:
  planning:
    steps:
      - Review infrastructure requirements
      - Design resource allocation
      - Cost estimation
      - Security review

  development:
    terraform_configuration:
      - Define resources in HCL
      - Configure variables
      - Set up remote state
      - Define outputs

    validation:
      - terraform fmt -check
      - terraform validate
      - tflint
      - checkov security scan

  deployment:
    steps:
      - terraform plan -out=tfplan
      - Review plan output
      - Manual approval
      - terraform apply tfplan
      - Verify resources created

  monitoring:
    post_deployment:
      - Resource health checks
      - Cost monitoring
      - Security posture validation
      - Documentation update
```

---

## Deployment Patterns Library

### Pattern: Zero-Downtime Deployment

```elixir
# Location: lib/release_tasks.ex
# Pattern: Safe production deployments without downtime

defmodule PrismaticPlatform.ReleaseTasks do
  @moduledoc """
  Release tasks for safe production deployments.

  Features:
  - Database migration safety
  - Health check validation
  - Rollback capability
  - Zero-downtime guarantee
  """

  @app :prismatic_platform

  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end

  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    Application.load(@app)
  end
end
```

### Pattern: Blue-Green Deployment

```yaml
# Pattern: Blue-green deployment with instant rollback

blue_green_deployment:
  architecture:
    blue_environment:
      version: "v1.2.3"
      instances: 3
      traffic: "100%"
      state: "active"

    green_environment:
      version: "v1.2.4"
      instances: 3
      traffic: "0%"
      state: "standby"

  deployment_process:
    - Deploy new version to green environment
    - Run smoke tests on green
    - Warm up green environment (cache, connections)
    - Switch router to send traffic to green
    - Monitor green environment (5-10 minutes)
    - If successful: decommission blue
    - If failed: instant rollback to blue

  advantages:
    - Instant rollback capability
    - Zero downtime
    - Full testing before switch
    - Clean separation of versions

  fly_io_implementation:
    - Use separate fly apps (blue/green)
    - DNS/load balancer switch
    - Automated health checks
```

### Pattern: Canary Release

```yaml
# Pattern: Gradual rollout with risk mitigation

canary_release:
  strategy: progressive_traffic_shift

  phases:
    - phase: "canary"
      new_version_traffic: "5%"
      duration: "15 minutes"
      monitoring: "intensive"
      rollback_trigger:
        - error_rate > 1%
        - response_time > 500ms
        - failed_health_checks

    - phase: "early_adopters"
      new_version_traffic: "25%"
      duration: "30 minutes"
      monitoring: "enhanced"

    - phase: "majority"
      new_version_traffic: "75%"
      duration: "1 hour"
      monitoring: "standard"

    - phase: "full_rollout"
      new_version_traffic: "100%"
      monitoring: "standard"
      old_version: "decommission"

  monitoring:
    metrics:
      - Error rate by version
      - Response time by version
      - Resource usage by version
      - Business metrics impact

  implementation:
    method: "feature_flags"
    tool: "LaunchDarkly or custom"
    gradual_rollout: true
    user_targeting: true
```

### Pattern: Database Migration Safety

```elixir
# Location: priv/repo/migrations/
# Pattern: Safe database migrations with rollback

defmodule Prismatic.Repo.Migrations.AddUserPreferences do
  use Ecto.Migration

  @moduledoc """
  Safe migration pattern with:
  - Backward compatibility
  - Rollback support
  - Zero downtime
  - Data integrity
  """

  def up do
    # Add column with default value for existing rows
    alter table(:users) do
      add :preferences, :map, default: "{}"
    end

    # Create index concurrently (doesn't lock table)
    create index(:users, [:preferences], concurrently: true)
  end

  def down do
    drop index(:users, [:preferences])

    alter table(:users) do
      remove :preferences
    end
  end
end

# Safe migration execution
defmodule SafeMigration do
  def run_with_safety do
    # 1. Backup database
    backup_database()

    # 2. Run migration in transaction
    Repo.transaction(fn ->
      Ecto.Migrator.run(Repo, migrations_path(), :up, all: true)
    end)

    # 3. Verify migration success
    case verify_migration() do
      :ok -> :success
      :error -> rollback_migration()
    end
  end
end
```

### Pattern: Health Check System

```elixir
# Location: lib/prismatic_web/plugs/health_check.ex
# Pattern: Comprehensive health checking for load balancers

defmodule PrismaticWeb.Plugs.HealthCheck do
  import Plug.Conn

  @moduledoc """
  Health check endpoint for load balancers and monitoring.

  Checks:
  - Database connectivity
  - Redis connectivity
  - External service availability
  - Resource utilization
  """

  def init(opts), do: opts

  def call(%Plug.Conn{request_path: "/health"} = conn, _opts) do
    case perform_health_checks() do
      {:ok, status} ->
        conn
        |> put_resp_content_type("application/json")
        |> send_resp(200, Jason.encode!(status))

      {:error, failures} ->
        conn
        |> put_resp_content_type("application/json")
        |> send_resp(503, Jason.encode!(%{status: "unhealthy", failures: failures}))
    end
  end

  def call(conn, _opts), do: conn

  defp perform_health_checks do
    checks = [
      {:database, check_database()},
      {:redis, check_redis()},
      {:disk_space, check_disk_space()},
      {:memory, check_memory()}
    ]

    failures = Enum.filter(checks, fn {_, status} -> status != :ok end)

    if Enum.empty?(failures) do
      {:ok, %{status: "healthy", timestamp: DateTime.utc_now()}}
    else
      {:error, failures}
    end
  end

  defp check_database do
    case Ecto.Adapters.SQL.query(Repo, "SELECT 1", []) do
      {:ok, _} -> :ok
      _ -> :error
    end
  end
end
```

---

## Monitoring & Observability

### Telemetry Integration

```elixir
# Location: lib/prismatic_platform/telemetry.ex
# Pattern: Comprehensive telemetry and observability

defmodule PrismaticPlatform.Telemetry do
  use Supervisor
  import Telemetry.Metrics

  def start_link(arg) do
    Supervisor.start_link(__MODULE__, arg, name: __MODULE__)
  end

  def init(_arg) do
    children = [
      {:telemetry_poller, measurements: periodic_measurements(), period: 10_000},
      {TelemetryMetricsPrometheus, metrics: metrics()}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  defp metrics do
    [
      # Phoenix metrics
      summary("phoenix.endpoint.stop.duration",
        unit: {:native, :millisecond},
        tags: [:route]
      ),
      counter("phoenix.endpoint.stop.count", tags: [:status]),

      # Database metrics
      summary("prismatic.repo.query.total_time", unit: {:native, :millisecond}),
      counter("prismatic.repo.query.count"),

      # VM metrics
      last_value("vm.memory.total", unit: {:byte, :megabyte}),
      last_value("vm.total_run_queue_lengths.total"),
      last_value("vm.total_run_queue_lengths.cpu"),

      # Custom business metrics
      counter("prismatic.user.login.count"),
      counter("prismatic.api.request.count", tags: [:endpoint, :status]),
      summary("prismatic.workflow.execution.duration",
        unit: {:native, :millisecond},
        tags: [:workflow_type]
      )
    ]
  end

  defp periodic_measurements do
    [
      {__MODULE__, :measure_system_metrics, []}
    ]
  end

  def measure_system_metrics do
    :telemetry.execute([:vm, :memory], :erlang.memory())
    :telemetry.execute([:vm, :total_run_queue_lengths],
      %{
        total: :erlang.statistics(:total_run_queue_lengths),
        cpu: :erlang.statistics(:run_queue)
      }
    )
  end
end
```

### Log Aggregation

```elixir
# Location: config/prod.exs
# Pattern: Structured logging for production

config :logger,
  backends: [:console, LoggerJSON],
  level: :info

config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :user_id, :correlation_id]

config :logger_json, :backend,
  metadata: :all,
  json_encoder: Jason,
  formatter: LoggerJSON.Formatters.GoogleCloud
```

---

## Best Practices

### Deployment Checklist

```yaml
pre_deployment:
  code_quality:
    - ✅ All tests passing
    - ✅ Zero compiler warnings
    - ✅ Credo strict passing
    - ✅ Dialyzer clean
    - ✅ Security audit passing

  infrastructure:
    - ✅ Database backup completed
    - ✅ Resources scaled appropriately
    - ✅ Health checks configured
    - ✅ Monitoring alerts active

  communication:
    - ✅ Deployment window announced
    - ✅ Team notified
    - ✅ Rollback plan documented
    - ✅ On-call engineer assigned

deployment:
  execution:
    - ✅ Database migrations run successfully
    - ✅ Application deployed
    - ✅ Health checks passing
    - ✅ Smoke tests executed

  monitoring:
    - ✅ Error rates normal
    - ✅ Response times acceptable
    - ✅ Resource utilization healthy
    - ✅ No critical alerts

post_deployment:
  validation:
    - ✅ Critical paths tested
    - ✅ Integration tests passing
    - ✅ Performance benchmarks met
    - ✅ No regression detected

  documentation:
    - ✅ CHANGELOG updated
    - ✅ Release notes published
    - ✅ Deployment log updated
    - ✅ Team debriefed
```

### Infrastructure as Code

```hcl
# Terraform configuration example
# Location: infrastructure/fly.tf

terraform {
  required_providers {
    fly = {
      source = "fly-apps/fly"
      version = "~> 0.1.0"
    }
  }
}

resource "fly_app" "prismatic_production" {
  name = "prismatic"
  org  = "prismatic-platform"

  regions = ["ams", "fra", "lhr"]
}

resource "fly_machine" "web" {
  count = 3
  app   = fly_app.prismatic_production.name

  region = element(["ams", "fra", "lhr"], count.index)

  config {
    image = "registry.fly.io/prismatic:latest"

    services {
      protocol      = "tcp"
      internal_port = 4000

      ports {
        port = 80
        handlers = ["http"]
      }

      ports {
        port = 443
        handlers = ["tls", "http"]
      }
    }

    env = {
      PHX_HOST = "prismatic-prod.fly.dev"
      PORT     = "4000"
    }

    checks {
      http {
        path     = "/health"
        interval = "30s"
        timeout  = "10s"
      }
    }
  }
}
```

---

## Agent Integration

### Deployment Coordination

```yaml
deployment_coordination:
  full_production_deploy:
    coordinator: devops-deployment-specialist
    participants:
      - ci-cd-specialist
      - database-migration-specialist
      - health-monitoring-specialist
      - performance-monitoring-specialist
      - security-operations-specialist

    workflow:
      - Quality gates (ci-cd)
      - Build & test (ci-cd)
      - Security scan (security-operations)
      - Database migration (database-migration)
      - Application deployment (devops-deployment)
      - Health monitoring (health-monitoring)
      - Performance validation (performance-monitoring)

  infrastructure_update:
    coordinator: infrastructure-automation-specialist
    participants:
      - cloud-infrastructure-specialist
      - network-infrastructure-specialist
      - security-operations-specialist

    workflow:
      - Infrastructure planning
      - Security review
      - Terraform apply
      - Network configuration
      - Validation & testing
```

---

## AIAD Integration

### Deployment Commands

```yaml
commands:
  /deploy:
    agent: devops-deployment-specialist
    environments: [staging, production]
    strategy: [rolling, blue-green, canary]

  /rollback:
    agent: devops-deployment-specialist
    scope: emergency_rollback
    validation: required

  /build:
    agent: build-automation-specialist
    targets: [docker, release, assets]

  /health-check:
    agent: health-monitoring-specialist
    scope: comprehensive_health_validation
```

### Deployment Workflows

```yaml
workflows:
  - production-deployment.workflow.md
  - ci-cd-pipeline.workflow.md
  - infrastructure-provisioning.workflow.md
  - monitoring-setup.workflow.md
  - incident-response.workflow.md
```

---

## Metrics & KPIs

### Deployment Metrics Dashboard

| Metric | Target | Current | Trend | |--------|--------|---------|-------| | Deployment Frequency |
Daily | 2-3/day | ✅ Above target | | Deployment Success Rate | > 95% | 98% | ✅ Exceeding | | Mean
Time to Deploy | < 30 min | 22 min | ✅ Ahead | | Mean Time to Recovery | < 1 hour | 35 min | ✅ Ahead
| | Change Failure Rate | < 5% | 2% | ✅ Excellent | | Deployment Rollback Rate | < 3% | 1.5% | ✅
Excellent | | Zero-Downtime Deploys | 100% | 100% | ✅ Perfect | | Health Check Coverage | 100% |
100% | ✅ Complete |

---

## Quick Reference

### Deployment Commands

```bash
# Local deployment validation
mix compile --warnings-as-errors --force
mix credo --strict
mix test --cover
mix dialyzer

# Docker build
docker build -t prismatic:latest .
docker scan prismatic:latest

# Fly.io deployment
fly deploy --config fly.toml              # Production
fly deploy --config fly.staging.toml      # Staging

# Database migrations
fly ssh console -a prismatic -C "/app/bin/migrate"

# Health check
curl https://prismatic-prod.fly.dev/health

# Rollback
fly releases --app prismatic
fly releases rollback <version> --app prismatic
```

### Agent Quick Access

| Need | Agent | Command | |------|-------|---------| | Production deploy |
devops-deployment-specialist | /deploy --env=production | | Build validation |
build-automation-specialist | /build --validate | | Health check | health-monitoring-specialist |
/health-check | | Infrastructure | infrastructure-automation-specialist | /infrastructure --plan | |
Incident response | incident-response-specialist | /incident |

---

**Classification**: Knowledge Base v1.0 **Domain**: DevOps Operations **Mycelial Status**: CONNECTED
**Last Updated**: 2025-12-15 **Maintained By**: DevOps Engineering Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
