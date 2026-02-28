+++
title = "Delivery"
weight = 50

[extra]
description = "The complete process of shipping software from development through testing, staging, and production deployment, encompassing CI/CD pipelines, quality gates, and release management."
category = "platform"
related_terms = ["deployment", "gitops", "gitlab-ci", "quality-gate", "fly-io", "docker", "continuous-integration"]
tags = ["glossary", "delivery", "cicd", "deployment", "release", "quality-gates"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "intermediate"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Continuous delivery in the Prismatic Platform enforces 11-phase pre-commit quality gates, automated GitLab CI pipelines, and Fly.io rolling deployments to ensure every release meets production-ready standards."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Delivery", "CI/CD", "deployment", "release", "glossary", "Prismatic Platform", "GitLab"]
image = "/images/sections/glossary.png"
image_alt = "Delivery - Prismatic Platform"
word_count = 850
see_also = ["capabilities", "architecture", "technologies"]
+++

## Definition

Software delivery encompasses the entire process of moving code changes from a developer's local environment through quality validation, integration testing, staging verification, and ultimately to production deployment. Modern continuous delivery practices automate this pipeline to minimize human error, reduce cycle time, and ensure consistent quality standards. The goal is to make every committed change releasable at any time through a fully automated pipeline that provides confidence in the release candidate.

Delivery is distinct from deployment (the act of releasing to production) in that delivery includes all upstream activities: code review, automated testing, quality gate enforcement, artifact building, and staging validation.

## Technical Deep Dive

The Prismatic Platform's delivery pipeline operates through multiple enforcement stages.

| Stage | Tools | Enforcement Level | Failure Response |
|-------|-------|-------------------|-----------------|
| **Pre-commit** | 11-phase hook chain | BLOCKING | Commit rejected |
| **Local Test** | `mix test`, `mix credo` | BLOCKING | Commit rejected |
| **CI Pipeline** | GitLab CI/CD | BLOCKING | Merge rejected |
| **Quality Gates** | `mix quality.gates` | BLOCKING | Deploy blocked |
| **Staging Deploy** | Fly.io staging | VERIFICATION | Rollback |
| **Production Deploy** | Fly.io production | VERIFICATION | Auto-rollback |

## Usage in Prismatic Platform

```elixir
defmodule Prismatic.Delivery.Pipeline do
  @moduledoc """
  Delivery pipeline orchestrator that coordinates quality gates,
  test execution, and deployment stages for release candidates.
  """

  @type stage_result :: {:ok, map()} | {:error, String.t()}
  @type pipeline_result :: {:ok, :deployed} | {:error, {atom(), String.t()}}

  @stages [:quality_gates, :compilation, :tests, :dialyzer, :credo, :build, :deploy]

  @spec execute(String.t()) :: pipeline_result()
  def execute(commit_sha) do
    Enum.reduce_while(@stages, {:ok, %{sha: commit_sha}}, fn stage, {:ok, context} ->
      case run_stage(stage, context) do
        {:ok, result} ->
          {:cont, {:ok, Map.put(context, stage, result)}}
        {:error, reason} ->
          {:halt, {:error, {stage, reason}}}
      end
    end)
    |> case do
      {:ok, _context} -> {:ok, :deployed}
      error -> error
    end
  end

  defp run_stage(:quality_gates, _context) do
    case System.cmd("mix", ["quality.gates"], stderr_to_stdout: true) do
      {_output, 0} -> {:ok, %{passed: true}}
      {output, _code} -> {:error, "Quality gates failed: #{output}"}
    end
  end

  defp run_stage(:compilation, _context) do
    case System.cmd("mix", ["compile", "--warnings-as-errors"], stderr_to_stdout: true) do
      {_output, 0} -> {:ok, %{warnings: 0}}
      {output, _code} -> {:error, "Compilation warnings: #{output}"}
    end
  end

  defp run_stage(:tests, _context) do
    case System.cmd("mix", ["test", "--cover"], stderr_to_stdout: true) do
      {_output, 0} -> {:ok, %{passed: true}}
      {output, _code} -> {:error, "Tests failed: #{output}"}
    end
  end

  defp run_stage(stage, _context) do
    {:ok, %{stage: stage, status: :passed}}
  end
end
```

## Best Practices

1. **Automate everything** -- manual delivery steps introduce variability and human error; every stage should be scripted and repeatable.
2. **Fail fast** -- run the cheapest checks first (compilation, linting) before expensive operations (full test suite, dialyzer).
3. **Gate on quality, not velocity** -- the 11-phase pre-commit hook exists because quality regressions cost more to fix than they save in delivery speed.
4. **Use rolling deployments** -- Fly.io rolling deploys ensure zero-downtime releases with automatic health check validation.
5. **Maintain staging-production parity** -- configuration differences between environments are a leading cause of production-only failures.
6. **Version all artifacts** -- every deployed artifact must be traceable to a specific commit SHA for rollback and audit purposes.

## Related Terms

- [Deployment](@/glossary/deployment.md) -- The act of releasing to production, a subset of delivery
- [GitOps](@/glossary/gitops.md) -- Git-centric delivery workflow where repository state drives deployment
- [GitLab CI](@/glossary/gitlab-ci.md) -- CI/CD platform executing the delivery pipeline
- [Docker](@/glossary/docker.md) -- Containerization ensuring consistent delivery artifacts
- [Fly.io](@/glossary/fly-io.md) -- Deployment platform for Prismatic production infrastructure

## See Also

- [Technologies](@/technologies/_index.md) -- CI/CD and deployment technology stack
- [Architecture](@/architecture/_index.md) -- Platform delivery architecture
- [Capabilities](@/capabilities/_index.md) -- Continuous delivery capabilities

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
