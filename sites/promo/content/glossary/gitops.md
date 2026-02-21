+++
title = "GitOps"
weight = 51
[extra]
category = "quality"
description = "Operational framework using Git as the single source of truth for infrastructure and deployment"
related_terms = ["continuous-deployment", "continuous-integration", "gitlab-ci", "docker", "quality-gates"]
+++

## Definition and Overview

GitOps is an operational framework that uses Git repositories as the single source of truth for declarative infrastructure and application configuration. All changes to infrastructure, deployments, and operational state are made exclusively through Git commits, pull requests, and automated reconciliation loops. The core principle is that the desired state of every system is declared in version-controlled files, and automated agents continuously reconcile the actual state of deployed environments with the declared state in Git. GitOps provides complete audit trails, instant rollback capabilities, reproducible environments, and a unified workflow for both application code and infrastructure changes.

The GitOps model was formalized by Weaveworks in 2017, building on earlier practices of Infrastructure as Code (IaC) and Continuous Delivery. What distinguishes GitOps from general IaC is the emphasis on Git as the sole mechanism for making changes -- operators do not SSH into servers, click through dashboards, or run ad hoc scripts. Every change, no matter how small, flows through Git. This constraint transforms operations from an imperative activity ("run this command on this server") into a declarative one ("the desired state is X; the system will converge to X automatically").

The reconciliation loop is the heart of GitOps. An automated agent monitors the Git repository for changes and compares the declared state against the actual state of the target environment. When a difference is detected (a "drift"), the agent automatically applies changes to bring the environment into compliance. This model provides self-healing properties: if someone manually modifies a production server, the GitOps agent detects the drift and reverts the change to match the Git-declared state.

GitOps operates on two fundamental models: push-based and pull-based. In push-based GitOps (used by most CI/CD platforms including GitLab CI), the CI pipeline pushes changes to the target environment when commits are merged. In pull-based GitOps (used by ArgoCD, Flux), an agent running inside the target environment pulls changes from Git. Pull-based models provide stronger security guarantees because the target environment does not need to expose inbound access to the CI system.

## Technical Deep Dive

### Declarative State Management

The foundation of GitOps is declaring all system state in version-controlled files. For the Prismatic Platform, this encompasses multiple configuration layers:

| Configuration Layer | File | Purpose |
|-------------------|------|---------|
| **CI/CD Pipeline** | `.gitlab-ci.yml` | Build, test, quality gate, deployment stages |
| **Container Image** | `Dockerfile` | Application packaging and runtime environment |
| **Deployment Target** | `fly.toml` | Fly.io deployment specification (scaling, regions, services) |
| **Application Config** | `config/*.exs` | Elixir application configuration per environment |
| **Infrastructure** | `docker-compose.yml` | Local development environment specification |
| **Quality Gates** | `.credo.exs` | Static analysis configuration |
| **Git Hooks** | `.githooks/*` | Pre-commit, commit-msg, pre-push enforcement scripts |
| **Agent Definitions** | `.aiad/agents/*.agent.md` | AIAD agent specifications and configurations |

Each of these files is version-controlled, reviewed through merge requests, and applied automatically by the reconciliation pipeline. No configuration exists only in a deployment dashboard or SSH session.

### Reconciliation Architecture

The GitOps reconciliation loop follows a four-phase cycle:

```
Phase 1: Observe          Phase 2: Diff             Phase 3: Act              Phase 4: Verify
┌──────────────┐         ┌──────────────┐          ┌──────────────┐          ┌──────────────┐
│ Monitor Git  │────────>│ Compare      │─────────>│ Apply        │─────────>│ Health Check │
│ repository   │         │ desired vs   │          │ changes to   │          │ and confirm  │
│ for changes  │         │ actual state │          │ target env   │          │ convergence  │
└──────────────┘         └──────────────┘          └──────────────┘          └──────────────┘
       ^                                                                            |
       |                                                                            |
       └────────────────────────────────────────────────────────────────────────────┘
                                    Continuous Loop
```

In the Prismatic Platform's push-based model, GitLab CI serves as the reconciliation agent. When a commit is merged to the `main` branch, the pipeline executes the full quality enforcement sequence, builds a new container image, and deploys it to the target environment. The pipeline only proceeds to deployment if all quality gates pass, ensuring that the deployed state always reflects a quality-verified commit.

