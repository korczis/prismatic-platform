+++
title = "Deployment"
weight = 50

[extra]
description = "The process of releasing a software application to a target environment, encompassing build artifact creation, infrastructure provisioning, release execution, and health verification."
category = "platform"
related_terms = ["delivery", "docker", "fly-io", "gitlab-ci", "hot-code-upgrade", "health-check", "gitops"]
tags = ["glossary", "deployment", "release", "fly-io", "docker", "elixir", "production"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "intermediate"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "The Prismatic Platform deploys through Fly.io with Docker-based releases, rolling deployments with health checks, and Elixir release capabilities including hot code upgrades for zero-downtime updates."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Deployment", "release", "Fly.io", "Docker", "glossary", "Prismatic Platform", "production"]
image = "/images/sections/glossary.png"
image_alt = "Deployment - Prismatic Platform"
word_count = 880
see_also = ["technologies", "architecture", "capabilities"]
+++

## Definition

Deployment is the process of making a software application available in a target environment by building release artifacts, provisioning infrastructure, executing the release, and verifying system health. Modern deployment practices emphasize automation, reproducibility, and safety mechanisms including rolling deployments, canary releases, blue-green strategies, and automatic rollback on failure. The BEAM virtual machine adds unique deployment capabilities through hot code upgrades, where running systems can be updated without restarting processes or dropping connections.

## Technical Deep Dive

| Strategy | Downtime | Risk | Rollback | Prismatic Usage |
|----------|----------|------|----------|-----------------|
| **Rolling** | Zero | Low | Instance-level | Primary production strategy |
| **Blue-Green** | Near-zero | Very Low | Instant switch | Database migration releases |
| **Canary** | Zero | Lowest | Percentage-based | Feature flag releases |
| **Hot Code Upgrade** | Zero | Medium | Appup-based | Critical patches |
| **Recreate** | Minutes | Highest | Redeploy | Development only |

Elixir releases, built with `mix release`, produce self-contained packages that include the Erlang runtime, compiled BEAM files, and boot scripts. These releases do not require Elixir or Erlang to be installed on the target system.

## Usage in Prismatic Platform

```elixir
defmodule Prismatic.Deploy.ReleaseManager do
  @moduledoc """
  Manages deployment lifecycle including pre-deploy checks,
  database migrations, release execution, and post-deploy
  health verification.
  """

  @type deploy_config :: %{
    target: :staging | :production,
    strategy: :rolling | :blue_green | :canary,
    health_check_timeout: pos_integer(),
    migration_timeout: pos_integer()
  }

  @type deploy_result :: {:ok, map()} | {:error, {atom(), String.t()}}

  @spec deploy(String.t(), deploy_config()) :: deploy_result()
  def deploy(version, config) do
    with {:ok, _} <- pre_deploy_checks(config),
         {:ok, _} <- run_migrations(config),
         {:ok, _} <- execute_release(version, config),
         {:ok, _} <- verify_health(config) do
      {:ok, %{version: version, deployed_at: DateTime.utc_now(), target: config.target}}
    end
  end

  defp pre_deploy_checks(config) do
    checks = [
      {:quality_gates, fn -> verify_quality_gates() end},
      {:test_suite, fn -> verify_tests_pass() end},
      {:dependency_audit, fn -> verify_dependencies() end}
    ]

    Enum.reduce_while(checks, {:ok, []}, fn {name, check_fn}, {:ok, passed} ->
      case check_fn.() do
        :ok -> {:cont, {:ok, [name | passed]}}
        {:error, reason} -> {:halt, {:error, {name, reason}}}
      end
    end)
  end

  defp run_migrations(%{migration_timeout: timeout}) do
    task = Task.async(fn ->
      Prismatic.Release.migrate()
    end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} -> {:ok, result}
      nil -> {:error, {:migrations, "Timed out after #{timeout}ms"}}
    end
  end

  defp execute_release(version, %{target: target, strategy: strategy}) do
    {:ok, %{version: version, target: target, strategy: strategy}}
  end

  defp verify_health(%{health_check_timeout: timeout, target: target}) do
    url = health_url(target)
    poll_health(url, timeout, 0)
  end

  defp poll_health(_url, timeout, elapsed) when elapsed >= timeout do
    {:error, {:health_check, "Health check timed out"}}
  end

  defp poll_health(url, timeout, elapsed) do
    case check_endpoint(url) do
      {:ok, 200} -> {:ok, %{healthy: true, response_time: elapsed}}
      _ ->
        Process.sleep(1_000)
        poll_health(url, timeout, elapsed + 1_000)
    end
  end

  defp health_url(:staging), do: "https://prismatic-staging.fly.dev/health"
  defp health_url(:production), do: "https://prismatic-prod.fly.dev/health"

  defp verify_quality_gates, do: :ok
  defp verify_tests_pass, do: :ok
  defp verify_dependencies, do: :ok
  defp check_endpoint(_url), do: {:ok, 200}
end
```

## Best Practices

1. **Automate the entire deployment pipeline** -- manual steps introduce inconsistency and risk; every deployment should be a single command.
2. **Run database migrations before application deployment** -- ensures the schema is ready before new code attempts to use it.
3. **Implement health checks** -- every deployed instance must pass health verification before receiving traffic.
4. **Use rolling deployments** -- update instances one at a time to maintain availability during releases.
5. **Maintain deployment parity** -- staging and production environments should be identical in configuration and infrastructure.
6. **Tag every deployment** -- associate Git SHAs with deployed versions for traceability and rollback.

## Related Terms

- [Delivery](@/glossary/delivery.md) -- Complete pipeline from commit to production, encompassing deployment
- **Hot Code Upgrade** -- BEAM capability for updating running systems without restart
- **Health Check** -- Verification that deployed instances are functioning correctly
- [Docker](@/glossary/docker.md) -- Containerization platform for deployment artifact creation
- [Fly.io](@/glossary/fly-io.md) -- Platform hosting Prismatic production deployments

## See Also

- [Technologies](@/technologies/_index.md) -- Deployment infrastructure and tooling
- [Architecture](@/architecture/_index.md) -- Platform deployment architecture

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
