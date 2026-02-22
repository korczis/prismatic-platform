# QDP-Based Quality Enforcement Framework

**Version**: 1.0.0
**Created**: 2025-11-29
**Source**: ARCHER SUPREME COSMIC CASCADE Session + Unified Adaptive Scaling
**Classification**: QUALITY ENFORCEMENT | MANDATORY

---

## Overview

The **Quality Debt Points (QDP) Framework** provides a unified methodology for measuring, tracking, and eliminating technical debt across the Prismatic Platform. This framework enables adaptive scaling of quality enforcement based on current platform state.

## Proven Impact

| Metric | Achievement |
|--------|-------------|
| QDP Reduced | 1,524 points |
| Violations Eliminated | 762 |
| Efficiency | 9.4x vs baseline |
| Session Duration | ~4 hours |
| QDP/Hour | 381 |

---

## QDP Calculation

### Unified Formula

```
Total QDP = SUM(violation_count * violation_weight)
```

### Violation Weights

```yaml
violation_weights:
  memory_safety:
    unsafe_map_access: 2
    string_to_atom: 2
    memory_leak_risk: 2

  timing_patterns:
    process_sleep: 2
    blocking_call: 2
    timeout_violation: 2

  todo_management:
    todo_without_ticket: 2
    todo_with_ticket: 1
    fixme_without_ticket: 2
    hack_marker: 1.5

  credo_violations:
    warning: 2
    refactoring_opportunity: 1.5
    readability: 1
    consistency: 1
    design: 1.5

  compilation:
    warning: 2
    deprecated_usage: 1.5
```

### Calculation Example

```elixir
defmodule QDP.Calculator do
  @moduledoc """
  Calculate Quality Debt Points for the platform.
  """

  @weights %{
    unsafe_map_access: 2,
    todo_without_ticket: 2,
    todo_with_ticket: 1,
    credo_warning: 2,
    credo_refactoring: 1.5,
    credo_readability: 1,
    compilation_warning: 2,
    process_sleep: 2
  }

  @doc """
  Calculate total QDP from violation counts.

  ## Example

      iex> QDP.Calculator.calculate(%{
      ...>   unsafe_map_access: 666,
      ...>   todo_without_ticket: 10,
      ...>   credo_warning: 50
      ...> })
      1452

  """
  @spec calculate(map()) :: integer()
  def calculate(violations) do
    Enum.reduce(violations, 0, fn {type, count}, acc ->
      weight = Map.get(@weights, type, 1)
      acc + round(count * weight)
    end)
  end

  @doc """
  Calculate QDP reduction from session results.
  """
  @spec reduction(map(), map()) :: integer()
  def reduction(before, after) do
    calculate(before) - calculate(after)
  end
end
```

---

## Adaptive Scaling Rules

### Phase Definitions

```yaml
adaptive_scaling:
  crisis_phase:
    condition: "Total QDP > 500"
    quota: "30 QDP per session"
    strategy: "Emergency cleanup"
    focus: "High-impact, automatable violations"
    priority: P0

  aggressive_phase:
    condition: "300 < Total QDP <= 500"
    quota: "20 QDP per session"
    strategy: "Heavy elimination"
    focus: "Systematic reduction"
    priority: P1

  accelerated_phase:
    condition: "150 < Total QDP <= 300"
    quota: "15 QDP per session"
    strategy: "Fast reduction"
    focus: "Balanced approach"
    priority: P1

  standard_phase:
    condition: "75 < Total QDP <= 150"
    quota: "10 QDP per session"
    strategy: "Balanced approach"
    focus: "Sustained improvement"
    priority: P2

  final_push_phase:
    condition: "Total QDP <= 75"
    quota: "ALL remaining"
    strategy: "Zero tolerance"
    focus: "Complete elimination"
    priority: P0
```

### Phase Selection Logic