### Drift Detection and Correction

Drift occurs when the actual state of a deployed environment diverges from the declared state in Git. GitOps systems handle drift through detection and correction:

```elixir
defmodule PrismaticGitOps.DriftDetector do
  @moduledoc """
  Detects configuration drift between Git-declared state and deployed state.
  Reports discrepancies for automated or manual correction.
  """

  @type drift_report :: %{
    component: String.t(),
    expected: term(),
    actual: term(),
    severity: :info | :warning | :critical,
    detected_at: DateTime.t()
  }

  @spec detect_drift(String.t()) :: {:ok, list(drift_report())} | {:error, term()}
  def detect_drift(environment) do
    with {:ok, declared} <- load_declared_state(environment),
         {:ok, actual} <- query_actual_state(environment) do
      drifts =
        declared
        |> Map.keys()
        |> Enum.flat_map(fn key ->
          case {Map.get(declared, key), Map.get(actual, key)} do
            {same, same} -> []
            {expected, actual_val} ->
              [%{
                component: key,
                expected: expected,
                actual: actual_val,
                severity: classify_severity(key),
                detected_at: DateTime.utc_now()
              }]
          end
        end)

      {:ok, drifts}
    end
  end

  defp classify_severity("security_" <> _), do: :critical
  defp classify_severity("scaling_" <> _), do: :warning
  defp classify_severity(_), do: :info

  defp load_declared_state(environment) do
    config_path = "config/#{environment}.exs"
    fly_config = "fly.toml"

    with {:ok, app_config} <- parse_elixir_config(config_path),
         {:ok, deploy_config} <- parse_fly_toml(fly_config) do
      {:ok, Map.merge(app_config, deploy_config)}
    end
  end

  defp query_actual_state(environment) do
    case System.cmd("fly", ["status", "--app", "prismatic-#{environment}", "--json"]) do
      {output, 0} -> Jason.decode(output)
      {error, _code} -> {:error, {:fly_status_failed, error}}
    end
  end
end
```

### Immutable Deployments

GitOps pairs naturally with immutable deployments, where each deployment creates a new container image rather than modifying an existing one. The Prismatic Platform's Dockerfile defines the complete runtime environment:

```dockerfile
# Multi-stage build for reproducible, minimal images
FROM hexpm/elixir:1.19.0-erlang-27.0-debian-bookworm AS build

WORKDIR /app
ENV MIX_ENV=prod

# Dependencies (cached layer)
COPY mix.exs mix.lock ./
COPY apps/*/mix.exs ./apps/
RUN mix deps.get --only prod && mix deps.compile

# Application code
COPY . .
RUN mix release prismatic

# Runtime (minimal image)
FROM debian:bookworm-slim AS runtime
COPY --from=build /app/_build/prod/rel/prismatic ./
CMD ["bin/prismatic", "start"]
```

Every Git commit that passes quality gates produces a new immutable image tagged with the commit SHA. Rollback is trivial: deploy the image from the previous commit. The Git log provides a complete history of every image that has ever been deployed.

### Secrets Management in GitOps

A critical challenge in GitOps is managing secrets (API keys, database credentials, tokens) that cannot be stored in Git. The Prismatic Platform addresses this through GitLab CI variables:

| Secret Category | Storage | Access Control |
|----------------|---------|----------------|
| **API Tokens** | GitLab CI Variables (masked, protected) | Protected branches only |
| **Database URLs** | GitLab CI Variables (masked, protected) | Protected branches only |
| **Deployment Keys** | GitLab CI Variables (protected) | Deployment jobs only |
| **Encryption Keys** | Fly.io Secrets | Runtime environment only |

Secrets never appear in Git history, CI logs, or container images. They are injected at deployment time through environment variables, maintaining the GitOps principle while protecting sensitive data.

## Architecture and Implementation

### Multi-Environment GitOps Pipeline

The Prismatic Platform operates a three-environment GitOps pipeline:

