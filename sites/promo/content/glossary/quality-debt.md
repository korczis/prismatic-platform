+++
title = "Quality Debt"
weight = 53
[extra]
description = "Quality Debt Points tracked, measured, and systematically eliminated"
category = "quality"
abbreviation = "QDP"
related_terms = ["quality-gates", "quality-floor-guardian", "quality-dna", "cascade-pattern", "zero-warning-policy"]
+++

## Definition and Overview

Quality Debt, measured in Quality Debt Points (QDP), is a quantitative metric system that assigns discrete numeric values to every deviation from platform quality standards. Unlike the loosely-defined concept of "technical debt" common in software engineering, QDP is rigorously specified: each violation type has a defined point value, every violation is automatically detected, and the total QDP count serves as the single canonical measure of platform quality health. The fundamental principle is that quality cannot be managed if it cannot be measured, and QDP provides that measurement with precision.

Quality Debt encompasses a broad taxonomy of violations across multiple domains: missing type specifications, static analysis warnings from Credo, Dialyzer type errors, compilation warnings, anti-pattern usage (such as `length() > 0` instead of pattern matching), unsafe map access patterns, missing `@impl` annotations, `Process.sleep` calls in non-test code, and any other deviation from the platform's codified quality standards. Each violation is categorized by domain, severity, and remediation complexity.

The Prismatic Platform has achieved complete QDP elimination -- 0 QDP across all 13 quality domains for all 90 umbrella applications. This was not a gradual reduction but a systematic campaign that eliminated 905 QDP using specialized CASCADE patterns, followed by automated prevention through pre-commit hooks that block any commit introducing new QDP. The platform now operates in a zero-debt steady state where prevention has replaced remediation as the primary quality strategy.

## Technical Deep Dive

### QDP Taxonomy

Quality Debt Points are categorized across 13 distinct quality domains, each with its own detection mechanism, severity weighting, and remediation approach:

| Domain | Detection Tool | QDP Weight | Current Count |
|--------|---------------|------------|---------------|
| Dialyzer | `mix dialyzer` | 3 per violation | 0 |
| Credo | `mix credo --strict` | 1-2 per violation | 0 |
| Compilation | `--warnings-as-errors` | 2 per warning | 0 |
| DateTime Precision | Custom analyzer | 1 per violation | 0 |
| Guard Functions | Custom analyzer | 1 per violation | 0 |
| @impl Coverage | Custom analyzer | 1 per missing | 0 |
| Memory Safety | Custom analyzer | 3 per violation | 0 |
| Performance | Benchee + custom | 2 per violation | 0 |
| Regression Prevention | Test coverage check | 3 per missing test | 0 |
| Timing Patterns | Custom analyzer | 2 per violation | 0 |
| TODO Management | Custom scanner | 1 per stale TODO | 0 |
| Typespec Coverage | Custom analyzer | 1 per missing spec | 0 |
| Unsafe Map Access | Custom analyzer | 2 per violation | 0 |

### QDP Detection Pipeline

The detection pipeline runs at multiple integration points to catch violations as early as possible:

```elixir
defmodule Prismatic.Quality.DebtDetector do
  @moduledoc """
  Detects and quantifies quality debt across all domains.
  Returns a structured report of QDP by domain, file, and severity.
  """

  @type qdp_violation :: %{
    domain: atom(),
    file: String.t(),
    line: non_neg_integer(),
    message: String.t(),
    weight: pos_integer(),
    auto_fixable: boolean()
  }

  @type qdp_report :: %{
    total_qdp: non_neg_integer(),
    by_domain: %{atom() => non_neg_integer()},
    violations: [qdp_violation()],
    timestamp: DateTime.t()
  }

  @spec scan_all() :: qdp_report()
  def scan_all do
    domains = [
      :dialyzer, :credo, :compilation, :datetime_precision,
      :guard_functions, :impl_coverage, :memory_safety,
      :performance, :regression, :timing, :todo,
      :typespec_coverage, :unsafe_map_access
    ]

    violations =
      domains
      |> Task.async_stream(&scan_domain/1, max_concurrency: System.schedulers_online())
      |> Enum.flat_map(fn {:ok, result} -> result end)

    %{
      total_qdp: Enum.sum(Enum.map(violations, & &1.weight)),
      by_domain: group_by_domain(violations),
      violations: violations,
      timestamp: DateTime.utc_now()
    }
  end

  @spec scan_domain(atom()) :: [qdp_violation()]
  def scan_domain(:unsafe_map_access) do
    # Detect map[:key] patterns that should use Map.get/3 or pattern matching
    scan_files_for_pattern(~r/\w+\[:[a-z_]+\]/, :unsafe_map_access, 2)
  end

  def scan_domain(:typespec_coverage) do
    # Detect public functions without @spec annotations
    find_unspecced_public_functions()
  end

  defp group_by_domain(violations) do
    violations
    |> Enum.group_by(& &1.domain)
    |> Map.new(fn {domain, vs} -> {domain, Enum.sum(Enum.map(vs, & &1.weight))} end)
  end
end
```