```elixir
defmodule QDP.PhaseSelector do
  @moduledoc """
  Select appropriate phase and quota based on total QDP.
  """

  @phases [
    {:crisis, 500, :infinity, 30},
    {:aggressive, 300, 500, 20},
    {:accelerated, 150, 300, 15},
    {:standard, 75, 150, 10},
    {:final_push, 0, 75, :all}
  ]

  @doc """
  Determine current phase and required quota.

  ## Example

      iex> QDP.PhaseSelector.select(450)
      {:aggressive, 20}

  """
  @spec select(integer()) :: {atom(), integer() | :all}
  def select(total_qpd) do
    {phase, _min, _max, quota} = Enum.find(@phases, fn {_, min, max, _} ->
      total_qpd > min and total_qpd <= max
    end)

    {phase, quota}
  end

  @doc """
  Get phase description for reporting.
  """
  @spec phase_description(atom()) :: String.t()
  def phase_description(:crisis), do: "CRISIS - Emergency cleanup required"
  def phase_description(:aggressive), do: "AGGRESSIVE - Heavy elimination mode"
  def phase_description(:accelerated), do: "ACCELERATED - Fast reduction"
  def phase_description(:standard), do: "STANDARD - Balanced approach"
  def phase_description(:final_push), do: "FINAL PUSH - Zero tolerance"
end
```

---

## Enforcement Protocol

### Mandatory Verification

**BEFORE marking ANY task as complete**, agents MUST:

```yaml
verification_checklist:
  step_1_scan:
    action: "Scan codebase for violations"
    commands:
      - "mix credo --strict"
      - "find . -name '*.ex' | xargs grep -n '# TODO'"
      - "mix compile --warnings-as-errors"
    output: "Violation inventory"

  step_2_calculate:
    action: "Calculate total QDP"
    method: "Apply weights to violation counts"
    output: "Total QDP value"

  step_3_determine_quota:
    action: "Determine required quota"
    method: "Apply adaptive scaling rules"
    output: "Required QDP elimination"

  step_4_select_targets:
    action: "Select elimination targets"
    criteria:
      - "High impact (2 QDP violations)"
      - "Automatable patterns"
      - "Session context relevance"
    output: "Target violation list"

  step_5_eliminate:
    action: "Implement fixes"
    method: "Apply transformation patterns"
    validation: "Per-fix compilation check"
    output: "Eliminated violations"

  step_6_verify:
    action: "Verify quality gates"
    commands:
      - "mix compile --warnings-as-errors"
      - "mix credo --strict"
      - "mix test"
    output: "Verification status"

  step_7_document:
    action: "Document elimination"
    location: ".claude/quality-debt-eliminations/"
    format: "YYYY-MM-DD-{agent}-eliminations.md"
    content:
      - "QDP baseline"
      - "Violations eliminated"
      - "QDP reduced"
      - "Efficiency metrics"

  step_8_confirm:
    action: "Confirm quota met"
    calculation: "Eliminated QDP >= Required quota"
    output: "PASS or FAIL"
```

### Enforcement Workflow

```elixir
defmodule QDP.Enforcement do
  @moduledoc """
  Enforce QDP quota requirements before task completion.
  """

  @doc """
  Execute full enforcement workflow.
  """
  def enforce_quota(session_context) do
    with {:ok, baseline} <- scan_violations(),
         {:ok, total_qpd} <- calculate_qpd(baseline),
         {:ok, {phase, quota}} <- determine_quota(total_qpd),
         {:ok, targets} <- select_targets(baseline, quota),
         {:ok, eliminated} <- eliminate_violations(targets),
         {:ok, _} <- verify_gates(),
         {:ok, _} <- document_elimination(session_context, baseline, eliminated) do
      confirm_quota_met(quota, eliminated)
    else
      {:error, reason} -> {:enforcement_failed, reason}
    end
  end

  defp scan_violations do
    credo_violations = run_credo_scan()
    todo_violations = scan_todos()
    compilation_warnings = check_compilation()

    {:ok, %{
      credo: credo_violations,
      todos: todo_violations,
      compilation: compilation_warnings
    }}
  end

  defp calculate_qpd(violations) do
    total = QDP.Calculator.calculate(violations)
    {:ok, total}
  end

  defp determine_quota(total_qpd) do
    {:ok, QDP.PhaseSelector.select(total_qpd)}
  end

  defp select_targets(violations, quota) do
    targets = violations
    |> prioritize_by_impact()
    |> filter_automatable()
    |> take_for_quota(quota)

    {:ok, targets}
  end

  defp eliminate_violations(targets) do
    results = Enum.map(targets, &apply_transformation/1)
    eliminated = Enum.filter(results, &(&1.status == :success))
    {:ok, eliminated}
  end

  defp verify_gates do
    with :ok <- verify_compilation(),
         :ok <- verify_credo(),
         :ok <- verify_tests() do
      {:ok, :gates_passed}
    end
  end

  defp document_elimination(context, baseline, eliminated) do
    report = generate_report(context, baseline, eliminated)
    write_report(report)
    {:ok, report}
  end

  defp confirm_quota_met(quota, eliminated) when is_integer(quota) do
    eliminated_qpd = QDP.Calculator.calculate(eliminated)
    if eliminated_qpd >= quota do
      {:ok, :quota_met}
    else
      {:error, {:quota_not_met, %{required: quota, eliminated: eliminated_qpd}}}
    end
  end

  defp confirm_quota_met(:all, eliminated) do
    # Final push - all remaining must be eliminated
    remaining = scan_remaining_violations()
    if remaining == 0 do
      {:ok, :quota_met}
    else
      {:error, {:quota_not_met, %{remaining: remaining}}}
    end
  end
end
```

