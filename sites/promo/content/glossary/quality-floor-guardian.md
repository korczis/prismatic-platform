+++
title = "Quality Floor Guardian"
weight = 51
[extra]
description = "Autonomous quality monitoring system preventing score regression"
category = "quality"
related_app = "prismatic-safety"
related_terms = ["quality-gates", "quality-dna", "quality-debt", "telemetry", "autoheal", "self-healing"]
+++

## Definition and Overview

The Quality Floor Guardian is an autonomous monitoring system that continuously tracks the platform's quality score and prevents regression below defined thresholds. It operates as a sentinel process within the `prismatic_safety` application, consuming Telemetry events from across all umbrella applications and triggering progressively stronger interventions when quality metrics approach or breach defined floor levels. The Guardian embodies the principle that quality scores should only move upward -- any downward movement indicates a problem that requires immediate attention.

Traditional quality monitoring is reactive: teams discover quality degradation after it has already occurred, often during code review or CI pipeline execution. The Quality Floor Guardian inverts this model by proactively monitoring quality signals in real time, detecting degradation trends before they manifest as violations, and automatically triggering remediation actions. It operates at four enforcement levels, from passive monitoring at optimal quality through emergency commit blocking when quality degrades critically.

The Guardian is particularly important in a platform with 90 umbrella applications and 6,652 Elixir source files, where quality degradation in one application can propagate to dependent applications through shared modules, behaviours, and data contracts. By monitoring at the platform level rather than per-application, the Guardian detects cross-cutting quality issues that per-app monitoring would miss.

## Technical Deep Dive

### Four Enforcement Levels

The Guardian operates at four progressively stronger enforcement levels based on the platform quality score:

| Level | Score Range | Response | Automation |
|-------|------------|----------|------------|
| OPTIMAL | 100-99% | Monitor only | Passive observation, trend logging |
| WARNING | 98-99% | Alert + investigate | Telemetry alert, investigation trigger |
| CRITICAL | 95-98% | Auto-evolution trigger | SEADF healing, AutoEvolve activation |
| EMERGENCY | Below 95% | Block commits + escalate | Pre-commit block, L4 Supreme escalation |

Each level transition emits Telemetry events that other systems can observe:

```elixir
defmodule PrismaticSafety.QualityFloorGuardian do
  @moduledoc """
  Autonomous quality monitoring system with four enforcement levels.
  Prevents quality score regression through progressive intervention.
  """

  use GenServer

  require Logger

  @optimal_threshold 99
  @warning_threshold 98
  @critical_threshold 95

  @type enforcement_level :: :optimal | :warning | :critical | :emergency
  @type quality_state :: %{
    current_score: float(),
    enforcement_level: enforcement_level(),
    last_check: DateTime.t(),
    trend: :improving | :stable | :regressing,
    risk_patterns: [risk_pattern()],
    intervention_history: [intervention()]
  }

  @type risk_pattern :: %{
    pattern: atom(),
    file: String.t(),
    line: non_neg_integer(),
    severity: :low | :medium | :high | :critical
  }

  @type intervention :: %{
    level: enforcement_level(),
    action: atom(),
    timestamp: DateTime.t(),
    result: :resolved | :escalated | :pending
  }

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # Subscribe to quality-related telemetry events
    attach_telemetry_handlers()
    schedule_periodic_check()

    {:ok, initial_state()}
  end

  @impl true
  def handle_info(:periodic_check, state) do
    new_state = perform_quality_check(state)
    schedule_periodic_check()
    {:noreply, new_state}
  end

  defp perform_quality_check(state) do
    current_score = calculate_current_score()
    new_level = determine_enforcement_level(current_score)
    risk_patterns = detect_risk_patterns()

    if new_level != state.enforcement_level do
      handle_level_transition(state.enforcement_level, new_level, current_score)
    end

    %{state |
      current_score: current_score,
      enforcement_level: new_level,
      last_check: DateTime.utc_now(),
      trend: calculate_trend(state, current_score),
      risk_patterns: risk_patterns
    }
  end

  defp determine_enforcement_level(score) do
    cond do
      score >= @optimal_threshold -> :optimal
      score >= @warning_threshold -> :warning
      score >= @critical_threshold -> :critical
      true -> :emergency
    end
  end

  defp handle_level_transition(old_level, new_level, score) do
    :telemetry.execute(
      [:prismatic, :quality_floor, :level_change],
      %{score: score},
      %{from: old_level, to: new_level}
    )

    case new_level do
      :warning -> trigger_investigation(score)
      :critical -> trigger_auto_evolution(score)
      :emergency -> trigger_emergency_response(score)
      :optimal -> log_optimal_status(score)
    end
  end
end
```

