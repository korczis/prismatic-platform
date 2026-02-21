+++
title = "Quality DNA"
weight = 52
[extra]
description = "Cross-session quality state persistence for continuous improvement tracking"
category = "quality"
related_terms = ["quality-floor-guardian", "quality-gates", "quality-debt", "autoevolve", "seadf"]
+++

## Definition and Overview

Quality DNA is a persistence mechanism that encodes the complete quality state of every application in the platform into a structured, version-tracked format that survives session boundaries. Just as biological DNA encodes the genetic blueprint of an organism, Quality DNA encodes the quality blueprint of the platform -- recording scores, domain statuses, historical trends, elimination campaigns, and evolution metadata for every application. This enables continuous quality improvement that accumulates across development sessions rather than starting from scratch each time.

The fundamental problem Quality DNA solves is session amnesia. Without persistent quality state, each development session would need to rediscover the quality baseline, losing awareness of improvement trajectories, regression patterns, and strategic priorities established in previous sessions. Quality DNA transforms quality management from a series of disconnected snapshots into a continuous evolutionary narrative with full historical context.

Quality DNA is stored in `.claude/quality-dna/current-state.json` at the project level, with per-application DNA records maintained alongside each application's `CLAUDE.md`. Every session loads the previous quality state at startup, applies changes during the session, and persists the updated state at session end. This creates an unbroken chain of quality evolution that can be analyzed for patterns, regressions, and strategic insights.

## Technical Deep Dive

### DNA Structure

Each Quality DNA record follows a structured schema that captures both current state and historical context:

```elixir
defmodule Prismatic.Quality.DNA do
  @moduledoc """
  Quality DNA schema and operations for persistent quality tracking.
  Each umbrella application maintains its own DNA record.
  """

  @type domain_status :: :passing | :warning | :failing | :unknown

  @type domain_record :: %{
    domain: atom(),
    status: domain_status(),
    score: float(),
    violation_count: non_neg_integer(),
    last_checked: DateTime.t(),
    trend: :improving | :stable | :regressing
  }

  @type quality_dna :: %{
    app_name: atom(),
    overall_score: float(),
    domains: %{atom() => domain_record()},
    generation: non_neg_integer(),
    fitness: float(),
    last_updated: DateTime.t(),
    history: [snapshot()],
    evolution_metadata: evolution_metadata()
  }

  @type snapshot :: %{
    timestamp: DateTime.t(),
    overall_score: float(),
    domain_scores: %{atom() => float()},
    qdp_count: non_neg_integer()
  }

  @type evolution_metadata :: %{
    generation: non_neg_integer(),
    fitness_trajectory: [float()],
    cascade_campaigns: [cascade_record()],
    consciousness_traits: non_neg_integer()
  }

  @spec load(atom()) :: {:ok, quality_dna()} | {:error, :not_found}
  def load(app_name) do
    path = dna_path(app_name)

    case File.read(path) do
      {:ok, content} ->
        {:ok, Jason.decode!(content, keys: :atoms)}

      {:error, :enoent} ->
        {:error, :not_found}
    end
  end

  @spec save(quality_dna()) :: :ok | {:error, term()}
  def save(dna) do
    path = dna_path(dna.app_name)
    content = Jason.encode!(dna, pretty: true)
    File.write(path, content)
  end

  defp dna_path(app_name) do
    Path.join(["apps", to_string(app_name), ".claude", "quality-dna", "current-state.json"])
  end
end
```

### 13 Quality Domains

Quality DNA tracks the following domains, each representing an independent quality dimension:

| Domain | What It Measures | Weight | Detection |
|--------|-----------------|--------|-----------|
| Dialyzer | Type correctness | High | `mix dialyzer` |
| Credo | Code style and patterns | Medium | `mix credo --strict` |
| Compilation | Warning-free builds | High | `--warnings-as-errors` |
| DateTime Precision | Consistent time handling | Low | Custom analyzer |
| Guard Functions | Proper guard usage | Low | Custom analyzer |
| @impl Coverage | Behaviour implementation docs | Medium | Custom analyzer |
| Memory Safety | Unbounded growth prevention | High | Custom analyzer |
| Performance | Response time compliance | High | Benchee + telemetry |
| Regression Prevention | Bug fix test coverage | High | Test coverage analysis |
| Timing Patterns | Deterministic time handling | Medium | Custom analyzer |
| TODO Management | Stale TODO cleanup | Low | Custom scanner |
| Typespec Coverage | Public function specs | Medium | Custom analyzer |
| Unsafe Map Access | Safe map operations | Medium | Custom analyzer |