### CASCADE Pattern Elimination

The 905 QDP elimination was achieved through CASCADE patterns -- bulk fix strategies that address entire categories of violations simultaneously rather than fixing individual instances:

```elixir
defmodule Prismatic.Quality.CascadeEliminator do
  @moduledoc """
  Applies CASCADE patterns for bulk QDP elimination.
  Each pattern targets a specific violation category for mass remediation.
  """

  @type cascade_pattern ::
    :type_mismatch
    | :dead_code
    | :empty_check
    | :timer_replacement
    | :nuclear_cache

  @spec apply_cascade(cascade_pattern(), keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def apply_cascade(:type_mismatch, opts) do
    # Fix all @spec mismatches detected by Dialyzer
    files = Keyword.get(opts, :files, all_elixir_files())

    fixed_count =
      files
      |> Enum.map(&fix_type_mismatches/1)
      |> Enum.sum()

    {:ok, fixed_count}
  end

  def apply_cascade(:empty_check, opts) do
    # Replace length() > 0 with pattern matching or Enum.any?
    files = Keyword.get(opts, :files, all_elixir_files())

    fixed_count =
      files
      |> Enum.map(&replace_empty_checks/1)
      |> Enum.sum()

    {:ok, fixed_count}
  end

  def apply_cascade(:timer_replacement, opts) do
    # Replace Process.sleep with :timer or test-safe alternatives
    files = Keyword.get(opts, :files, all_elixir_files())

    fixed_count =
      files
      |> Enum.map(&replace_process_sleep/1)
      |> Enum.sum()

    {:ok, fixed_count}
  end
end
```

### Nuclear Cache Fix

One of the most critical CASCADE patterns is the Nuclear Cache fix, used when Dialyzer or compilation caches become corrupted and produce phantom QDP that do not correspond to actual code issues:

```bash
# Nuclear Cache Fix - eliminates phantom QDP from corrupted caches
rm -rf _build/dev/lib/prismatic_claude/ebin && rm -rf priv/plts/dialyzer.plt

# Then rebuild cleanly
mix compile --force && mix dialyzer --plt
```

## Architecture and Implementation

### QDP Prevention Architecture

The prevention-first architecture ensures that zero QDP is maintained through multiple enforcement layers:

```
Code Change
    |
    v
Pre-Commit Hook (Phase 1: Compilation warnings)
    |
    v
Pre-Commit Hook (Phase 2: Credo strict)
    |
    v
Pre-Commit Hook (Phase 3: QDP scan)
    |
    v
Pre-Commit Hook (Phase 4: Quality Gates)
    |
    v
CI Pipeline (Full QDP scan + Dialyzer)
    |
    v
Quality Floor Guardian (Continuous monitoring)
    |
    v
Quality DNA (Persistent state recording)
```

Each layer catches different categories of QDP, with earlier layers providing faster feedback for common violations and later layers performing deeper analysis.

### Integration with Quality DNA

Every QDP scan result is persisted to [Quality DNA](@/glossary/quality-dna.md) for cross-session tracking:

```elixir
defmodule Prismatic.Quality.DNARecorder do
  @moduledoc """
  Records QDP scan results to Quality DNA for historical tracking.
  """

  @dna_path ".claude/quality-dna/current-state.json"

  @spec record_scan(Prismatic.Quality.DebtDetector.qdp_report()) :: :ok
  def record_scan(report) do
    current_dna = load_dna()

    updated_dna =
      current_dna
      |> Map.put(:latest_scan, report)
      |> Map.update(:history, [report], fn history -> [report | Enum.take(history, 99)] end)
      |> Map.put(:trend, calculate_trend(current_dna, report))

    save_dna(updated_dna)
  end

  defp calculate_trend(previous_dna, current_report) do
    previous_total = get_in(previous_dna, [:latest_scan, :total_qdp]) || 0
    current_total = current_report.total_qdp

    cond do
      current_total < previous_total -> :improving
      current_total > previous_total -> :regressing
      true -> :stable
    end
  end
end
```