```
Developer Workstation          Staging Environment         Production Environment
┌────────────────────┐        ┌─────────────────────┐    ┌─────────────────────┐
│ Pre-commit hooks   │        │ prismatic-staging    │    │ prismatic-prod      │
│ Local quality gates│        │ .fly.dev             │    │ .fly.dev            │
│ Unit tests         │        │                      │    │                      │
│                    │   CI   │ Auto-deploy on merge │  M │ Manual trigger after │
│ git push ──────────┼───────>│ to main branch       │───>│ staging validation   │
│                    │        │                      │    │                      │
└────────────────────┘        │ Smoke tests          │    │ Health checks        │
                              │ Integration tests    │    │ Canary deployment    │
                              └─────────────────────┘    └─────────────────────┘
                                                    M = Manual Gate
```

Staging receives automatic deployments on every merge to `main`. Production requires explicit manual triggering after staging validation. This two-phase approach balances speed (automatic staging) with safety (manual production gate).

### GitOps Compliance Validator

```elixir
defmodule PrismaticGitOps.ComplianceValidator do
  @moduledoc """
  Validates that all infrastructure and deployment changes follow GitOps principles.
  Ensures no manual modifications exist outside Git-tracked configuration.
  """

  @required_files [
    ".gitlab-ci.yml",
    "Dockerfile",
    "fly.toml",
    "docker-compose.yml",
    ".credo.exs"
  ]

  @spec validate_gitops_compliance() :: {:ok, :compliant} | {:error, list(String.t())}
  def validate_gitops_compliance do
    violations =
      check_required_files() ++
      check_no_manual_overrides() ++
      check_pipeline_coverage() ++
      check_secret_isolation()

    case violations do
      [] -> {:ok, :compliant}
      violations -> {:error, violations}
    end
  end

  defp check_required_files do
    @required_files
    |> Enum.reject(&File.exists?/1)
    |> Enum.map(&"Missing required GitOps file: #{&1}")
  end

  defp check_no_manual_overrides do
    case System.cmd("fly", ["config", "show", "--app", "prismatic-prod", "--json"]) do
      {output, 0} ->
        deployed = Jason.decode!(output)
        declared = parse_fly_toml()

        if configs_match?(deployed, declared),
          do: [],
          else: ["Drift detected: deployed config differs from fly.toml"]

      _ ->
        ["Unable to verify deployment state"]
    end
  end

  defp check_pipeline_coverage do
    case File.read(".gitlab-ci.yml") do
      {:ok, content} ->
        stages = extract_stages(content)
        required = ["compile", "analyze", "test", "quality", "deploy"]

        missing = required -- stages
        Enum.map(missing, &"Missing required pipeline stage: #{&1}")

      {:error, _} ->
        ["Missing .gitlab-ci.yml"]
    end
  end

  defp check_secret_isolation do
    # Verify no secrets in tracked files
    {output, 0} = System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD"])

    output
    |> String.split("\n", trim: true)
    |> Enum.filter(&secret_file?/1)
    |> Enum.map(&"Secret file tracked in Git: #{&1}")
  end

  defp secret_file?(path) do
    String.ends_with?(path, ".env") or
    String.contains?(path, "credentials") or
    String.contains?(path, "secret")
  end
end
```

## Usage in Prismatic Platform

The Prismatic Platform implements GitOps as its sole operational methodology. No infrastructure or deployment change occurs outside of Git.

### GitOps-Managed Components

| Component | Git-Tracked File | Reconciliation Method |
|-----------|-----------------|----------------------|
| **CI Pipeline** | `.gitlab-ci.yml` | GitLab CI auto-applies on push |
| **Container Build** | `Dockerfile` | CI builds new image on merge |
| **Deployment Config** | `fly.toml` | `fly deploy` in CI pipeline |
| **Quality Enforcement** | `.credo.exs`, `.githooks/*` | Pre-commit + CI validation |
| **Agent Definitions** | `.aiad/agents/*.agent.md` | AIAD indexer on commit |
| **Application Config** | `config/*.exs` | Compiled into release |
| **Documentation** | `sites/promo/content/*.md` | Zola build + GitHub Pages deploy |

### Session Discipline Integration

GitOps principles are enforced in every development session through the mandatory session discipline protocol:

```elixir
defmodule PrismaticGitOps.SessionCompliance do
  @moduledoc """
  Ensures development sessions follow GitOps principles.
  All changes must flow through Git with proper tracking.
  """

  @spec validate_session_compliance() :: :ok | {:error, list(String.t())}
  def validate_session_compliance do
    checks = [
      check_no_uncommitted_infra_changes(),
      check_pipeline_config_valid(),
      check_deployment_config_tracked(),
      check_hooks_enabled()
    ]

    violations = Enum.flat_map(checks, fn
      :ok -> []
      {:error, msg} -> [msg]
    end)

    case violations do
      [] -> :ok
      violations -> {:error, violations}
    end
  end

  defp check_hooks_enabled do
    if File.exists?(".githooks/pre-commit"),
      do: :ok,
      else: {:error, "Pre-commit hooks not configured"}
  end
end
```

### Rollback Procedure

GitOps enables instant rollback through Git history:

```bash
# View deployment history
git log --oneline --format="%h %s" -- fly.toml Dockerfile .gitlab-ci.yml

# Rollback to previous deployment
git revert HEAD --no-edit
git push origin main
# CI pipeline automatically deploys the reverted state

# Emergency rollback (bypasses CI, requires manual trigger)
fly deploy --image registry.fly.io/prismatic-prod:PREVIOUS_SHA
```

## Best Practices

**Declare everything in Git.** Every configuration file, deployment specification, pipeline definition, and operational procedure should be version-controlled. If a configuration exists only in a dashboard or environment variable, it is not GitOps-compliant. Document external configurations and track their expected values in Git.

**Use merge requests for all changes.** Never push directly to the main branch. Merge requests provide review, discussion, and audit trail for every change. Configure branch protection rules to enforce this workflow. The review process catches configuration errors before they reach production.

**Implement staged deployment.** Deploy to staging automatically on merge, then require manual approval for production. This provides a validation stage where integration tests, smoke tests, and manual verification can occur before production changes. The staging environment should mirror production as closely as possible.

**Version container images with commit SHAs.** Tag every container image with the Git commit SHA that produced it. This creates a bidirectional link between Git history and deployed artifacts. Given any deployed image, you can immediately find the exact source code and configuration that produced it.

**Monitor drift continuously.** Even with GitOps, drift can occur through manual interventions, provider-side changes, or automation failures. Implement drift detection that compares deployed state against Git-declared state and alerts on discrepancies.

## Common Pitfalls

**Storing secrets in Git.** The most dangerous GitOps anti-pattern is committing API keys, database credentials, or tokens to the repository. Even if removed later, secrets remain in Git history. Use external secret management (GitLab CI variables, Vault, cloud provider secret managers) and verify through pre-commit hooks that no secrets are tracked.

**Incomplete state declaration.** If only part of the infrastructure is declared in Git, the benefits of GitOps are undermined. Manual configurations that exist outside Git become invisible, undocumented, and unrecoverable. Audit all configuration sources and ensure they are tracked.

**Ignoring drift after deployment.** GitOps does not end at deployment. Without continuous drift detection, manual changes can accumulate in production, creating an ever-widening gap between the declared and actual state. When the next Git-driven deployment occurs, unexpected interactions between the Git state and the drifted state can cause failures.

**Overly complex pipeline configuration.** GitLab CI YAML has a 10-level nesting limit. Complex pipelines should extract logic to scripts rather than embedding it in YAML. Pipeline configuration should be readable and maintainable, not a demonstration of YAML's capabilities.

**Missing rollback procedures.** GitOps makes rollback possible through `git revert`, but teams must practice and document the procedure before a production incident. An untested rollback process is not a rollback process.

## Related Concepts

- [Continuous Integration](@/glossary/continuous-integration.md) -- Validation pipeline triggered by Git commits in the GitOps workflow
- [Continuous Deployment](@/glossary/continuous-deployment.md) -- Automated deployment driven by GitOps reconciliation
- [GitLab CI/CD](@/glossary/gitlab-ci.md) -- CI/CD platform implementing push-based GitOps reconciliation
- [Docker](@/glossary/docker.md) -- Container runtime producing immutable deployment artifacts
- [Quality Gates](@/glossary/quality-gates.md) -- Automated enforcement ensuring only quality-verified code deploys
- [Fly.io](@/glossary/fly-io.md) -- Deployment target managed through GitOps configuration
- [Release](@/glossary/release.md) -- Elixir release packaging integrated into the GitOps deployment pipeline

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Infrastructure as code tooling
- [Commands](@/commands/_index.md) -- Platform commands including deployment operations

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)