---

## Efficiency Metrics

### Calculation Formulas

```yaml
efficiency_metrics:
  qpd_per_hour:
    formula: "QDP_reduced / hours_invested"
    target: ">100 QDP/hour"
    excellent: ">200 QDP/hour"
    legendary: ">300 QDP/hour"

  efficiency_multiplier:
    formula: "actual_eliminated / projected_eliminated"
    target: ">2x"
    excellent: ">5x"
    legendary: ">9x"

  automation_rate:
    formula: "automated_fixes / total_fixes"
    target: ">40%"
    excellent: ">60%"
    legendary: ">80%"

  regression_rate:
    formula: "regressions_introduced / total_fixes"
    target: "0%"
    acceptable: "<1%"
    failure: ">1%"
```

### Efficiency Tracking

```elixir
defmodule QDP.EfficiencyTracker do
  @moduledoc """
  Track and report QDP elimination efficiency.
  """

  defstruct [
    :session_id,
    :started_at,
    :completed_at,
    :qpd_baseline,
    :qpd_final,
    :violations_eliminated,
    :automated_count,
    :manual_count,
    :regressions
  ]

  @doc """
  Calculate efficiency metrics from session data.
  """
  def calculate_metrics(%__MODULE__{} = tracker) do
    duration_hours = DateTime.diff(tracker.completed_at, tracker.started_at) / 3600
    qpd_reduced = tracker.qpd_baseline - tracker.qpd_final
    total_fixes = tracker.automated_count + tracker.manual_count

    %{
      qpd_reduced: qpd_reduced,
      qpd_per_hour: qpd_reduced / max(duration_hours, 0.1),
      automation_rate: tracker.automated_count / max(total_fixes, 1),
      regression_rate: tracker.regressions / max(total_fixes, 1),
      duration_hours: duration_hours
    }
  end

  @doc """
  Rate efficiency level.
  """
  def rate_efficiency(metrics) do
    cond do
      metrics.qpd_per_hour >= 300 -> :legendary
      metrics.qpd_per_hour >= 200 -> :excellent
      metrics.qpd_per_hour >= 100 -> :good
      true -> :standard
    end
  end
end
```

---

## Integration with Commands

### /evolve Command Integration

```yaml
evolve_integration:
  qpd_mode:
    command: "/evolve --mode analyze --qpd-tracking"
    output:
      - "Current QDP baseline"
      - "Phase determination"
      - "Required quota"
      - "Recommended targets"

  qpd_execution:
    command: "/evolve --mode execute --qpd-quota"
    behavior:
      - "Calculate baseline QDP"
      - "Determine phase and quota"
      - "Execute eliminations"
      - "Verify quota met"
      - "Document results"

  qpd_report:
    command: "/evolve --mode report --qpd-metrics"
    output:
      - "Session efficiency metrics"
      - "QDP trend analysis"
      - "Phase progression"
      - "Recommendations"
```

### Mix Task Integration