### Risk Pattern Detection

The Guardian actively scans for known risk patterns that historically precede quality degradation:

```elixir
defmodule PrismaticSafety.RiskPatternDetector do
  @moduledoc """
  Detects code patterns that historically precede quality regression.
  Each pattern has a severity level and recommended remediation.
  """

  @risk_patterns [
    %{
      name: :length_gt_zero,
      pattern: ~r/length\(\w+\)\s*>\s*0/,
      severity: :medium,
      description: "length() > 0 anti-pattern, use pattern matching or Enum.any?",
      remediation: "Replace with match?([_ | _], list) or Enum.any?(list)"
    },
    %{
      name: :process_sleep,
      pattern: ~r/Process\.sleep/,
      severity: :high,
      description: "Process.sleep in non-test code introduces non-determinism",
      remediation: "Use :timer module or message-based synchronization"
    },
    %{
      name: :missing_spec,
      pattern: ~r/def\s+\w+\([^)]*\)\s+do(?!\n\s*@spec)/,
      severity: :medium,
      description: "Public function without @spec annotation",
      remediation: "Add @spec annotation with proper type signatures"
    },
    %{
      name: :unsafe_map_access,
      pattern: ~r/\w+\[:[a-z_]+\]/,
      severity: :medium,
      description: "Direct map key access without default or pattern match",
      remediation: "Use Map.get/3 with default or pattern matching"
    },
    %{
      name: :high_risk_file_modification,
      pattern: :file_based,
      severity: :high,
      description: "Modification to supervision tree, configuration, or release files",
      remediation: "Requires additional review and testing"
    }
  ]

  @spec scan_file(String.t()) :: [risk_pattern()]
  def scan_file(file_path) do
    content = File.read!(file_path)

    @risk_patterns
    |> Enum.filter(fn pattern -> pattern.pattern != :file_based end)
    |> Enum.flat_map(fn pattern ->
      case Regex.scan(pattern.pattern, content, return: :index) do
        [] -> []
        matches ->
          Enum.map(matches, fn [{offset, _length} | _] ->
            line = count_lines(content, offset)
            %{pattern: pattern.name, file: file_path, line: line, severity: pattern.severity}
          end)
      end
    end)
  end
end
```

### Auto-Evolution Trigger

When the quality score enters CRITICAL range, the Guardian automatically activates the SEADF healing subsystem:

```elixir
defmodule PrismaticSafety.AutoEvolutionTrigger do
  @moduledoc """
  Triggers automatic evolution and healing when quality
  scores enter CRITICAL or EMERGENCY ranges.
  """

  @spec trigger_healing(float(), enforcement_level()) :: {:ok, term()} | {:error, term()}
  def trigger_healing(score, :critical) do
    Logger.warning("Quality Floor Guardian: CRITICAL level at #{score}%. Triggering auto-heal.")

    with {:ok, baseline} <- run_mix_task("autoheal.baseline"),
         {:ok, scan} <- run_mix_task("autoevolve.scan", ["--quick"]),
         {:ok, cycle} <- run_mix_task("autoheal.cycle") do
      {:ok, %{baseline: baseline, scan: scan, cycle: cycle}}
    end
  end

  def trigger_healing(score, :emergency) do
    Logger.error("Quality Floor Guardian: EMERGENCY level at #{score}%. Blocking commits.")

    # Block commits by writing emergency flag
    File.write!(".quality-emergency", "#{score}")

    # Trigger full evolution
    with {:ok, mega} <- run_mix_task("autoevolve.mega") do
      {:ok, %{mega: mega, commits_blocked: true}}
    end
  end
end
```

## Architecture and Implementation

### Telemetry Integration

The Guardian subscribes to multiple Telemetry event streams across the platform:

| Event Path | Source | Purpose |
|-----------|--------|---------|
| `[:prismatic, :compilation, :warning]` | Mix compiler | Compilation warning detection |
| `[:prismatic, :credo, :violation]` | Credo analysis | Static analysis violation tracking |
| `[:prismatic, :dialyzer, :error]` | Dialyzer | Type violation monitoring |
| `[:prismatic, :test, :failure]` | ExUnit | Test failure detection |
| `[:prismatic, :quality_dna, :saved]` | Quality DNA | DNA update coordination |
| `[:prismatic, :session_lifecycle, :*]` | SessionLifecycle | Session boundary awareness |

