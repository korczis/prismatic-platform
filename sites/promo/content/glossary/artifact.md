+++
title = "Artifact"
weight = 50
[extra]
description = "A tangible output produced during software development, testing, or intelligence operations -- including build outputs, reports, evidence documents, and compiled releases"
category = "quality"
related_terms = ["binary", "compile-time", "ci-cd", "benchmark", "assertion", "completeness"]
tags = ["glossary", "artifact", "build", "ci-cd", "release", "evidence", "output", "beam"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "8 min"
difficulty = "beginner"
quality_score = 83
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Artifacts are the verifiable outputs of build, test, and intelligence processes that provide evidence of quality, compliance, and operational status across the platform"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["artifact", "build artifact", "release", "evidence", "CI/CD output", "compiled binary", "test report", "intelligence report", "OTP release"]
image = "/images/sections/glossary.png"
image_alt = "Artifact - Prismatic Platform"
word_count = 870
see_also = ["capabilities", "architecture", "agents"]
+++

## Definition

An artifact is any tangible output produced by a defined process during software development, testing, deployment, or intelligence operations. Build artifacts include compiled binaries, container images, and OTP releases. Test artifacts include coverage reports, benchmark results, and quality gate outputs. Intelligence artifacts include structured reports, evidence documents, and assessed findings. The key property of an artifact is traceability -- every artifact should be linked to the process, inputs, and configuration that produced it.

In the Prismatic Platform, artifacts range from compiled BEAM bytecode and Docker images to OSINT intelligence reports and White Team formal verification proofs.

## Technical Deep Dive

### Artifact Categories

| Category | Examples | Storage | Retention |
|----------|---------|---------|-----------|
| **Build** | BEAM .beam files, OTP releases, Docker images | `_build/`, container registry | Per release |
| **Test** | Coverage reports, benchmark results | `cover/`, CI artifacts | 90 days |
| **Quality** | Dialyzer PLT, Credo reports, quality DNA | `priv/plts/`, `.claude/` | Persistent |
| **Intelligence** | OSINT reports, DD entity exports | PostgreSQL, S3 | Policy-based |
| **Security** | Audit logs, compliance evidence | Immutable storage | 7 years |

### Artifact Provenance

Every artifact in the Prismatic Platform carries provenance metadata:

```
Artifact = {content, source_commit, build_config, timestamp, producer, dependencies}
```

## Architecture and Implementation

```elixir
defmodule PrismaticBuild.ArtifactRegistry do
  @moduledoc """
  Tracks build and test artifacts with full provenance metadata.
  Ensures every artifact is traceable to its source commit,
  build configuration, and producing process.
  """

  use GenServer

  @type artifact :: %{
          id: String.t(),
          type: :build | :test | :quality | :intelligence | :security,
          path: String.t(),
          size_bytes: non_neg_integer(),
          checksum: String.t(),
          source_commit: String.t(),
          produced_by: String.t(),
          produced_at: DateTime.t(),
          metadata: map()
        }

  @spec register(artifact()) :: :ok
  def register(artifact) do
    GenServer.call(__MODULE__, {:register, artifact})
  end

  @spec get_by_commit(String.t()) :: [artifact()]
  def get_by_commit(commit_sha) do
    GenServer.call(__MODULE__, {:by_commit, commit_sha})
  end

  @impl GenServer
  def init(_opts) do
    table = :ets.new(:artifact_registry, [:set, :named_table, :protected])
    {:ok, %{table: table}}
  end

  @impl GenServer
  def handle_call({:register, artifact}, _from, state) do
    :ets.insert(:artifact_registry, {artifact.id, artifact})
    :telemetry.execute([:prismatic, :artifact, :registered], %{size: artifact.size_bytes}, %{type: artifact.type})
    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_call({:by_commit, sha}, _from, state) do
    results = :ets.match_object(:artifact_registry, {:_, %{source_commit: sha}})
    |> Enum.map(fn {_id, artifact} -> artifact end)
    {:reply, results, state}
  end
end
```

## Usage in Prismatic Platform

- **OTP Releases**: Compiled releases for Fly.io deployment (staging + production)
- **Docker Images**: Multi-stage build artifacts for containerized deployment
- **Quality DNA**: `.claude/quality-dna/current-state.json` -- cross-session quality state artifact
- **Dialyzer PLT**: Persistent Lookup Table artifact at `priv/plts/dialyzer.plt`
- **OSINT Reports**: Structured intelligence artifacts from 127 tool adapters
- **White Team Proofs**: Formal verification evidence artifacts from the White Team

## Best Practices

1. **Checksum all artifacts**: Every artifact must have a cryptographic checksum for integrity verification.
2. **Link artifacts to source commits**: Traceability from artifact to source code is non-negotiable.
3. **Define retention policies**: Not all artifacts need indefinite storage. Set clear retention by category.
4. **Immutable once produced**: Artifacts should never be modified after creation. Produce new artifacts instead.
5. **Version artifact formats**: As artifact structures evolve, maintain format versioning for backward compatibility.

## Related Terms

- [Binary](@/glossary/binary.md) -- compiled executable artifacts
- **Compile-time** -- the phase producing build artifacts
- [Benchmark](@/glossary/benchmark.md) -- performance test artifacts
- [Assertion](@/glossary/assertion.md) -- test verification producing evidence artifacts

## See Also

- [CI/CD](@/glossary/ci-cd.md) -- artifact production and deployment pipelines
- [Quality Gates](@/glossary/quality-gates.md) -- quality artifact verification

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