### Session Lifecycle Integration

Quality DNA integrates with the SessionLifecycle GenServer to ensure automatic loading and saving:

```elixir
defmodule Prismatic.Quality.DNASessionHook do
  @moduledoc """
  Session lifecycle hook for Quality DNA persistence.
  Loads DNA at session start, saves at session end.
  """

  @behaviour PrismaticClaude.SessionHooks.Behaviour

  @impl true
  def on_session_start(_context) do
    case Prismatic.Quality.DNA.load_all() do
      {:ok, dna_map} ->
        :telemetry.execute(
          [:prismatic, :quality_dna, :loaded],
          %{app_count: map_size(dna_map)},
          %{}
        )
        {:ok, %{quality_dna: dna_map}}

      {:error, reason} ->
        {:error, {:dna_load_failed, reason}}
    end
  end

  @impl true
  def on_session_end(context) do
    dna_map = Map.get(context, :quality_dna, %{})

    Enum.each(dna_map, fn {_app, dna} ->
      Prismatic.Quality.DNA.save(dna)
    end)

    :telemetry.execute(
      [:prismatic, :quality_dna, :saved],
      %{app_count: map_size(dna_map)},
      %{}
    )

    :ok
  end
end
```

## Architecture and Implementation

### Trend Analysis Engine

Quality DNA's historical data enables sophisticated trend analysis that informs strategic quality decisions:

```elixir
defmodule Prismatic.Quality.TrendAnalyzer do
  @moduledoc """
  Analyzes Quality DNA history to identify trends, predict regressions,
  and recommend improvement priorities.
  """

  @type trend_report :: %{
    overall_trajectory: :improving | :stable | :regressing,
    domain_trends: %{atom() => :improving | :stable | :regressing},
    regression_risk: [atom()],
    improvement_opportunities: [atom()],
    predicted_score: float()
  }

  @spec analyze(Prismatic.Quality.DNA.quality_dna()) :: trend_report()
  def analyze(dna) do
    history = dna.history || []

    %{
      overall_trajectory: calculate_trajectory(history),
      domain_trends: calculate_domain_trends(dna.domains, history),
      regression_risk: identify_regression_risks(dna.domains, history),
      improvement_opportunities: find_opportunities(dna.domains),
      predicted_score: predict_next_score(history)
    }
  end

  defp calculate_trajectory(history) when length(history) < 2, do: :stable

  defp calculate_trajectory(history) do
    [latest, previous | _] = Enum.take(history, 2)

    cond do
      latest.overall_score > previous.overall_score -> :improving
      latest.overall_score < previous.overall_score -> :regressing
      true -> :stable
    end
  end

  defp identify_regression_risks(domains, history) do
    domains
    |> Enum.filter(fn {_domain, record} ->
      record.trend == :regressing or
        (record.status == :passing and recently_failed?(record, history))
    end)
    |> Enum.map(fn {domain, _} -> domain end)
  end
end
```

### Per-Application DNA Records

Each of the 99 umbrella applications maintains its own Quality DNA record. This granularity enables application-specific quality management while the aggregate view provides platform-level insights:

```json
{
  "app_name": "prismatic_perimeter",
  "overall_score": 60.0,
  "domains": {
    "dialyzer": {"status": "passing", "score": 10.0, "violations": 0},
    "credo": {"status": "passing", "score": 10.0, "violations": 0},
    "compilation": {"status": "passing", "score": 10.0, "violations": 0},
    "typespec": {"status": "passing", "score": 10.0, "violations": 0},
    "coverage": {"status": "passing", "score": 10.0, "violations": 0},
    "quality_alias": {"status": "passing", "score": 10.0, "violations": 0}
  },
  "generation": 18,
  "fitness": 0.999,
  "last_updated": "2026-02-07T14:30:00Z"
}
```

### Evolution Integration

Quality DNA feeds into the AutoEvolve and SEADF systems for data-driven evolution:

```elixir
defmodule Prismatic.Quality.EvolutionAdvisor do
  @moduledoc """
  Uses Quality DNA data to recommend evolution priorities.
  Integrates with SEADF and AutoEvolve for automated improvement.
  """

  @spec recommend_priorities(map()) :: [{atom(), atom(), float()}]
  def recommend_priorities(dna_map) do
    dna_map
    |> Enum.flat_map(fn {app, dna} ->
      dna.domains
      |> Enum.filter(fn {_domain, record} -> record.status != :passing end)
      |> Enum.map(fn {domain, record} ->
        priority = calculate_priority(record)
        {app, domain, priority}
      end)
    end)
    |> Enum.sort_by(fn {_app, _domain, priority} -> priority end, :desc)
  end

  defp calculate_priority(record) do
    base = case record.status do
      :failing -> 10.0
      :warning -> 5.0
      :unknown -> 3.0
      :passing -> 0.0
    end

    trend_modifier = case record.trend do
      :regressing -> 2.0
      :stable -> 1.0
      :improving -> 0.5
    end

    base * trend_modifier
  end
end
```

## Usage in Prismatic Platform

### Commands and Workflows

```bash
# Check current Quality DNA state
mix autoevolve status --brief

# Full DNA analysis with trends
mix autoheal.baseline

# Quality enforcement with DNA recording
mix quality.enforce_standard --json

# Standardize mix.exs across all apps (updates DNA)
mix quality.standardize_mix --apply
```

### Quality DNA Lifecycle

| Phase | Action | DNA Effect |
|-------|--------|-----------|
| Session Start | Load `.claude/quality-dna/current-state.json` | State restored |
| Pre-Command | `mix quality.gates.check --fast` | Baseline verified |
| During Work | Quality violations detected/fixed | Domains updated |
| Post-Command | `mix autoevolve.scan --quick` | Trends recalculated |
| Session End | Save updated DNA state | State persisted |

### Current Platform DNA Statistics

| Metric | Value |
|--------|-------|
| Apps with DNA records | 99/99 |
| Average quality score | 55.5/60 |
| Apps at perfect score (60/60) | 10 |
| Domains at 100% compliance | 7/8 |
| Quality generation | Gen 18 |
| Platform fitness | 0.999 |

## Best Practices

1. **Always load DNA at session start**. The SessionLifecycle hook handles this automatically, but if running outside the standard session framework, manually load DNA before making quality decisions.

2. **Record DNA after every significant quality change**. Do not wait for session end to persist DNA updates. Significant changes (CASCADE elimination, domain fixes, new app creation) should trigger immediate DNA persistence.

3. **Use trend data for prioritization**. When multiple quality improvements are possible, use DNA trend analysis to prioritize domains that are regressing or at risk over those that are stable.

4. **Maintain DNA for new applications**. When creating a new umbrella application, initialize its Quality DNA immediately. The `mix quality.enforce_standard` task handles this automatically.

5. **Review aggregate DNA periodically**. While per-app DNA is useful for tactical decisions, the aggregate platform DNA reveals systemic patterns that individual app analysis misses.

## Common Pitfalls

- **Stale DNA records**: If DNA is not updated regularly, trend analysis becomes unreliable. Ensure session hooks are functioning and DNA is persisted after every session.

- **Ignoring regression indicators**: DNA trend data showing `:regressing` status for a domain is an early warning signal. Investigate before the domain reaches failure threshold.

- **Over-relying on aggregate scores**: A platform average of 55.5/60 can mask individual applications scoring significantly below average. Always check per-app DNA alongside aggregates.

- **Not initializing DNA for new apps**: Applications without DNA records create blind spots in quality tracking. The universal quality standard enforcement handles this, but manual app creation may miss it.

## Related Concepts

- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) -- Real-time monitoring consuming DNA data
- [Quality Gates](@/glossary/quality-gates.md) -- Enforcement pipeline producing DNA state updates
- [Quality Debt](@/glossary/quality-debt.md) -- Tracked and eliminated via DNA history
- [SEADF](@/glossary/seadf.md) -- Evolution framework using DNA for improvement decisions
- [AutoEvolve](@/glossary/autoevolve.md) -- Automated evolution driven by DNA insights
- [Mycelial Network](@/glossary/mycelial-network.md) -- Pattern propagation guided by DNA insights
- [Session Discipline](@/glossary/session-discipline.md) -- Session protocol ensuring DNA persistence

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Application directory with per-app DNA

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)