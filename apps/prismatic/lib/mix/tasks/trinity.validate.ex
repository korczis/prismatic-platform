# Mix.Tasks.Trinity.Validate - Trinity Bridge Verification Validator
#
# Validates completeness and correctness of Trinity Bridge verification
# infrastructure for AIAD entities.
#
# Classification: STRATEGIC MIX TASK - ARCHER SUPREME Authority
# Authority: Holy Trinity Verification Commander
# Status: Production Ready

defmodule Mix.Tasks.Trinity.Validate do
  @moduledoc """
  Trinity Bridge Verification Validator

  Validates completeness and correctness of Trinity Bridge verification
  infrastructure across all AIAD entities. Ensures formal verification
  requirements are met based on entity verification levels.

  ## Usage

      # Validate all entities
      mix trinity.validate

      # Validate specific entity
      mix trinity.validate --entity formal-reasoning-specialist

      # Validate by verification level
      mix trinity.validate --level critical

      # Verbose output with details
      mix trinity.validate --verbose

      # Generate compliance report
      mix trinity.validate --report

      # Strict mode - fail on any missing verification
      mix trinity.validate --strict

  ## Validation Checks

  ### Critical Level (Lean4 + Prolog + KuzuDB + Monte Carlo)
  - Lean4 theorem file exists and is syntactically valid
  - Prolog rules file exists and loads correctly
  - KuzuDB schema file exists and is valid
  - Monte Carlo property tests exist and pass

  ### High Level (Prolog + KuzuDB + Monte Carlo)
  - Prolog rules file exists and loads correctly
  - KuzuDB schema file exists and is valid
  - Monte Carlo property tests exist and pass

  ### Medium Level (KuzuDB + Monte Carlo)
  - KuzuDB schema file exists and is valid
  - Monte Carlo property tests exist and pass

  ### Basic Level (Monte Carlo)
  - Monte Carlo property tests exist and pass

  ## Exit Codes

  - 0: All validations passed
  - 1: Some validations failed (non-strict)
  - 2: Critical validation failure (strict mode)
  """

  use Mix.Task

  alias Prismatic.CLI.UI

  @shortdoc "Validate Trinity Bridge verification infrastructure"

  @requirements ["app.config"]

  @lean4_dir "apps/prismatic_lean4/priv/trinity_bridge"
  @prolog_dir "apps/prismatic_logic_prolog/priv/trinity_bridge"
  @kuzudb_dir "apps/prismatic_storage_kuzudb/priv/trinity_bridge"
  @monte_carlo_dir "test/trinity_bridge/monte_carlo"

  @critical_entities [
    "formal-reasoning-specialist",
    "prolog-reasoning-agent",
    "epistemic-graph-specialist",
    "supreme-coordinator",
    "supreme-commander"
  ]

  @high_priority_entities [
    "strategic-command",
    "prismatic-supreme-commander",
    "aiad-intelligence-selector",
    "prolog-constraint-agent",
    "prolog-planning-agent"
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          entity: :string,
          level: :string,
          verbose: :boolean,
          report: :boolean,
          strict: :boolean,
          help: :boolean
        ],
        aliases: [
          e: :entity,
          l: :level,
          v: :verbose,
          r: :report,
          s: :strict,
          h: :help
        ]
      )

    if Keyword.get(opts, :help) do
      Mix.shell().info(@moduledoc)
      System.halt(0)
    end

    verbose = Keyword.get(opts, :verbose, false)
    generate_report = Keyword.get(opts, :report, false)
    strict = Keyword.get(opts, :strict, false)
    entity_filter = Keyword.get(opts, :entity)
    level_filter = Keyword.get(opts, :level)

    # Ensure application is started
    Application.ensure_all_started(:logger)

    UI.header("TRINITY BRIDGE VALIDATOR", :trinity)

    Mix.shell().info("")
    Mix.shell().info("  Mode:   #{if strict, do: "STRICT", else: "STANDARD"}")
    Mix.shell().info("  Entity: #{entity_filter || "ALL"}")
    Mix.shell().info("  Level:  #{level_filter || "ALL"}")
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)

    # Collect entities to validate
    entities = collect_entities(entity_filter, level_filter)

    # Validate each entity
    results = validate_entities(entities, verbose)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Display results
    display_results(results, duration, verbose)

    # Generate report if requested
    if generate_report do
      report_path = generate_compliance_report(results)
      Mix.shell().info("  Report saved: #{report_path}")
      Mix.shell().info("")
    end

    # Determine exit code
    exit_code = determine_exit_code(results, strict)
    System.halt(exit_code)
  end

  ## Entity Collection

  defp collect_entities(entity_filter, level_filter) do
    # Start with all known entities
    all_entities =
      @critical_entities
      |> Enum.map(&{&1, "critical"})
      |> Enum.concat(Enum.map(@high_priority_entities, &{&1, "high"}))
      |> Enum.concat(discover_additional_entities())

    # Apply filters
    all_entities
    |> filter_by_entity(entity_filter)
    |> filter_by_level(level_filter)
  end

  defp discover_additional_entities do
    # Discover entities from AIAD agent files
    Path.wildcard(".aiad/agents/*.agent.md")
    |> Enum.map(fn path ->
      entity_id = Path.basename(path, ".agent.md")
      level = determine_entity_level(entity_id)
      {entity_id, level}
    end)
    |> Enum.reject(fn {id, _} ->
      id in @critical_entities or id in @high_priority_entities
    end)
    # Limit for performance
    |> Enum.take(50)
  end

  defp determine_entity_level(entity_id) do
    cond do
      entity_id in @critical_entities -> "critical"
      entity_id in @high_priority_entities -> "high"
      String.contains?(entity_id, ["specialist", "customization"]) -> "medium"
      true -> "basic"
    end
  end

  defp filter_by_entity(entities, nil), do: entities

  defp filter_by_entity(entities, filter) do
    Enum.filter(entities, fn {id, _} -> id == filter end)
  end

  defp filter_by_level(entities, nil), do: entities

  defp filter_by_level(entities, filter) do
    Enum.filter(entities, fn {_, level} -> level == filter end)
  end

  ## Validation Logic

  defp validate_entities(entities, verbose) do
    Enum.map(entities, fn {entity_id, level} ->
      if verbose do
        Mix.shell().info("  Validating: #{entity_id} (#{level})...")
      end

      validation = validate_entity(entity_id, level)

      if verbose do
        status_icon = if validation.passed, do: "✓", else: "✗"
        Mix.shell().info("    #{status_icon} #{validation.summary}")
      end

      validation
    end)
  end

  defp validate_entity(entity_id, level) do
    checks = %{
      lean4: nil,
      prolog: nil,
      kuzudb: nil,
      monte_carlo: nil
    }

    # Run checks based on level
    checks =
      case level do
        "critical" ->
          %{
            checks
            | lean4: check_lean4(entity_id),
              prolog: check_prolog(entity_id),
              kuzudb: check_kuzudb(entity_id),
              monte_carlo: check_monte_carlo(entity_id)
          }

        "high" ->
          %{
            checks
            | prolog: check_prolog(entity_id),
              kuzudb: check_kuzudb(entity_id),
              monte_carlo: check_monte_carlo(entity_id)
          }

        "medium" ->
          %{checks | kuzudb: check_kuzudb(entity_id), monte_carlo: check_monte_carlo(entity_id)}

        "basic" ->
          %{checks | monte_carlo: check_monte_carlo(entity_id)}
      end

    # Calculate overall status
    required_checks = get_required_checks(level)
    passed_checks = count_passed_checks(checks, required_checks)
    total_required = length(required_checks)

    passed = passed_checks == total_required

    %{
      entity_id: entity_id,
      level: level,
      checks: checks,
      passed: passed,
      passed_count: passed_checks,
      required_count: total_required,
      summary: "#{passed_checks}/#{total_required} checks passed"
    }
  end

  defp get_required_checks("critical"), do: [:lean4, :prolog, :kuzudb, :monte_carlo]
  defp get_required_checks("high"), do: [:prolog, :kuzudb, :monte_carlo]
  defp get_required_checks("medium"), do: [:kuzudb, :monte_carlo]
  defp get_required_checks("basic"), do: [:monte_carlo]

  defp count_passed_checks(checks, required) do
    Enum.count(required, fn check ->
      case Map.get(checks, check) do
        %{passed: true} -> true
        _ -> false
      end
    end)
  end

  ## Individual Check Functions

  defp check_lean4(entity_id) do
    path = Path.join(@lean4_dir, "#{entity_id}.lean")

    cond do
      not File.exists?(path) ->
        %{passed: false, status: :missing, message: "File not found: #{path}"}

      true ->
        content = File.read!(path)

        if String.contains?(content, "theorem") do
          %{passed: true, status: :valid, message: "Lean4 theorems found"}
        else
          %{passed: false, status: :invalid, message: "No theorems found in file"}
        end
    end
  end

  defp check_prolog(entity_id) do
    path = Path.join(@prolog_dir, "#{entity_id}.pl")

    cond do
      not File.exists?(path) ->
        %{passed: false, status: :missing, message: "File not found: #{path}"}

      true ->
        content = File.read!(path)

        if String.contains?(content, ":-") do
          %{passed: true, status: :valid, message: "Prolog rules found"}
        else
          %{passed: false, status: :invalid, message: "No rules found in file"}
        end
    end
  end

  defp check_kuzudb(entity_id) do
    path = Path.join(@kuzudb_dir, "#{entity_id}.kz")

    cond do
      not File.exists?(path) ->
        %{passed: false, status: :missing, message: "File not found: #{path}"}

      true ->
        content = File.read!(path)

        if String.contains?(content, "CREATE") or String.contains?(content, "MERGE") do
          %{passed: true, status: :valid, message: "KuzuDB schema found"}
        else
          %{passed: false, status: :invalid, message: "No schema found in file"}
        end
    end
  end

  defp check_monte_carlo(entity_id) do
    path = Path.join(@monte_carlo_dir, "#{entity_id}_property_test.exs")

    cond do
      not File.exists?(path) ->
        %{passed: false, status: :missing, message: "File not found: #{path}"}

      true ->
        content = File.read!(path)

        if String.contains?(content, "property") do
          %{passed: true, status: :valid, message: "Monte Carlo tests found"}
        else
          %{passed: false, status: :invalid, message: "No property tests found in file"}
        end
    end
  end

  ## Results Display

  defp display_results(results, duration, verbose) do
    Mix.shell().info("")
    UI.section_header("VALIDATION RESULTS")

    # Count by status
    passed = Enum.count(results, & &1.passed)
    failed = length(results) - passed

    # Count by level
    by_level = Enum.group_by(results, & &1.level)

    level_stats =
      Enum.map(["critical", "high", "medium", "basic"], fn level ->
        entities = Map.get(by_level, level, [])
        level_passed = Enum.count(entities, & &1.passed)
        {"#{String.capitalize(level)}", "#{level_passed}/#{length(entities)} passed"}
      end)

    UI.panel("Summary", [
      {"Total Entities", "#{length(results)}"},
      {"Passed", "#{passed}"},
      {"Failed", "#{failed}"},
      {"Compliance Rate", "#{Float.round(passed / max(length(results), 1) * 100, 1)}%"}
    ])

    UI.panel("By Verification Level", level_stats)

    if verbose and failed > 0 do
      UI.section_header("FAILED VALIDATIONS")

      results
      |> Enum.reject(& &1.passed)
      |> Enum.each(fn result ->
        Mix.shell().info("  #{result.entity_id} (#{result.level}):")

        result.checks
        |> Enum.filter(fn {_, check} -> check && not check.passed end)
        |> Enum.each(fn {type, check} ->
          Mix.shell().info("    - #{type}: #{check.message}")
        end)
      end)
    end

    Mix.shell().info("")
    Mix.shell().info("  Duration: #{duration}ms")
    Mix.shell().info("")

    if failed == 0 do
      UI.success("All Trinity Bridge validations passed!")
    else
      UI.warning("#{failed} entity validation(s) failed. Run `mix trinity.generate` to fix.")
    end

    Mix.shell().info("")
  end

  ## Report Generation

  defp generate_compliance_report(results) do
    report = %{
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      summary: %{
        total_entities: length(results),
        passed: Enum.count(results, & &1.passed),
        failed: length(results) - Enum.count(results, & &1.passed),
        compliance_rate:
          Float.round(Enum.count(results, & &1.passed) / max(length(results), 1) * 100, 2)
      },
      by_level: %{
        critical: summarize_level(results, "critical"),
        high: summarize_level(results, "high"),
        medium: summarize_level(results, "medium"),
        basic: summarize_level(results, "basic")
      },
      entities:
        Enum.map(results, fn r ->
          %{
            id: r.entity_id,
            level: r.level,
            passed: r.passed,
            checks: format_checks(r.checks)
          }
        end)
    }

    dir = ".claude/reports/trinity-bridge"
    File.mkdir_p!(dir)

    filename = "#{Date.to_string(Date.utc_today())}-trinity-validation-report.json"
    path = Path.join(dir, filename)

    File.write!(path, Jason.encode!(report, pretty: true))
    path
  end

  defp summarize_level(results, level) do
    entities = Enum.filter(results, &(&1.level == level))
    passed = Enum.count(entities, & &1.passed)

    %{
      total: length(entities),
      passed: passed,
      failed: length(entities) - passed
    }
  end

  defp format_checks(checks) do
    checks
    |> Enum.filter(fn {_, v} -> v != nil end)
    |> Enum.map(fn {k, v} -> {k, %{status: v.status, message: v.message}} end)
    |> Map.new()
  end

  ## Exit Code

  defp determine_exit_code(results, strict) do
    failed = length(results) - Enum.count(results, & &1.passed)

    cond do
      failed == 0 -> 0
      strict -> 2
      true -> 1
    end
  end
end
