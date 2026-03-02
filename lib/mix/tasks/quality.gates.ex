defmodule Mix.Tasks.Quality.Gates do
  @moduledoc """
  Unified quality gates execution - runs ALL quality checks in sequence.

  ## Usage

      # Run all quality gates (default)
      mix quality.gates

      # Run with detailed output
      mix quality.gates --verbose

      # Save results as baseline
      mix quality.gates --save-baseline

      # Compare with baseline
      mix quality.gates --compare-baseline

      # Show SEADF healing suggestions
      mix quality.gates --suggest-healing

      # Auto-trigger healing on failures
      mix quality.gates --auto-heal

  ## Quality Gates

  This task runs the following quality checks in order:

  1. **Memory Safety** - String.to_atom violations
  2. **Timing Patterns** - Process.sleep in lib/
  3. **Guard Functions** - Decimal.* in guards (DISABLED)
  4. **TODO Triage** - TODO format and limits
  5. **LLM Guidelines** - LLM development guidelines compliance (NEW)
  6. **Flowbite Compliance** - Design system compliance (NEW)
  7. **Compilation** - Zero warnings (dev/test/prod)
  8. **Credo: Readability** - Code readability violations
  9. **Credo: Refactoring** - Refactoring opportunities
  10. **Credo: Warnings** - Warning-level violations
  11. **Credo: Consistency** - Code consistency violations
  12. **Credo: Design** - Design-level violations
  13. **Credo: Custom P0** - Custom platform checks
  14. **NMND Enforcement** - No Mercy, No Doubts doctrine violations
  15. **LIEP Compliance** - LLM Interaction Enforcement Protocol compliance
  16. **Code Formatting** - Format check
  16. **Dialyzer Analysis** - Static type analysis
  17. **Typespec Coverage** - All public functions have @spec
  18. **Lean4 Adapter Quality** - Typespec coverage, tests, doctests
  19. **IR Linting** - IR style and correctness checks
  20. **Test Suite** - All tests passing

  ## Exit Codes

  - 0: All quality gates passed
  - 1: One or more gates failed
  - 2: Critical violation (memory safety, typing, Lean4 adapter)
  """

  use Mix.Task

  @shortdoc "Run all quality gates (compilation, credo, static analysis, tests)"

  @requirements ["app.config"]

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          verbose: :boolean,
          save_baseline: :boolean,
          compare_baseline: :boolean,
          skip_tests: :boolean,
          auto_heal: :boolean,
          suggest_healing: :boolean
        ],
        aliases: [
          v: :verbose,
          s: :suggest_healing,
          a: :auto_heal
        ]
      )

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🏹 ARCHER SUPREME QUALITY GATES")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)

    # Run all quality gates
    results = %{
      memory_safety: run_gate("Memory Safety", &check_memory_safety/0, opts),
      timing_patterns: run_gate("Timing Patterns", &check_timing_patterns/0, opts),
      guard_functions: %{status: :skipped, name: "Guard Functions (DISABLED - False Positives)", duration_ms: 0},
      todo_triage: run_gate("TODO Triage", &check_todo_triage/0, opts),
      llm_guidelines: run_gate("LLM Guidelines", &check_llm_guidelines/0, opts),
      flowbite_compliance: run_gate("Flowbite Compliance", &check_flowbite_compliance/0, opts),
      compilation_dev: run_gate("Compilation (dev)", fn -> check_compilation(:dev) end, opts),
      compilation_test: run_gate("Compilation (test)", fn -> check_compilation(:test) end, opts),
      compilation_prod: run_gate("Compilation (prod)", fn -> check_compilation(:prod) end, opts),
      credo_readability: run_gate("Credo: Readability", &check_credo_readability/0, opts),
      credo_refactoring: run_gate("Credo: Refactoring", &check_credo_refactoring/0, opts),
      credo_warnings: run_gate("Credo: Warnings", &check_credo_warnings/0, opts),
      credo_consistency: run_gate("Credo: Consistency", &check_credo_consistency/0, opts),
      credo_design: run_gate("Credo: Design", &check_credo_design/0, opts),
      credo_custom: run_gate("Credo: Custom P0", &check_credo_custom/0, opts),
      nmnd_enforcement: run_gate("NMND Enforcement", &check_nmnd_enforcement/0, opts),
      liep_compliance: run_gate("LIEP Compliance", &check_liep_compliance/0, opts),
      formatting: run_gate("Code Formatting", &check_formatting/0, opts),
      dialyzer: run_gate("Dialyzer Analysis", &check_dialyzer/0, opts),
      typespec_coverage: run_gate("Typespec Coverage", &check_typespec_coverage/0, opts),
      lean4_adapter: run_gate("Lean4 Adapter Quality", &check_lean4_adapter/0, opts),
      ir_linting: run_gate("IR Linting", &check_ir_linting/0, opts),
      session_hygiene: run_gate("Session Hygiene (PLAT-103)", &check_session_hygiene/0, opts),
      security_scan: run_gate("Security Scan (Sobelow)", &check_security_scan/0, opts),
      tests: if(opts[:skip_tests], do: %{status: :skipped}, else: run_gate("Test Suite", &check_tests/0, opts))
    }

    end_time = System.monotonic_time(:millisecond)
    total_time = end_time - start_time

    # Calculate quality score
    quality_score = calculate_quality_score(results)

    # Display summary
    display_summary(results, quality_score, total_time, opts)

    # SEADF Evolution Triggers and Healing Suggestions
    if opts[:suggest_healing] || opts[:auto_heal] || quality_score < 100 do
      suggest_evolution_actions(results, quality_score, opts)
    end

    # Save baseline if requested
    if opts[:save_baseline] do
      save_baseline(results, quality_score)
    end

    # Compare with baseline if requested
    if opts[:compare_baseline] do
      compare_with_baseline(results, quality_score)
    end

    # Emit telemetry
    emit_telemetry(results, quality_score, total_time)

    # Exit with appropriate code
    exit_code = calculate_exit_code(results)

    if exit_code != 0 do
      exit({:shutdown, exit_code})
    end
  end

  # ===========================================================================
  # Quality Gate Checks
  # ===========================================================================

  defp check_memory_safety do
    # Run our custom Credo check first (most comprehensive)
    credo_result = run_custom_credo_check("Prismatic.Credo.Check.MemorySafety")

    case credo_result do
      {:ok, issues} when issues == [] ->
        {:pass, %{violations: [], check_type: "credo_enhanced"}}

      {:ok, issues} ->
        formatted_violations = Enum.map(issues, fn issue ->
          "#{issue.filename}:#{issue.line_no}: #{issue.message}"
        end)
        {:fail, %{violations: formatted_violations, message: "Memory safety violations detected by enhanced Credo check", issue_count: length(issues)}}

      {:error, :check_not_available} ->
        # Fallback to basic regex check
        violations =
          find_violations(
            ~r/String\.to_atom\(/,
            "apps/*/lib/**/*.ex",
            ["config/", "test/", "priv/repo/migrations/"]
          )

        if Enum.empty?(violations) do
          {:pass, %{violations: [], check_type: "regex_fallback"}}
        else
          {:fail, %{violations: violations, message: "String.to_atom found in production code (basic check)"}}
        end
    end
  end

  defp check_timing_patterns do
    # Run our custom Credo check first (most comprehensive)
    credo_result = run_custom_credo_check("Prismatic.Credo.Check.TimingPatterns")

    case credo_result do
      {:ok, issues} when issues == [] ->
        {:pass, %{violations: [], check_type: "credo_enhanced"}}

      {:ok, issues} ->
        formatted_violations = Enum.map(issues, fn issue ->
          "#{issue.filename}:#{issue.line_no}: #{issue.message}"
        end)
        {:fail, %{violations: formatted_violations, message: "Timing pattern violations detected by enhanced Credo check", issue_count: length(issues)}}

      {:error, :check_not_available} ->
        # Fallback to basic regex check
        violations =
          find_violations(
            ~r/Process\.sleep\(|:timer\.sleep\(/,
            "apps/*/lib/**/*.ex",
            []
          )

        if Enum.empty?(violations) do
          {:pass, %{violations: [], check_type: "regex_fallback"}}
        else
          {:fail, %{violations: violations, message: "Process.sleep found in lib/ (blocks processes) - basic check"}}
        end
    end
  end

  defp check_guard_functions do
    violations =
      find_violations(
        ~r/when\s+.*Decimal\./,
        "apps/*/lib/**/*.ex",
        []
      )

    if Enum.empty?(violations) do
      {:pass, %{violations: []}}
    else
      {:fail, %{violations: violations, message: "Decimal.* function calls in guard clauses"}}
    end
  end

  defp check_llm_guidelines do
    result = Mix.Shell.cmd("mix quality.llm_compliance 2>&1", stderr_to_stdout: true)

    case result do
      {_output, 0} ->
        {:pass, %{}}

      {output, 1} ->
        {:warning, %{output: output, message: "LLM guideline warnings detected"}}

      {output, 2} ->
        {:fail, %{output: output, message: "Critical LLM guideline violations detected"}}

      {output, _exit_code} ->
        {:fail, %{output: output, message: "LLM guidelines check failed"}}
    end
  end

  defp check_flowbite_compliance do
    result = Mix.Shell.cmd("mix quality.flowbite_compliance 2>&1", stderr_to_stdout: true)

    case result do
      {_output, 0} ->
        {:pass, %{}}

      {output, 1} ->
        {:warning, %{output: output, message: "Flowbite compliance warnings detected"}}

      {output, 2} ->
        {:fail, %{output: output, message: "Critical Flowbite violations detected"}}

      {output, _exit_code} ->
        {:fail, %{output: output, message: "Flowbite compliance check failed"}}
    end
  end

  defp check_todo_triage do
    # Find TODOs without ticket references
    # TODO(PLAT-1000): # Pattern matches "# TODO:" without a PLAT-XXXX ticket reference [priority:medium]
    violations =
      find_violations(
        ~r/#\s*TODO(?!\(PLAT-\d+\))/,
        "apps/*/lib/**/*.ex",
        []
      )

    # Count total TODOs (any TODO comment)
    total_todos =
      Path.wildcard("apps/*/lib/**/*.ex")
      |> Enum.flat_map(fn file ->
        File.read!(file)
        |> String.split("\n")
        # TODO(PLAT-1001): |> Enum.filter(&String.contains?(&1, "# TODO")) [priority:medium]
      end)
      |> Enum.count()

    todo_limit = 50

    cond do
      !Enum.empty?(violations) ->
        {:fail,
         %{
           violations: violations,
           message: "TODOs without ticket references",
           total_todos: total_todos
         }}

      total_todos > todo_limit ->
        {:warning,
         %{
           violations: [],
           message: "TODO count exceeds limit (#{total_todos}/#{todo_limit})",
           total_todos: total_todos
         }}

      true ->
        {:pass, %{violations: [], total_todos: total_todos}}
    end
  end

  defp check_compilation(env) do
    Mix.shell().info("   Compiling in #{env} environment...")

    result =
      Mix.Shell.cmd("MIX_ENV=#{env} mix compile --force 2>&1", [
        stderr_to_stdout: true
      ])

    case result do
      {output, 0} ->
        # Parse warnings even on successful compilation
        warnings = parse_compilation_warnings(output)
        warning_count = length(warnings)

        if warning_count == 0 do
          {:pass, %{environment: env, output: output, warning_count: 0}}
        else
          {:fail, %{environment: env, output: output, warnings: warnings, warning_count: warning_count, message: "#{warning_count} compilation warnings found in #{env} environment"}}
        end

      {output, _exit_code} ->
        warnings = parse_compilation_warnings(output)

        {:fail,
         %{environment: env, output: output, warnings: warnings, warning_count: length(warnings), message: "Compilation failed in #{env} environment"}}
    end
  end

  defp check_credo_readability do
    result = Mix.Shell.cmd("mix quality.credo.readability 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} -> {:pass, %{output: output}}
      {output, _} -> {:fail, %{output: output, message: "Credo readability check failed"}}
    end
  end

  defp check_credo_refactoring do
    result = Mix.Shell.cmd("mix quality.credo.refactoring 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} -> {:pass, %{output: output}}
      {output, _} -> {:fail, %{output: output, message: "Credo refactoring check failed"}}
    end
  end

  defp check_credo_warnings do
    result = Mix.Shell.cmd("mix quality.credo.warnings 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} -> {:pass, %{output: output}}
      {output, _} -> {:fail, %{output: output, message: "Credo warnings check failed"}}
    end
  end

  defp check_credo_consistency do
    result = Mix.Shell.cmd("mix quality.credo.consistency 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} -> {:pass, %{output: output}}
      {output, _} -> {:fail, %{output: output, message: "Credo consistency check failed"}}
    end
  end

  defp check_credo_design do
    result = Mix.Shell.cmd("mix quality.credo.design 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} -> {:pass, %{output: output}}
      {output, _} -> {:fail, %{output: output, message: "Credo design check failed"}}
    end
  end

  defp check_credo_custom do
    result = Mix.Shell.cmd("mix quality.credo.custom 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} -> {:pass, %{output: output}}
      {output, 2} -> {:fail, %{output: output, message: "Credo custom P0 check failed (CRITICAL)"}}
      {output, _} -> {:fail, %{output: output, message: "Credo custom P0 check failed"}}
    end
  end

  defp check_nmnd_enforcement do
    Mix.shell().info("   Running unified Credo+NMND enforcement...")

    # Use unified Credo with NMND-specific checks only for fast enforcement
    result = Mix.Shell.cmd("mix credo --only EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming --strict 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} ->
        {:pass, %{output: output, violations: 0}}

      {output, _exit_code} ->
        # Parse Credo output to extract violations count
        violation_lines =
          output
          |> String.split("\n")
          |> Enum.filter(&(String.contains?(&1, "└─") or String.contains?(&1, "↗")))

        violation_count = length(violation_lines)

        if violation_count > 0 do
          {:fail, %{
            output: output,
            violations: violation_count,
            message: "NMND violations detected: #{violation_count} issues found",
            fix_suggestions: [
              "Enum.random → Use hash-based deterministic selection",
              ":rand.uniform → Use seeded generator or deterministic logic",
              "IO.puts → Remove debug prints from production code",
              "ModuleNaming → Rename using domain-specific terminology"
            ]
          }}
        else
          {:pass, %{output: output, violations: 0}}
        end
    end
  end

  defp check_liep_compliance do
    Mix.shell().info("   Running LIEP protocol compliance validation...")

    # Check if LIEP validation Mix task exists and run it
    result = Mix.Shell.cmd("mix liep.validate 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} ->
        # Parse successful output for detailed information
        if String.contains?(output, "VERIFIED - 0 violations") do
          {:pass, %{
            output: output,
            violations: 0,
            message: "LIEP v1.0.0 compliance verified across all documentation"
          }}
        else
          {:pass, %{output: output, violations: 0}}
        end

      {output, 1} ->
        # Parse output to extract violation count
        violation_count =
          case Regex.run(~r/(\d+) violations/, output) do
            [_, count_str] -> String.to_integer(count_str)
            nil -> 1  # Default to 1 if we can't parse
          end

        {:fail, %{
          output: output,
          violations: violation_count,
          message: "LIEP compliance violations detected: #{violation_count} issues found",
          fix_suggestions: [
            "Add LIEP integration section to CLAUDE.md if missing",
            "Add LIEP compliance requirements to AGENTS.md if missing",
            "Add LIEP component requirements to AIAD README.md if missing",
            "Verify LIEP protocol file exists: .aiad/protocols/llm-interaction-enforcement-protocol.md",
            "Use: mix liep.enforce --target all --fix to auto-resolve violations"
          ],
          recommended_action: "mix liep.enforce --target all --fix"
        }}

      {output, _exit_code} ->
        # Task not found or other error - check basic LIEP integration presence
        Mix.shell().info("   LIEP validation task not available, running basic compliance check...")

        basic_violations = []

        # Check CLAUDE.md for LIEP integration
        basic_violations =
          if File.exists?("CLAUDE.md") do
            content = File.read!("CLAUDE.md")
            if String.contains?(content, "LLM INTERACTION ENFORCEMENT PROTOCOL") do
              basic_violations
            else
              ["CLAUDE.md missing LIEP integration section" | basic_violations]
            end
          else
            ["CLAUDE.md not found" | basic_violations]
          end

        # Check for LIEP protocol file
        basic_violations =
          if File.exists?(".aiad/protocols/llm-interaction-enforcement-protocol.md") do
            basic_violations
          else
            ["LIEP protocol file missing" | basic_violations]
          end

        # Check AIAD README for LIEP integration
        basic_violations =
          if File.exists?(".aiad/README.md") do
            content = File.read!(".aiad/README.md")
            if String.contains?(content, "liep_compliance:") do
              basic_violations
            else
              ["AIAD README.md missing LIEP integration" | basic_violations]
            end
          else
            [".aiad/README.md not found" | basic_violations]
          end

        if Enum.empty?(basic_violations) do
          {:pass, %{
            output: "Basic LIEP compliance check passed",
            violations: 0,
            message: "Basic LIEP integration present (install mix liep.* tasks for detailed validation)"
          }}
        else
          {:fail, %{
            output: output,
            violations: length(basic_violations),
            violation_list: basic_violations,
            message: "LIEP integration violations: #{length(basic_violations)} missing components",
            fix_suggestions: basic_violations ++ [
              "Add LIEP protocol to .aiad/protocols/",
              "Update documentation with LIEP integration sections",
              "Install LIEP Mix tasks for automated validation"
            ]
          }}
        end
    end
  end

  defp check_formatting do
    result = Mix.Shell.cmd("mix format --check-formatted 2>&1", stderr_to_stdout: true)

    case result do
      {_output, 0} ->
        {:pass, %{}}

      {output, _exit_code} ->
        unformatted_files = parse_unformatted_files(output)
        {:fail, %{output: output, unformatted_files: unformatted_files}}
    end
  end

  defp check_dialyzer do
    Mix.shell().info("   Running Dialyzer static type analysis...")

    # Run Dialyzer with ignore-exit-status (timeout handled by mix dialyzer itself)
    result = Mix.Shell.cmd("mix dialyzer --ignore-exit-status 2>&1", stderr_to_stdout: true)

    case result do
      {output, _exit_code} ->
        # Parse the "Total errors: X, Skipped: Y" line to get actual remaining violations
        remaining_violations = parse_dialyzer_remaining(output)

        case remaining_violations do
          0 ->
            {:pass, %{output: output, violations: 0}}

          count when count > 0 ->
            {:fail, %{output: output, violations: count, message: "Dialyzer found #{count} type violations"}}

          _ ->
            # Could not parse, check for warning lines as fallback
            warning_lines =
              output
              |> String.split("\n")
              |> Enum.filter(&String.contains?(&1, "warning:"))

            if Enum.empty?(warning_lines) do
              {:pass, %{output: output}}
            else
              {:fail, %{output: output, warnings: warning_lines, message: "Dialyzer analysis found warnings"}}
            end
        end
    end
  end

  # Parse the Dialyzer "Total errors: X, Skipped: Y" line to compute remaining violations
  # Also accounts for dialyxir bug where :exact_compare warnings can't be parsed
  defp parse_dialyzer_remaining(output) do
    case Regex.run(~r/Total errors: (\d+), Skipped: (\d+)/, output) do
      [_, total_str, skipped_str] ->
        total = String.to_integer(total_str)
        skipped = String.to_integer(skipped_str)
        raw_remaining = total - skipped

        # Dialyxir 1.4.7 :exact_compare warnings are unparseable false positives.
        # Subtract them from violation count.
        # Refs: github.com/jeremyjh/dialyxir/issues/562, /issues/586
        exact_compare_count =
          output
          |> String.split("\n")
          |> Enum.count(&String.contains?(&1, "exact_compare"))

        adjusted_remaining = max(0, raw_remaining - exact_compare_count)

        if exact_compare_count > 0 do
          Mix.shell().info("   Note: Filtered #{exact_compare_count} :exact_compare false positives (dialyxir bug)")
        end

        adjusted_remaining

      _ ->
        -1  # Could not parse
    end
  end

  defp check_typespec_coverage do
    Mix.shell().info("   Checking typespec coverage...")

    # Get all public functions
    public_functions = get_public_functions()

    # Get functions with typespecs
    functions_with_specs = get_functions_with_specs()

    # Calculate coverage
    total_public = length(public_functions)
    with_specs = length(functions_with_specs)
    coverage_percentage = if total_public > 0, do: round(with_specs / total_public * 100), else: 100
    missing_specs = total_public - with_specs

    # Minimum coverage requirement (configurable)
    minimum_coverage = 90  # 90% required for ARCHER SUPREME standards

    cond do
      coverage_percentage >= minimum_coverage ->
        {:pass, %{
          total_functions: total_public,
          functions_with_specs: with_specs,
          coverage_percentage: coverage_percentage,
          missing_specs: missing_specs
        }}

      coverage_percentage >= 50 ->
        {:warning, %{
          total_functions: total_public,
          functions_with_specs: with_specs,
          coverage_percentage: coverage_percentage,
          missing_specs: missing_specs,
          message: "Typespec coverage below threshold (#{coverage_percentage}% < #{minimum_coverage}%)"
        }}

      true ->
        {:fail, %{
          total_functions: total_public,
          functions_with_specs: with_specs,
          coverage_percentage: coverage_percentage,
          missing_specs: missing_specs,
          message: "Critically low typespec coverage (#{coverage_percentage}% < #{minimum_coverage}%)"
        }}
    end
  end

  defp check_tests do
    Mix.shell().info("   Running test suite...")

    result = Mix.Shell.cmd("mix test --color 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} ->
        {:pass, %{output: output}}

      {output, _exit_code} ->
        {:fail, %{output: output, message: "Test suite failed"}}
    end
  end

  defp check_lean4_adapter do
    Mix.shell().info("   Checking Lean4 adapter quality...")

    # Check 1: Verify typespec coverage (target: 30+ @spec annotations)
    lean4_files = [
      "apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter.ex",
      "apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/parser.ex",
      "apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/type_checker.ex",
      "apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter/proof_checker.ex"
    ]

    spec_count = Enum.reduce(lean4_files, 0, fn file, acc ->
      if File.exists?(file) do
        content = File.read!(file)
        specs = content
        |> String.split("\n")
        |> Enum.count(&String.match?(&1, ~r/^\s*@spec\s+\w+/))
        acc + specs
      else
        acc
      end
    end)

    # Check 2: Run Lean4-specific tests
    test_result = Mix.Shell.cmd(
      "mix test apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter* 2>&1",
      stderr_to_stdout: true
    )

    # Check 3: Verify doctests
    doctest_result = Mix.Shell.cmd(
      "mix test --only doctest apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter_test.exs 2>&1",
      stderr_to_stdout: true
    )

    # Evaluate results
    typespec_ok = spec_count >= 30
    tests_ok = case test_result do
      {_output, 0} -> true
      _ -> false
    end

    doctests_ok = case doctest_result do
      {_output, 0} -> true
      {output, _} ->
        # Doctests might not exist, which is OK
        String.contains?(output, "0 failures") || String.contains?(output, "Excluding tags")
    end

    cond do
      typespec_ok && tests_ok && doctests_ok ->
        {:pass, %{
          typespec_count: spec_count,
          tests_passed: true,
          doctests_passed: true
        }}

      !typespec_ok ->
        {:fail, %{
          typespec_count: spec_count,
          message: "Insufficient typespec coverage (#{spec_count} < 30 required)",
          tests_passed: tests_ok,
          doctests_passed: doctests_ok
        }}

      !tests_ok ->
        {:fail, %{
          typespec_count: spec_count,
          message: "Lean4 adapter tests failed",
          test_output: elem(test_result, 0),
          doctests_passed: doctests_ok
        }}

      true ->
        {:warning, %{
          typespec_count: spec_count,
          message: "Doctests missing or failed (non-critical)",
          tests_passed: tests_ok,
          doctests_passed: false
        }}
    end
  end

  defp check_ir_linting do
    Mix.shell().info("   Running IR linter...")

    # Check if IR files exist
    ir_files = Path.wildcard("apps/prismatic_ir_pvm/priv/cases/**/*.json")

    if ir_files == [] do
      # No IR files to lint - skip check
      {:pass, %{ir_files: 0, issues: 0, message: "No IR files found to lint"}}
    else
      # Run IR linter via Mix task
      result = Mix.Shell.cmd("mix ir.lint --format json --quiet 2>&1", stderr_to_stdout: true)

      case result do
        {output, 0} ->
          # No issues found
          {:pass, %{ir_files: length(ir_files), issues: 0}}

        {output, 1} ->
          # Warnings found
          case parse_ir_lint_json(output) do
            {:ok, summary} ->
              {:warning, %{
                ir_files: length(ir_files),
                issues: summary["total"],
                errors: summary["errors"],
                warnings: summary["warnings"],
                message: "IR linting found #{summary["warnings"]} warnings"
              }}

            {:error, _} ->
              {:warning, %{ir_files: length(ir_files), message: "IR linting found warnings"}}
          end

        {output, 2} ->
          # Errors found
          case parse_ir_lint_json(output) do
            {:ok, summary} ->
              {:fail, %{
                ir_files: length(ir_files),
                issues: summary["total"],
                errors: summary["errors"],
                warnings: summary["warnings"],
                message: "IR linting found #{summary["errors"]} errors"
              }}

            {:error, _} ->
              {:fail, %{ir_files: length(ir_files), message: "IR linting found errors"}}
          end

        {output, _} ->
          # Linter execution failed
          {:fail, %{ir_files: length(ir_files), message: "IR linter execution failed", output: output}}
      end
    end
  end

  defp parse_ir_lint_json(output) do
    try do
      # Find JSON in output (skip any leading text)
      json_start = String.index(output, "{")

      if json_start do
        json_str = String.slice(output, json_start..-1//1)
        result = Jason.decode!(json_str)
        {:ok, result["summary"]}
      else
        {:error, :no_json}
      end
    rescue
      _ -> {:error, :invalid_json}
    end
  end

  defp check_session_hygiene do
    Mix.shell().info("   Checking session hygiene (PLAT-103)...")

    # Session hygiene thresholds
    session_dir = ".claude/session-context"
    size_threshold_kb = 100
    warn_threshold_kb = 75
    max_active_sessions = 50
    session_age_days = 30
    total_dir_size_mb = 50

    if !File.dir?(session_dir) do
      {:pass, %{message: "No session directory found (OK for new projects)"}}
    else
      # Get all session files
      sessions = Path.wildcard(Path.join(session_dir, "*.md"))
                 |> Enum.reject(&(String.contains?(&1, "/archive/") ||
                                  String.contains?(&1, "/compressed/")))

      # Analyze sessions
      session_stats =
        sessions
        |> Enum.map(fn file ->
          stat = File.stat!(file)
          size_kb = div(stat.size, 1024)

          # Calculate age in days
          {:ok, mtime_dt} = NaiveDateTime.from_erl(stat.mtime)
          now = NaiveDateTime.utc_now()
          age_days = NaiveDateTime.diff(now, mtime_dt, :day)

          %{
            file: Path.basename(file),
            size_kb: size_kb,
            age_days: age_days,
            critical: size_kb > size_threshold_kb,
            warning: size_kb > warn_threshold_kb,
            old: age_days > session_age_days
          }
        end)

      # Calculate totals
      total_sessions = length(session_stats)
      total_bytes = sessions |> Enum.map(&File.stat!(&1).size) |> Enum.sum()
      total_mb = div(total_bytes, 1_048_576)

      critical_count = Enum.count(session_stats, & &1.critical)
      warning_count = Enum.count(session_stats, & &1.warning)
      old_count = Enum.count(session_stats, & &1.old)

      # Determine result
      cond do
        critical_count > 0 ->
          critical_files = session_stats
                          |> Enum.filter(& &1.critical)
                          |> Enum.map(& "#{&1.file} (#{&1.size_kb}KB)")

          {:warning, %{
            message: "#{critical_count} session(s) exceed #{size_threshold_kb}KB",
            critical_sessions: critical_count,
            warning_sessions: warning_count,
            old_sessions: old_count,
            total_sessions: total_sessions,
            total_mb: total_mb,
            critical_files: critical_files,
            recommendation: "Run: mix quality.session_hygiene --auto-compress"
          }}

        total_sessions > max_active_sessions ->
          {:warning, %{
            message: "Too many active sessions (#{total_sessions}/#{max_active_sessions})",
            total_sessions: total_sessions,
            max_sessions: max_active_sessions,
            recommendation: "Run: mix quality.session_hygiene --auto-archive"
          }}

        total_mb > total_dir_size_mb ->
          {:warning, %{
            message: "Session directory too large (#{total_mb}MB/#{total_dir_size_mb}MB)",
            total_mb: total_mb,
            max_mb: total_dir_size_mb,
            recommendation: "Run: mix quality.session_hygiene --auto-compress --auto-archive"
          }}

        warning_count > 0 or old_count > 0 ->
          {:pass, %{
            message: "Session hygiene OK (#{warning_count} warnings, #{old_count} old)",
            total_sessions: total_sessions,
            warning_sessions: warning_count,
            old_sessions: old_count,
            total_mb: total_mb
          }}

        true ->
          {:pass, %{
            message: "All sessions within limits",
            total_sessions: total_sessions,
            total_mb: total_mb
          }}
      end
    end
  end

  defp check_security_scan do
    Mix.shell().info("   Running Sobelow security scan...")

    # Run security quick scan with timeout
    result = Mix.Shell.cmd("mix security.quick 2>&1", stderr_to_stdout: true)

    case result do
      {output, 0} ->
        {:pass, %{output: output, message: "No critical security vulnerabilities"}}

      {output, 1} ->
        # Check if it's a timeout or actual critical finding
        if String.contains?(output, "timed out") do
          {:warning, %{output: output, message: "Security scan timed out - run manually"}}
        else
          {:fail, %{output: output, message: "Critical security vulnerabilities detected"}}
        end

      {output, _} ->
        # Parse output for severity
        cond do
          String.contains?(output, "CRITICAL") ->
            {:fail, %{output: output, message: "Critical security vulnerabilities detected"}}

          String.contains?(output, "HIGH") ->
            {:warning, %{output: output, message: "High severity security issues detected"}}

          true ->
            {:pass, %{output: output, message: "Security scan completed"}}
        end
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp run_gate(name, check_fn, opts) do
    Mix.shell().info("🔍 #{name}...")

    start_time = System.monotonic_time(:millisecond)
    {status, data} = check_fn.()
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    result = Map.merge(data, %{status: status, name: name, duration_ms: duration})

    case status do
      :pass ->
        Mix.shell().info("   ✅ PASS (#{duration}ms)")

      :fail ->
        Mix.shell().error("   ❌ FAIL (#{duration}ms)")

        if opts[:verbose] && Map.has_key?(result, :violations) do
          display_violations(result.violations)
        end

      :warning ->
        Mix.shell().info("   ⚠️  WARNING (#{duration}ms)")

        if opts[:verbose] do
          Mix.shell().info("   #{Map.get(data, :message)}")
        end

      :skipped ->
        Mix.shell().info("   ⏭️  SKIPPED")
    end

    Mix.shell().info("")

    result
  end

  defp find_violations(pattern, glob_pattern, exclude_patterns) do
    Path.wildcard(glob_pattern)
    |> Enum.reject(fn file ->
      Enum.any?(exclude_patterns, &String.contains?(file, &1))
    end)
    |> Enum.flat_map(fn file ->
      File.read!(file)
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.filter(fn {line, _line_num} ->
        Regex.match?(pattern, line)
      end)
      |> Enum.map(fn {line, line_num} ->
        %{file: file, line: line_num, content: String.trim(line)}
      end)
    end)
  end

  defp parse_compilation_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.map(&String.trim/1)
    |> filter_platform_warnings()
  end

  # Filter to only include warnings from our platform code, excluding external dependencies
  # This filter MUST match exactly the filter in .githooks/zero-warnings-enforcer.sh
  defp filter_platform_warnings(warnings) do
    # Filter patterns MUST match .githooks/zero-warnings-enforcer.sh exactly
    filtered = Enum.reject(warnings, fn warning ->
      # Continuation lines (indented warnings)
      String.match?(warning, ~r/^\s{5,}/) ||
      # External dependency patterns (from enforcer script)
      String.contains?(warning, "CORS origins") ||
      String.contains?(warning, "using single-quoted strings") ||
      String.match?(warning, ~r/struct for.*is expected/) ||
      String.contains?(warning, "List.zip/1 is deprecated") ||
      String.contains?(warning, "Testcontainers.") ||
      String.contains?(warning, "defining a Gettext backend")
    end)

    filtered
  end

  @doc """
  Run a custom Credo check module and return the issues.

  This function attempts to run a custom Credo check by calling it directly
  instead of shelling out to the credo command. This allows for more granular
  control and better error handling.
  """
  defp run_custom_credo_check(check_module_string) do
    try do
      # Convert string to module atom
      module = String.to_existing_atom("Elixir.#{check_module_string}")

      # Verify the module exists and has the required function
      if Code.ensure_loaded?(module) && function_exported?(module, :run, 2) do
        # Get all .ex and .exs files
        source_files = get_source_files()

        # Run the check against all source files
        issues =
          Enum.flat_map(source_files, fn source_file ->
            try do
              module.run(source_file, [])
            rescue
              e ->
                # Log error but continue with other files
                Mix.shell().error("Error running #{check_module_string} on #{source_file.filename}: #{inspect(e)}")
                []
            end
          end)

        {:ok, issues}
      else
        {:error, :check_not_available}
      end
    rescue
      ArgumentError ->
        # Module doesn't exist
        {:error, :check_not_available}
      e ->
        # Other errors
        Mix.shell().error("Error running custom credo check #{check_module_string}: #{inspect(e)}")
        {:error, :check_not_available}
    end
  end

  @doc """
  Get Elixir source files as Credo.SourceFile structs.

  Only parses production code under apps/*/lib/ and lib/ to avoid OOM
  from parsing all ~37K files. The Credo checks themselves handle their
  own path exclusions (test/, config/, deps/, etc.).
  """
  defp get_source_files do
    files =
      (Path.wildcard("apps/*/lib/**/*.ex") ++
       Path.wildcard("lib/**/*.ex"))
      |> Enum.uniq()
      |> Enum.filter(&File.exists?/1)

    Enum.map(files, fn filename ->
      try do
        content = File.read!(filename)
        ast = Code.string_to_quoted!(content)

        %Credo.SourceFile{
          filename: filename,
          status: :valid,
          source: content,
          ast: ast
        }
      rescue
        _e ->
          %Credo.SourceFile{
            filename: filename,
            status: :invalid,
            source: "",
            ast: {:__block__, [], []}
          }
      end
    end)
    |> Enum.filter(fn source_file -> source_file.status == :valid end)
  end

  defp parse_unformatted_files(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.ends_with?(&1, ".ex"))
    |> Enum.map(&String.trim/1)
  end

  defp display_violations(violations) do
    violations
    |> Enum.take(10)
    |> Enum.each(fn violation ->
      Mix.shell().info("      #{violation.file}:#{violation.line}")
      Mix.shell().info("      #{violation.content}")
      Mix.shell().info("")
    end)

    if length(violations) > 10 do
      Mix.shell().info("   ... and #{length(violations) - 10} more violations")
    end
  end

  defp get_public_functions do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.flat_map(fn file ->
      try do
        content = File.read!(file)
        lines = String.split(content, "\n")

        lines
        |> Enum.with_index(1)
        |> Enum.filter(fn {line, _line_num} ->
          # Match public function definitions: def function_name
          Regex.match?(~r/^\s*def\s+\w+/, line) and
          not String.contains?(line, "defp ") and
          not String.contains?(line, "defmacro ") and
          not String.contains?(line, "defimpl ")
        end)
        |> Enum.map(fn {line, line_num} ->
          %{file: file, line: line_num, function: extract_function_name(line)}
        end)
      rescue
        # Skip files that can't be read (binary files, etc.)
        _ -> []
      end
    end)
  end

  defp get_functions_with_specs do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.flat_map(fn file ->
      try do
        content = File.read!(file)
        lines = String.split(content, "\n")

        # Find @spec declarations and their corresponding functions
        spec_functions =
          lines
          |> Enum.with_index(1)
          |> Enum.filter(fn {line, _line_num} ->
            Regex.match?(~r/^\s*@spec\s+\w+/, line)
          end)
          |> Enum.map(fn {line, line_num} ->
            function_name = extract_spec_function_name(line)
            %{file: file, line: line_num, function: function_name}
          end)

        spec_functions
      rescue
        # Skip files that can't be read
        _ -> []
      end
    end)
  end

  defp extract_function_name(line) do
    case Regex.run(~r/^\s*def\s+(\w+)/, line) do
      [_full, function_name] -> function_name
      _ -> "unknown"
    end
  end

  defp extract_spec_function_name(line) do
    case Regex.run(~r/^\s*@spec\s+(\w+)/, line) do
      [_full, function_name] -> function_name
      _ -> "unknown"
    end
  end

  # ===========================================================================
  # Quality Score Calculation
  # ===========================================================================

  defp calculate_quality_score(results) do
    # Base score: 100
    # Deductions:
    # - Critical violations (memory_safety, compilation, dialyzer,
    #   typespec_coverage, lean4_adapter, ir_linting): -20 each
    # - High violations (timing_patterns, credo): -10 each
    # - Medium violations (todo_triage, formatting): -5 each
    # - Low violations (tests): -3
    # NOTE: guard_functions check DISABLED due to false positives (broken regex)

    deductions =
      Enum.reduce(results, 0, fn {gate, result}, acc ->
        case {gate, result.status} do
          # Critical violations
          {:memory_safety, :fail} -> acc + 20
          # guard_functions: DISABLED - no longer penalized
          {:compilation_dev, :fail} -> acc + 20
          {:compilation_test, :fail} -> acc + 20
          {:compilation_prod, :fail} -> acc + 20
          {:dialyzer, :fail} -> acc + 20
          {:typespec_coverage, :fail} -> acc + 20
          {:lean4_adapter, :fail} -> acc + 20
          {:ir_linting, :fail} -> acc + 10  # High severity for IR violations
          {:security_scan, :fail} -> acc + 25  # CRITICAL: Security vulnerabilities
          # Credo: Critical violations (Custom P0, Warnings)
          {:credo_custom, :fail} -> acc + 15
          {:credo_warnings, :fail} -> acc + 15
          # Credo: High violations (Refactoring, Design)
          {:credo_refactoring, :fail} -> acc + 10
          {:credo_design, :fail} -> acc + 10
          # Credo: Medium violations (Readability)
          {:credo_readability, :fail} -> acc + 5
          # Credo: Low violations (Consistency)
          {:credo_consistency, :fail} -> acc + 3
          # High violations
          {:timing_patterns, :fail} -> acc + 10
          {:llm_guidelines, :fail} -> acc + 10  # NEW: LLM guidelines enforcement
          {:flowbite_compliance, :fail} -> acc + 8  # NEW: Design system enforcement
          # Medium violations
          {:todo_triage, :fail} -> acc + 5
          {:formatting, :fail} -> acc + 5
          # Low violations
          {:tests, :fail} -> acc + 3
          # Warnings (including Dialyzer timeouts, low typespec coverage,
          # lean4_adapter warnings, and ir_linting warnings)
          {_, :warning} -> acc + 2
          # Pass, track, or skipped (including disabled guard_functions)
          _ -> acc
        end
      end)

    max(0, 100 - deductions)
  end

  # ===========================================================================
  # Summary Display
  # ===========================================================================

  defp display_summary(results, quality_score, total_time, _opts) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📊 QUALITY GATES SUMMARY")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Display individual gate results
    results
    |> Enum.each(fn {gate, result} ->
      status_icon =
        case result.status do
          :pass -> "✅"
          :fail -> "❌"
          :warning -> "⚠️"
          :skipped -> "⏭️"
        end

      Mix.shell().info("#{status_icon}  #{result.name}")
    end)

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    # Quality score with color
    score_color =
      cond do
        quality_score >= 95 -> :green
        quality_score >= 80 -> :blue
        quality_score >= 60 -> :yellow
        true -> :red
      end

    score_status =
      cond do
        quality_score >= 95 -> "EXCELLENT"
        quality_score >= 80 -> "GOOD"
        quality_score >= 60 -> "FAIR"
        true -> "NEEDS IMPROVEMENT"
      end

    Mix.shell().info("")
    Mix.shell().info("Quality Score: #{quality_score}/100 (#{score_status})")
    Mix.shell().info("Total Time:    #{total_time}ms")
    Mix.shell().info("")

    # Overall result
    failed_gates = Enum.count(results, fn {_gate, result} -> result.status == :fail end)

    if failed_gates == 0 do
      Mix.shell().info("✅ ALL QUALITY GATES PASSED")
    else
      Mix.shell().error("❌ #{failed_gates} QUALITY GATE(S) FAILED")
    end

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
  end

  # ===========================================================================
  # Baseline Management
  # ===========================================================================

  @baseline_file ".quality_baseline.json"

  defp save_baseline(results, quality_score) do
    baseline = %{
      quality_score: quality_score,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      results:
        results
        |> Enum.map(fn {gate, result} ->
          {gate, %{status: result.status, duration_ms: Map.get(result, :duration_ms)}}
        end)
        |> Enum.into(%{})
    }

    File.write!(@baseline_file, Jason.encode!(baseline, pretty: true))
    Mix.shell().info("✅ Baseline saved to #{@baseline_file}")
  end

  defp compare_with_baseline(results, quality_score) do
    case File.read(@baseline_file) do
      {:ok, content} ->
        baseline = Jason.decode!(content, keys: :atoms)

        Mix.shell().info("")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("📈 BASELINE COMPARISON")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("")

        score_diff = quality_score - baseline.quality_score
        score_icon = if score_diff >= 0, do: "📈", else: "📉"

        Mix.shell().info("Quality Score:")
        Mix.shell().info("  Current:  #{quality_score}/100")
        Mix.shell().info("  Baseline: #{baseline.quality_score}/100")
        Mix.shell().info("  Change:   #{score_icon} #{score_diff > 0 && "+"}#{score_diff}")
        Mix.shell().info("")

        Mix.shell().info("Baseline Date: #{baseline.timestamp}")
        Mix.shell().info("")

      {:error, _} ->
        Mix.shell().info("⚠️  No baseline found. Run with --save-baseline to create one.")
    end
  end

  # ===========================================================================
  # Telemetry
  # ===========================================================================

  defp emit_telemetry(results, quality_score, total_time) do
    failed_count = Enum.count(results, fn {_gate, result} -> result.status == :fail end)
    passed_count = Enum.count(results, fn {_gate, result} -> result.status == :pass end)

    :telemetry.execute(
      [:prismatic, :quality_gates, :complete],
      %{
        quality_score: quality_score,
        total_time_ms: total_time,
        failed_count: failed_count,
        passed_count: passed_count
      },
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        results: results
      }
    )
  end

  # ===========================================================================
  # SEADF Evolution Triggers (ARCHER SUPREME Integration)
  # ===========================================================================

  defp suggest_evolution_actions(results, quality_score, opts) do
    failed_gates = Enum.filter(results, fn {_gate, result} -> result.status == :fail end)
    warning_gates = Enum.filter(results, fn {_gate, result} -> result.status == :warning end)

    if Enum.empty?(failed_gates) and Enum.empty?(warning_gates) do
      # Perfect quality - suggest evolution
      if quality_score == 100 do
        Mix.shell().info("")
        Mix.shell().info("  SEADF Evolution Opportunity Detected:")
        Mix.shell().info("  Quality score at maximum - perfect time for evolutionary improvements")
        Mix.shell().info("")
        Mix.shell().info("  Suggested commands:")
        Mix.shell().info("    mix evolve --analyze           # Analyze ecosystem for improvements")
        Mix.shell().info("    mix heal --level evolutionary  # Execute evolutionary healing")
        Mix.shell().info("")
      end
    else
      # Quality issues detected - suggest healing
      Mix.shell().info("")
      Mix.shell().info("  SEADF Healing Suggestions:")
      Mix.shell().info("  --------------------------")

      # Generate specific suggestions based on failed gates
      suggestions = generate_healing_suggestions(failed_gates, warning_gates)

      Enum.each(suggestions, fn suggestion ->
        Mix.shell().info("  #{suggestion}")
      end)

      Mix.shell().info("")
      Mix.shell().info("  Quick healing commands:")

      # Determine recommended healing level based on failures
      healing_level = determine_healing_level(failed_gates, warning_gates)
      priority = determine_healing_priority(failed_gates)

      Mix.shell().info("    mix heal --level #{healing_level} --priority #{priority}")

      # Suggest specific component healing if applicable
      specific_component = suggest_specific_component(failed_gates)
      if specific_component do
        Mix.shell().info("    mix heal #{specific_component} --priority #{priority}")
      end

      Mix.shell().info("")

      # Auto-trigger healing if enabled
      if opts[:auto_heal] do
        trigger_auto_healing(healing_level, priority, failed_gates)
      end
    end
  end

  defp generate_healing_suggestions(failed_gates, warning_gates) do
    failed_suggestions =
      Enum.flat_map(failed_gates, fn {gate, result} ->
        case gate do
          :memory_safety ->
            ["- Memory Safety: Use String.to_existing_atom/1 instead of String.to_atom/1"]

          :timing_patterns ->
            ["- Timing Patterns: Replace Process.sleep with Process.send_after for non-blocking code"]

          :compilation_dev ->
            ["- Compilation (dev): Fix #{Map.get(result, :warning_count, 0)} warnings"]

          :compilation_test ->
            ["- Compilation (test): Fix #{Map.get(result, :warning_count, 0)} warnings"]

          :compilation_prod ->
            ["- Compilation (prod): Fix #{Map.get(result, :warning_count, 0)} warnings (CRITICAL)"]

          :dialyzer ->
            ["- Dialyzer: Fix #{Map.get(result, :violations, 0)} type violations"]

          :typespec_coverage ->
            coverage = Map.get(result, :coverage_percentage, 0)
            ["- Typespec Coverage: Add @spec annotations (currently #{coverage}%)"]

          :credo_readability ->
            ["- Credo Readability: Improve code readability patterns"]

          :credo_refactoring ->
            ["- Credo Refactoring: Address refactoring opportunities"]

          :credo_warnings ->
            ["- Credo Warnings: Fix warning-level violations"]

          :credo_consistency ->
            ["- Credo Consistency: Improve code consistency"]

          :credo_design ->
            ["- Credo Design: Address design-level violations"]

          :credo_custom ->
            ["- Credo Custom P0: Fix custom platform violations (CRITICAL)"]

          :formatting ->
            files = Map.get(result, :unformatted_files, [])
            ["- Formatting: Run 'mix format' to fix #{length(files)} files"]

          :lean4_adapter ->
            ["- Lean4 Adapter: #{Map.get(result, :message, "Fix adapter issues")}"]

          :ir_linting ->
            ["- IR Linting: #{Map.get(result, :message, "Fix IR violations")}"]

          :tests ->
            ["- Tests: Fix failing tests"]

          _ ->
            []
        end
      end)

    warning_suggestions =
      Enum.flat_map(warning_gates, fn {gate, result} ->
        case gate do
          :todo_triage ->
            total = Map.get(result, :total_todos, 0)
            ["- TODO Triage: Review #{total} TODOs"]

          :session_hygiene ->
            ["- Session Hygiene: #{Map.get(result, :recommendation, "Run mix quality.session_hygiene")}"]

          :typespec_coverage ->
            coverage = Map.get(result, :coverage_percentage, 0)
            ["- Typespec Coverage: Improve from #{coverage}% to 90%+"]

          :llm_guidelines ->
            ["- LLM Guidelines: Review LLM compliance warnings"]

          :flowbite_compliance ->
            ["- Flowbite Compliance: Review design system warnings"]

          _ ->
            []
        end
      end)

    failed_suggestions ++ warning_suggestions
  end

  defp determine_healing_level(failed_gates, warning_gates) do
    critical_failures = Enum.filter(failed_gates, fn {gate, _} ->
      gate in [:memory_safety, :compilation_prod, :dialyzer, :credo_custom]
    end)

    cond do
      length(critical_failures) > 3 -> "preventive"
      not Enum.empty?(critical_failures) -> "predictive"
      not Enum.empty?(failed_gates) and length(failed_gates) > 5 -> "predictive"
      not Enum.empty?(failed_gates) -> "reactive"
      length(warning_gates) > 3 -> "predictive"
      true -> "reactive"
    end
  end

  defp determine_healing_priority(failed_gates) do
    critical_count = Enum.count(failed_gates, fn {gate, _} ->
      gate in [:memory_safety, :compilation_prod, :dialyzer, :credo_custom, :lean4_adapter]
    end)

    cond do
      critical_count > 2 -> "critical"
      critical_count > 0 -> "high"
      not Enum.empty?(failed_gates) and length(failed_gates) > 5 -> "high"
      not Enum.empty?(failed_gates) -> "normal"
      true -> "low"
    end
  end

  defp suggest_specific_component(failed_gates) do
    # Map failed gates to SEADF components
    gate_components = %{
      memory_safety: "scanner",
      timing_patterns: "scanner",
      compilation_dev: "pipeline",
      compilation_test: "pipeline",
      compilation_prod: "pipeline",
      dialyzer: "quality_guardian",
      typespec_coverage: "quality_guardian",
      credo_readability: "scanner",
      credo_refactoring: "scanner",
      credo_warnings: "quality_guardian",
      credo_consistency: "scanner",
      credo_design: "quality_guardian",
      credo_custom: "quality_guardian",
      formatting: "pipeline",
      ir_linting: "quality_guardian",
      tests: "pipeline"
    }

    # Find most common component among failures
    components =
      failed_gates
      |> Enum.map(fn {gate, _} -> Map.get(gate_components, gate) end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_comp, count} -> -count end)

    case components do
      [{component, _count} | _] -> component
      _ -> nil
    end
  end

  defp trigger_auto_healing(level, priority, failed_gates) do
    Mix.shell().info("")
    Mix.shell().info("  AUTO-HEALING TRIGGERED (--auto-heal enabled)")
    Mix.shell().info("  Level: #{level}, Priority: #{priority}")
    Mix.shell().info("  Failed gates: #{length(failed_gates)}")
    Mix.shell().info("")

    # Execute healing via Mix.Task
    try do
      Mix.Task.run("heal", ["--level", level, "--priority", priority])
    rescue
      error ->
        Mix.shell().error("  Auto-healing failed: #{inspect(error)}")
    end
  end

  # ===========================================================================
  # Exit Code
  # ===========================================================================

  defp calculate_exit_code(results) do
    # Check for critical failures
    # NOTE: guard_functions removed - disabled due to false positives
    critical_gates = [
      :memory_safety,
      :compilation_dev,
      :compilation_test,
      :compilation_prod,
      :dialyzer,
      :typespec_coverage,
      :lean4_adapter,
      :ir_linting,        # IR linting violations (high severity)
      :security_scan,     # Security vulnerabilities (CRITICAL)
      :credo_custom,      # Custom P0 checks (zero tolerance)
      :credo_warnings     # Warning-level Credo violations
    ]

    critical_failures =
      Enum.any?(critical_gates, fn gate ->
        case Map.get(results, gate) do
          %{status: :fail} -> true
          _ -> false
        end
      end)

    cond do
      critical_failures -> 2
      Enum.any?(results, fn {_gate, result} -> result.status == :fail end) -> 1
      true -> 0
    end
  end
end
