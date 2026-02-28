# Mix.Tasks.Quality.Trinity - Trinity Bridge Quality Domain
#
# 14th Quality Domain: Holy Trinity formal verification enforcement
# Integrates with the quality gates system for comprehensive verification.
#
# Classification: STRATEGIC MIX TASK - ARCHER SUPREME Authority
# Authority: Holy Trinity Verification Commander
# Status: Production Ready

defmodule Mix.Tasks.Quality.Trinity do
  @moduledoc """
  Trinity Bridge Quality Domain (14th Domain)

  Enforces Holy Trinity formal verification as part of the quality gates
  system. Validates that AIAD entities have appropriate verification
  infrastructure based on their verification levels.

  ## Verification Levels

  | Level | Required Components | Entities |
  |-------|---------------------|----------|
  | Critical | Lean4 + Prolog + KuzuDB + Monte Carlo | formal-*, supreme-*, epistemic-* |
  | High | Prolog + KuzuDB + Monte Carlo | strategic-*, *-commander, *-coordinator |
  | Medium | KuzuDB + Monte Carlo | *-specialist, customization-* |
  | Basic | Monte Carlo | All other entities |

  ## Usage

      # Run Trinity quality check
      mix quality.trinity

      # Strict mode - fail on any missing verification
      mix quality.trinity --strict

      # Check specific entity
      mix quality.trinity --entity formal-reasoning-specialist

      # Verbose output
      mix quality.trinity --verbose

      # Auto-generate missing verification
      mix quality.trinity --auto-generate

  ## Quality Gates Integration

  This domain integrates with `mix quality.gates` and adds Trinity Bridge
  verification to the 13 existing quality domains:

  1-13. Existing domains (Dialyzer, Credo, Compilation, etc.)
  14. **Trinity Bridge** - Formal verification coverage

  ## Exit Codes

  - 0: All Trinity verifications pass
  - 1: Some verifications missing (non-strict)
  - 2: Critical verification failure (strict mode)
  """

  use Mix.Task

  alias Prismatic.CLI.UI

  @shortdoc "Trinity Bridge quality domain (14th domain)"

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
          strict: :boolean,
          entity: :string,
          verbose: :boolean,
          auto_generate: :boolean,
          quick: :boolean,
          help: :boolean
        ],
        aliases: [
          s: :strict,
          e: :entity,
          v: :verbose,
          a: :auto_generate,
          q: :quick,
          h: :help
        ]
      )

    if Keyword.get(opts, :help) do
      Mix.shell().info(@moduledoc)
      System.halt(0)
    end

    strict = Keyword.get(opts, :strict, false)
    verbose = Keyword.get(opts, :verbose, false)
    auto_generate = Keyword.get(opts, :auto_generate, false)
    quick = Keyword.get(opts, :quick, false)
    entity_filter = Keyword.get(opts, :entity)

    # Ensure application is started
    Application.ensure_all_started(:logger)

    unless quick do
      UI.header("TRINITY BRIDGE QUALITY DOMAIN", :quality)
      Mix.shell().info("")
    end

    start_time = System.monotonic_time(:millisecond)

    # Collect and validate entities
    entities = collect_entities(entity_filter)
    initial_results = validate_entities(entities, verbose)

    # Auto-generate if requested
    results =
      if auto_generate do
        generate_missing(initial_results, verbose)
        # Re-validate after generation
        validate_entities(entities, verbose)
      else
        initial_results
      end

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Calculate metrics
    total = length(results)
    passed = Enum.count(results, & &1.passed)
    failed = total - passed
    compliance_rate = if total > 0, do: Float.round(passed / total * 100, 1), else: 100.0

    unless quick do
      display_results(results, duration, verbose)
    end

    # Output for quality gates integration
    output_quality_result(passed, failed, compliance_rate, duration, quick)

    # Exit code
    exit_code = determine_exit_code(failed, strict)
    System.halt(exit_code)
  end

  ## Entity Collection

  defp collect_entities(nil) do
    critical = Enum.map(@critical_entities, &{&1, "critical"})
    high = Enum.map(@high_priority_entities, &{&1, "high"})

    # Add discovered entities from AIAD
    discovered =
      Path.wildcard(".aiad/agents/*.agent.md")
      |> Enum.map(fn path ->
        id = Path.basename(path, ".agent.md")
        level = determine_level(id)
        {id, level}
      end)
      |> Enum.reject(fn {id, _} -> id in @critical_entities or id in @high_priority_entities end)
      # Limit for performance
      |> Enum.take(100)

    critical ++ high ++ discovered
  end

  defp collect_entities(entity_id) do
    level = determine_level(entity_id)
    [{entity_id, level}]
  end

  defp determine_level(entity_id) do
    cond do
      entity_id in @critical_entities -> "critical"
      entity_id in @high_priority_entities -> "high"
      String.contains?(entity_id, ["specialist", "customization"]) -> "medium"
      true -> "basic"
    end
  end

  ## Validation

  defp validate_entities(entities, verbose) do
    Enum.map(entities, fn {entity_id, level} ->
      if verbose do
        Mix.shell().info("  Checking: #{entity_id} (#{level})")
      end

      checks = run_checks(entity_id, level)
      passed = all_required_passed?(checks, level)

      %{
        entity_id: entity_id,
        level: level,
        checks: checks,
        passed: passed
      }
    end)
  end

  defp run_checks(entity_id, level) do
    %{
      lean4: if(level == "critical", do: check_file(@lean4_dir, "#{entity_id}.lean"), else: nil),
      prolog:
        if(level in ["critical", "high"],
          do: check_file(@prolog_dir, "#{entity_id}.pl"),
          else: nil
        ),
      kuzudb:
        if(level in ["critical", "high", "medium"],
          do: check_file(@kuzudb_dir, "#{entity_id}.kz"),
          else: nil
        ),
      monte_carlo: check_file(@monte_carlo_dir, "#{entity_id}_property_test.exs")
    }
  end

  defp check_file(dir, filename) do
    path = Path.join(dir, filename)
    File.exists?(path)
  end

  defp all_required_passed?(checks, "critical") do
    checks.lean4 == true and checks.prolog == true and
      checks.kuzudb == true and checks.monte_carlo == true
  end

  defp all_required_passed?(checks, "high") do
    checks.prolog == true and checks.kuzudb == true and checks.monte_carlo == true
  end

  defp all_required_passed?(checks, "medium") do
    checks.kuzudb == true and checks.monte_carlo == true
  end

  defp all_required_passed?(checks, "basic") do
    checks.monte_carlo == true
  end

  ## Auto-generate

  defp generate_missing(results, verbose) do
    failing = Enum.reject(results, & &1.passed)

    if verbose and Enum.any?(failing) do
      Mix.shell().info("")
      Mix.shell().info("  Auto-generating missing verification files...")
    end

    Enum.each(failing, fn result ->
      if verbose do
        Mix.shell().info("    Generating for: #{result.entity_id}")
      end

      # Call mix trinity.generate
      Mix.Task.run("trinity.generate", ["Agent", result.entity_id, "--force"])
    end)
  end

  ## Display

  defp display_results(results, duration, verbose) do
    Mix.shell().info("")
    UI.section_header("VALIDATION RESULTS")

    passed = Enum.count(results, & &1.passed)
    failed = length(results) - passed

    UI.panel("Trinity Bridge Domain (14/14)", [
      {"Total Entities", "#{length(results)}"},
      {"Compliant", "#{passed}"},
      {"Non-Compliant", "#{failed}"},
      {"Compliance Rate", "#{Float.round(passed / max(length(results), 1) * 100, 1)}%"}
    ])

    if verbose and failed > 0 do
      Mix.shell().info("")
      UI.section_header("NON-COMPLIANT ENTITIES")

      results
      |> Enum.reject(& &1.passed)
      |> Enum.take(10)
      |> Enum.each(fn r ->
        missing = get_missing_components(r.checks, r.level)
        Mix.shell().info("  #{r.entity_id} (#{r.level}): missing #{Enum.join(missing, ", ")}")
      end)
    end

    Mix.shell().info("")
    Mix.shell().info("  Duration: #{duration}ms")
    Mix.shell().info("")

    if failed == 0 do
      UI.success("Trinity Bridge quality domain: PERFECT")
    else
      UI.warning("Trinity Bridge quality domain: #{failed} entities non-compliant")
    end

    Mix.shell().info("")
  end

  defp get_missing_components(checks, level) do
    required =
      case level do
        "critical" -> [:lean4, :prolog, :kuzudb, :monte_carlo]
        "high" -> [:prolog, :kuzudb, :monte_carlo]
        "medium" -> [:kuzudb, :monte_carlo]
        "basic" -> [:monte_carlo]
      end

    Enum.filter(required, fn component ->
      Map.get(checks, component) != true
    end)
    |> Enum.map(&to_string/1)
  end

  defp output_quality_result(passed, failed, compliance_rate, duration, quick) do
    if quick do
      # Output in format compatible with quality.gates
      status = if failed == 0, do: "PERFECT", else: "VIOLATIONS"
      IO.puts("TRINITY_BRIDGE:#{status}:#{passed}:#{failed}:#{compliance_rate}:#{duration}ms")
    end
  end

  defp determine_exit_code(0, _strict), do: 0
  defp determine_exit_code(_failed, true), do: 2
  defp determine_exit_code(_failed, false), do: 1
end