### Emergency Response Protocol

When quality drops below 95%, the Guardian activates emergency protocols:

1. **Immediate commit blocking**: Writes a flag file that pre-commit hooks check before allowing any commit
2. **L4 Supreme escalation**: Emits a high-priority Telemetry event triggering Supreme Commander notification
3. **Full AutoEvolve mega cycle**: Runs the most comprehensive evolution and healing pipeline
4. **Incident logging**: Records the emergency event with full diagnostic context for post-mortem analysis

### Predictive Quality Monitoring

Beyond reactive threshold monitoring, the Guardian performs predictive analysis:

```elixir
defmodule PrismaticSafety.PredictiveMonitor do
  @moduledoc """
  Predicts quality score trajectory based on recent changes
  and risk pattern accumulation.
  """

  @spec predict_regression_risk(quality_state()) :: float()
  def predict_regression_risk(state) do
    pattern_risk = calculate_pattern_risk(state.risk_patterns)
    trend_risk = calculate_trend_risk(state.trend)
    velocity_risk = calculate_velocity_risk(state)

    min(1.0, pattern_risk + trend_risk + velocity_risk)
  end

  defp calculate_pattern_risk(patterns) do
    patterns
    |> Enum.map(fn p ->
      case p.severity do
        :critical -> 0.3
        :high -> 0.15
        :medium -> 0.05
        :low -> 0.01
      end
    end)
    |> Enum.sum()
    |> min(0.5)
  end
end
```

## Usage in Prismatic Platform

### Monitoring Commands

```bash
# Check Quality Floor Guardian status
mix quality.gates

# View current enforcement level
mix autoheal.baseline

# Check for risk patterns
mix quality.enforce_standard

# View quality trend
mix autoevolve status --brief
```

### Current Platform Status

| Metric | Value |
|--------|-------|
| Quality Score | 100/100 |
| Enforcement Level | OPTIMAL |
| Risk Patterns Detected | 0 |
| Quality Domains | 13/13 passing |
| Guardian Uptime | Continuous |

## Best Practices

1. **Never disable the Guardian for convenience**. The Guardian exists to protect quality investments. Disabling it, even temporarily, creates windows where regression can occur undetected.

2. **Investigate WARNING level immediately**. Do not wait for CRITICAL. WARNING indicates quality is trending downward and early intervention is far cheaper than emergency recovery.

3. **Review risk patterns proactively**. The Guardian detects patterns that historically precede regressions. Addressing risk patterns before they cause QDP prevents the enforcement level from ever degrading.

4. **Monitor Telemetry events from the Guardian**. Build dashboards and alerts around Guardian Telemetry events to maintain awareness of quality health across the team.

5. **Test the emergency response path**. Periodically verify that the EMERGENCY response protocol works correctly -- that commits are actually blocked and escalation reaches the right recipients.

## Common Pitfalls

- **Ignoring WARNING-level alerts**: The most common failure mode. WARNING means quality is between 98-99%, which seems acceptable but represents a trajectory toward failure if unchecked.

- **Confusing Guardian monitoring with Quality Gates enforcement**: The Guardian monitors continuously; Quality Gates enforce at commit time. They complement each other but serve different functions.

- **Not updating risk pattern definitions**: The Guardian's risk patterns are static unless updated. New anti-patterns or vulnerability categories must be added as they are discovered.

- **Over-relying on OPTIMAL status**: A 100/100 score with zero risk patterns does not mean quality improvement is done. It means current standards are met -- standards should evolve.

## Related Concepts

- [Quality Gates](@/glossary/quality-gates.md) -- Enforcement pipeline monitored by the Guardian
- [Quality DNA](@/glossary/quality-dna.md) -- Cross-session quality state persistence
- [Quality Debt](@/glossary/quality-debt.md) -- Tracked debt points monitored for regression
- [Telemetry](@/glossary/telemetry.md) -- Event system powering Guardian real-time monitoring
- [SEADF](@/glossary/seadf.md) -- Evolution framework triggered by Guardian alerts
- [Self-Healing](@/glossary/self-healing.md) -- Automated remediation activated by the Guardian
- [AutoHeal](@/glossary/autoheal.md) -- Healing subsystem invoked during CRITICAL/EMERGENCY levels

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Apps](@/apps/_index.md) -- Application directory including prismatic_safety

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)