## Usage in Prismatic Platform

### Common Commands

```bash
# Full QDP scan across all domains
mix quality.gates

# Quick QDP check (fast subset for pre-commit)
mix quality.gates.check --fast

# Domain-specific scanning
mix credo --strict
mix dialyzer
mix compile --warnings-as-errors --force

# CASCADE elimination (when QDP exists)
mix quality.cascade --pattern=type_mismatch --apply
mix quality.cascade --pattern=empty_check --dry-run

# Quality enforcement standard
mix quality.enforce_standard
mix quality.enforce_standard --fix
```

### Interpreting QDP Reports

A QDP report provides actionable information for remediation:

| Field | Description | Action |
|-------|-------------|--------|
| `total_qdp` | Sum of all weighted violations | Must be 0 for commit |
| `by_domain` | QDP breakdown per quality domain | Prioritize highest-weight domains |
| `violations` | Individual violation details | Fix starting with auto-fixable items |
| `auto_fixable` | Whether CASCADE can fix it | Apply cascade patterns first |

## Best Practices

1. **Address QDP immediately upon introduction**. The pre-commit hook blocks commits with non-zero QDP, but if you encounter QDP during development, fix it before any other changes. QDP compounds rapidly if allowed to accumulate.

2. **Use CASCADE patterns for bulk elimination**. When facing multiple violations of the same type, do not fix them individually. Apply the appropriate CASCADE pattern to eliminate the entire category at once.

3. **Run the nuclear cache fix when phantom QDP appears**. If the QDP scanner reports violations that do not correspond to visible code issues, corrupted build artifacts are likely the cause.

4. **Monitor QDP trends in Quality DNA**. Even at zero QDP, track the scan frequency and domain health over time. Sudden spikes in scan duration or domain-specific warnings can indicate emerging issues before they manifest as QDP.

5. **Weight violations correctly**. Not all QDP are equal. A Dialyzer violation (weight 3) indicates a potential runtime error, while a missing TODO cleanup (weight 1) is cosmetic. Prioritize high-weight domains.

## Common Pitfalls

- **Confusing QDP with technical debt**: Technical debt is a subjective assessment of design quality. QDP is an objective, measured count of specific, codified violations. They overlap but are not synonymous.

- **Ignoring auto-fixable violations**: Many QDP can be eliminated automatically through CASCADE patterns. Manually fixing violations that have automated solutions wastes developer time.

- **Disabling pre-commit hooks to bypass QDP checks**: The platform explicitly forbids `--no-verify` flags. Bypassing QDP prevention creates a false sense of progress while degrading quality.

- **Treating zero QDP as the end goal**: Zero QDP means the platform meets current quality standards. Standards should evolve over time, adding new domains and tightening thresholds as the platform matures.

- **Batch-fixing QDP in large commits**: Each QDP fix should be an atomic commit for traceability. Batching 50 fixes into one commit makes git blame useless for understanding why specific changes were made.

## Related Concepts

- [Quality Gates](@/glossary/quality-gates.md) -- Pipeline preventing new QDP introduction
- [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) -- Autonomous monitoring for QDP regression
- [Quality DNA](@/glossary/quality-dna.md) -- Historical QDP tracking across sessions
- [CASCADE Pattern](@/glossary/cascade-pattern.md) -- Bulk fix patterns used for mass QDP elimination
- [Zero Warning Policy](@/glossary/zero-warning-policy.md) -- Compilation standard preventing warning-type QDP
- [Credo](@/glossary/credo.md) -- Static analysis tool detecting code style QDP
- [Dialyzer](@/glossary/dialyzer.md) -- Type checking tool detecting type-related QDP
- [Pre-Commit Hooks](@/glossary/pre-commit-hooks.md) -- First enforcement point blocking QDP introduction

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Commands](@/commands/_index.md) -- Quality-related command catalog

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)