```elixir
defmodule Mix.Tasks.Qpd.Status do
  @moduledoc """
  Display current QDP status and phase.

  Usage:
    mix qpd.status
    mix qpd.status --detailed
  """

  use Mix.Task

  @shortdoc "Display QDP status"

  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: [detailed: :boolean])

    # Calculate current QDP
    violations = scan_all_violations()
    total_qpd = QDP.Calculator.calculate(violations)
    {phase, quota} = QDP.PhaseSelector.select(total_qpd)

    IO.puts("QDP Status Report")
    IO.puts("=================")
    IO.puts("Total QDP: #{total_qpd}")
    IO.puts("Phase: #{phase |> Atom.to_string() |> String.upcase()}")
    IO.puts("Required Quota: #{format_quota(quota)}")
    IO.puts("")

    if opts[:detailed] do
      print_violation_breakdown(violations)
    end
  end

  defp format_quota(:all), do: "ALL remaining (Final Push)"
  defp format_quota(n), do: "#{n} QDP"

  defp print_violation_breakdown(violations) do
    IO.puts("Violation Breakdown:")
    Enum.each(violations, fn {type, count} ->
      weight = Map.get(QDP.Calculator.weights(), type, 1)
      qpd = round(count * weight)
      IO.puts("  #{type}: #{count} (#{qpd} QDP)")
    end)
  end
end
```

---

## Reporting

### Elimination Report Template

```markdown
# QDP Elimination Report

**Session**: [Session ID]
**Date**: [YYYY-MM-DD]
**Agent**: [Agent Name]

## Summary

| Metric | Value |
|--------|-------|
| QDP Baseline | [X] |
| QDP Final | [Y] |
| QDP Reduced | [Z] |
| Phase | [Phase] |
| Required Quota | [N] |
| Quota Met | YES/NO |

## Efficiency Metrics

| Metric | Value | Rating |
|--------|-------|--------|
| Duration | [H:MM] | - |
| QDP/Hour | [X] | [Rating] |
| Automation Rate | [X]% | [Rating] |
| Regression Rate | [X]% | [Rating] |

## Violations Eliminated

| Type | Count | QDP |
|------|-------|-----|
| [Type 1] | [N] | [QDP] |
| [Type 2] | [N] | [QDP] |
| **Total** | **[N]** | **[QDP]** |

## Files Modified

1. [file_1.ex] - [N] fixes
2. [file_2.ex] - [N] fixes

## Quality Gate Verification

- [ ] Compilation: PASS
- [ ] Credo: PASS
- [ ] Tests: PASS

## Recommendations

1. [Recommendation 1]
2. [Recommendation 2]
```

### Trend Analysis

```yaml
trend_tracking:
  metrics_tracked:
    - "Daily QDP total"
    - "Weekly QDP reduction"
    - "Phase progression"
    - "Efficiency trend"

  visualization:
    chart_type: "line"
    x_axis: "Date"
    y_axis: "Total QDP"
    annotations: "Phase boundaries"

  alerts:
    qpd_increase:
      condition: "QDP increases session over session"
      action: "Flag for review"

    efficiency_drop:
      condition: "QDP/hour < 50"
      action: "Analyze blockers"

    phase_regression:
      condition: "Phase moves backward"
      action: "Emergency review"
```

---

## Best Practices

### DO

1. **Calculate before acting** - Always know your QDP baseline
2. **Prioritize high-impact** - Focus on 2 QDP violations first
3. **Automate where possible** - Use transformation patterns
4. **Validate continuously** - Check gates after each batch
5. **Document everything** - Create elimination reports
6. **Track efficiency** - Measure QDP/hour
7. **Maintain zero regressions** - Never introduce new violations

### DON'T

1. **Skip quota verification** - Always confirm quota met
2. **Ignore phase rules** - Follow adaptive scaling
3. **Rush manual fixes** - Quality over speed
4. **Skip documentation** - Reports enable learning
5. **Ignore trends** - Watch for regression patterns
6. **Work in isolation** - Coordinate with squads

---

## Related Resources

- **Agent**: `.aiad/agents/consolidation-architect-v2.agent.md`
- **Coordination**: `.aiad/coordination/parallel-squad-deployment.md`
- **Patterns**: `.aiad/patterns/unsafe-map-access-transformations.md`
- **Policy**: `.aiad/policies/quality.md`
- **Command**: `.aiad/commands/evolve.cmd.md`

---

**Framework Version**: 1.0.0
**Enforcement Level**: MANDATORY P0
**Last Updated**: 2025-11-29

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
