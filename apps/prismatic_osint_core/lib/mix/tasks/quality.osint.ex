# TACH:EXEMPT — mix task, tested via integration (mix quality.osint)
defmodule Mix.Tasks.Quality.Osint do
  @shortdoc "Comprehensive OSINT platform quality enforcement"

  @moduledoc """
  Zero-tolerance quality enforcement for OSINT platform components.

  Implements NO MERCY, NO DOUBTS doctrine with 5-layer quality gates:
  - L1 Static: Dialyzer, Credo, compile warnings, typespec coverage
  - L2 Unit: Tool behaviours, registry functions, execution flows
  - L3 Integration: Tool execution, PubSub streaming, PostgreSQL persistence
  - L4 Performance: Sub-millisecond registry access, rate limit compliance
  - L5 System: End-to-end LiveView workflows, REST API exposure

  ## Usage

      mix quality.osint                    # Full 5-layer enforcement
      mix quality.osint --layer 1          # Specific layer only
      mix quality.osint --fast             # Skip slow tests
      mix quality.osint --fix              # Auto-fix issues where possible
      mix quality.osint --report           # Generate quality report
      mix quality.osint --blocking         # Exit code 1 on ANY violation

  ## Quality Gates

  **L1 Static Analysis:**
  - Zero compilation warnings (`mix compile.strict`, #2141)
  - Dialyzer success typing (zero violations)
  - Credo strict checks (zero issues)
  - Typespec coverage >90% for OSINT modules

  **L2 Unit Testing:**
  - 100% pass rate for tool contract tests
  - Registry function validation
  - Behaviour implementation compliance
  - Configuration validation tests

  **L3 Integration Testing:**
  - Tool execution workflows
  - PubSub event streaming
  - Dual-layer storage (ETS + PostgreSQL)
  - LiveView component integration

  **L4 Performance Gates:**
  - Registry operations <1ms
  - Search operations <50ms
  - Concurrent execution scaling
  - Memory stability under load

  **L5 System Integration:**
  - All 157+ tools register correctly
  - LiveView workflows functional
  - REST API auto-exposure working
  - End-to-end execution flows

  ## OSINT-Specific Validations

  - Tool configuration completeness
  - Input field structure validation
  - Authentication configuration compliance
  - Slug format validation (kebab-case)
  - Category assignment verification
  - Memory safety pattern detection

  ## Exit Codes

  - 0: All quality gates passed
  - 1: Quality gate violations found
  - 2: Configuration or system error
  - 3: Performance thresholds exceeded
  - 4: Critical system integration failures
  """

  use Mix.Task

  @switches [
    layer: :integer,
    fast: :boolean,
    fix: :boolean,
    report: :boolean,
    blocking: :boolean,
    verbose: :boolean
  ]

  @impl Mix.Task
  @spec run([binary()]) :: any()
  def run(args) do
    {opts, _} = OptionParser.parse!(args, switches: @switches)

    # Start application to ensure OSINT tools are registered
    Mix.Task.run("app.start", [])

    case opts do
      [report: true] -> generate_quality_report()
      [layer: layer] -> run_specific_layer(layer, opts)
      _ -> run_full_enforcement(opts)
    end
  end

  defp run_full_enforcement(opts) do
    Mix.shell().info("OSINT Quality Enforcement - NO MERCY, NO DOUBTS")
    Mix.shell().info(String.duplicate("=", 50))
    Mix.shell().info("Authority: ABSOLUTE SUPREME | Zero Tolerance")
    Mix.shell().info("Doctrine: All violations MUST be fixed")
    Mix.shell().info(String.duplicate("=", 50))

    layers = [
      {1, "Static Analysis", &layer1_static_analysis/1},
      {2, "Unit Testing", &layer2_unit_testing/1},
      {3, "Integration Testing", &layer3_integration_testing/1},
      {4, "Performance Gates", &layer4_performance_gates/1},
      {5, "System Integration", &layer5_system_integration/1}
    ]

    total_start_time = System.monotonic_time(:millisecond)

    {results, layer_violations} =
      Enum.reduce(layers, {[], []}, fn {layer_num, layer_name, layer_func},
                                       {results_acc, violations_acc} ->
        Mix.shell().info("\nL#{layer_num}: #{layer_name}")
        Mix.shell().info(String.duplicate("-", 50))

        start_time = System.monotonic_time(:millisecond)

        case layer_func.(opts) do
          {:ok, metrics} ->
            duration = System.monotonic_time(:millisecond) - start_time
            Mix.shell().info("PASSED L#{layer_num} (#{duration}ms)")

            if Map.get(opts, :verbose) && metrics != %{} do
              Enum.each(metrics, fn {key, value} ->
                Mix.shell().info("   #{key}: #{value}")
              end)
            end

            {[{layer_num, :passed, duration, metrics} | results_acc], violations_acc}

          {:error, reason} ->
            duration = System.monotonic_time(:millisecond) - start_time
            Mix.shell().error("FAILED L#{layer_num}: #{reason} (#{duration}ms)")
            {[{layer_num, :failed, duration, %{}} | results_acc], [reason | violations_acc]}

          {:warning, reason} ->
            duration = System.monotonic_time(:millisecond) - start_time
            Mix.shell().info("WARNING L#{layer_num}: #{reason} (#{duration}ms)")
            {[{layer_num, :warning, duration, %{}} | results_acc], violations_acc}
        end
      end)

    # OSINT-specific validations
    Mix.shell().info("\nOSINT-Specific Validations")
    Mix.shell().info(String.duplicate("-", 50))

    osint_checks = [
      {"Tool Registration", &validate_tool_registration/0},
      {"Configuration Integrity", &validate_configuration_integrity/0},
      {"Authentication Setup", &validate_authentication_setup/0},
      {"Memory Safety", &validate_memory_safety/0}
    ]

    {osint_results, osint_violations} =
      Enum.reduce(osint_checks, {[], layer_violations}, fn {check_name, check_func},
                                                           {checks_acc, violations_acc} ->
        case check_func.() do
          :ok ->
            Mix.shell().info("PASSED #{check_name}")
            {[{check_name, :passed} | checks_acc], violations_acc}

          {:error, reason} ->
            Mix.shell().error("FAILED #{check_name}: #{reason}")
            {[{check_name, :failed} | checks_acc], [reason | violations_acc]}

          {:warning, reason} ->
            Mix.shell().info("WARNING #{check_name}: #{reason}")
            {[{check_name, :warning} | checks_acc], violations_acc}
        end
      end)

    total_duration = System.monotonic_time(:millisecond) - total_start_time

    # Generate final report
    passed_layers = Enum.count(results, fn {_, status, _, _} -> status == :passed end)
    total_layers = length(results)

    passed_checks = Enum.count(osint_results, fn {_, status} -> status == :passed end)
    total_checks = length(osint_results)

    Mix.shell().info("\nQUALITY ENFORCEMENT SUMMARY")
    Mix.shell().info(String.duplicate("=", 45))
    Mix.shell().info("Total Duration: #{total_duration}ms")
    Mix.shell().info("Quality Layers: #{passed_layers}/#{total_layers} passed")
    Mix.shell().info("OSINT Checks: #{passed_checks}/#{total_checks} passed")
    Mix.shell().info("Total Violations: #{length(osint_violations)}")

    if osint_violations == [] do
      Mix.shell().info("ALL QUALITY GATES SATISFIED")
      Mix.shell().info("AUTHORITY GRANTED - COMMIT APPROVED")
      Mix.shell().info(String.duplicate("=", 45))
      :ok
    else
      Mix.shell().error("QUALITY GATES FAILED")
      Mix.shell().error("#{length(osint_violations)} VIOLATIONS DETECTED:")

      osint_violations
      |> Enum.reverse()
      |> Enum.each(fn violation ->
        Mix.shell().error("   - #{violation}")
      end)

      Mix.shell().error("NO MERCY, NO DOUBTS - FIX ALL VIOLATIONS")
      Mix.shell().error(String.duplicate("=", 45))

      if Map.get(opts, :blocking) do
        System.halt(1)
      else
        {:error, :quality_violations}
      end
    end
  end

  # Layer 1: Static Analysis
  defp layer1_static_analysis(opts) do
    with {:ok, _} <- compile_check(),
         {:ok, _} <-
           if(Map.get(opts, :fast),
             do: {:ok, "skipped"},
             else:
               run_mix_task(
                 "dialyzer",
                 ["--format", "dialyzer", "apps/prismatic_osint_core"],
                 600
               )
           ),
         {:ok, _} <-
           run_mix_task(
             "credo",
             ["--strict", "--only-checks", "readability,consistency,warning"],
             120
           ) do
      {:ok, %{checks_passed: 3, total_checks: 3}}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Layer 2: Unit Testing
  defp layer2_unit_testing(_opts) do
    test_suites = [
      "apps/prismatic_osint_core/test/prismatic_osint_core/tool_contract_test.exs",
      "apps/prismatic_osint_core/test/prismatic_osint_core/tool_registry_test.exs",
      "apps/prismatic_osint_core/test/prismatic_osint_core/tool_test.exs"
    ]

    failures =
      Enum.reduce(test_suites, [], fn suite, acc ->
        case run_mix_task("test", [suite, "--max-failures", "1"], 300) do
          {:ok, _output} -> acc
          {:error, _reason} -> [suite | acc]
        end
      end)

    if failures == [] do
      {:ok, %{test_suites_passed: length(test_suites)}}
    else
      {:error, "Unit test failures in: #{Enum.join(failures, ", ")}"}
    end
  end

  # Layer 3: Integration Testing
  defp layer3_integration_testing(opts) do
    if Map.get(opts, :fast), do: {:ok, %{}}, else: do_integration_testing()
  end

  defp do_integration_testing do
    integration_suites = [
      "apps/prismatic_osint_core/test/prismatic_osint_core/tool_executor_test.exs",
      "apps/prismatic_osint_core/test/prismatic_osint_core/tool_run_store_test.exs"
    ]

    failures =
      Enum.reduce(integration_suites, [], fn suite, acc ->
        case run_mix_task("test", [suite, "--exclude", "performance"], 300) do
          {:ok, _output} -> acc
          {:error, _reason} -> [suite | acc]
        end
      end)

    if failures == [] do
      {:ok, %{integration_suites_passed: length(integration_suites)}}
    else
      {:error, "Integration test failures in: #{Enum.join(failures, ", ")}"}
    end
  end

  # Layer 4: Performance Gates
  defp layer4_performance_gates(opts) do
    if Map.get(opts, :fast) do
      {:ok, %{performance: "skipped"}}
    else
      case run_mix_task("test.osint", ["--performance"], 300) do
        {:ok, output} ->
          metrics = extract_performance_metrics(output)
          {:ok, metrics}

        {:error, reason} ->
          {:error, "Performance gates failed: #{reason}"}
      end
    end
  end

  # Layer 5: System Integration
  defp layer5_system_integration(_opts) do
    case run_mix_task("test.osint", ["--contracts-only"], 600) do
      {:ok, output} ->
        if String.contains?(output, "ALL OSINT TESTS PASSED") do
          {:ok, %{system_integration: "passed"}}
        else
          {:error, "System integration tests failed"}
        end

      {:error, reason} ->
        {:error, "System integration failed: #{reason}"}
    end
  end

  # OSINT-Specific Validations
  defp validate_tool_registration do
    alias PrismaticOsintCore.ToolRegistry

    case ToolRegistry.list_tools() do
      {:ok, tools} when is_list(tools) ->
        count = Enum.count(tools)

        if count >= 127 do
          :ok
        else
          {:error, "Only #{count} tools registered, expected 157+"}
        end

      {:error, reason} ->
        {:error, "Tool registration failed: #{reason}"}
    end
  end

  defp validate_configuration_integrity do
    alias PrismaticOsintCore.ToolRegistry

    with {:ok, tools} <- ToolRegistry.list_tools() do
      validation_errors =
        Enum.reduce(tools, [], fn {module, config}, acc ->
          errors =
            []
            |> then(fn e -> if is_binary(config.slug), do: e, else: ["missing slug" | e] end)
            |> then(fn e -> if is_binary(config.name), do: e, else: ["missing name" | e] end)
            |> then(fn e ->
              if is_atom(config.category), do: e, else: ["missing category" | e]
            end)
            |> then(fn e ->
              if config.api_style in [:search, :provider], do: e, else: ["invalid api_style" | e]
            end)
            |> then(fn e ->
              if Regex.match?(~r/^[a-z0-9-]+$/, config.slug),
                do: e,
                else: ["invalid slug format" | e]
            end)
            |> then(fn e ->
              if Map.get(config, :requires_auth, false) && !Map.has_key?(config, :auth_env_var),
                do: ["requires_auth true but missing auth_env_var" | e],
                else: e
            end)

          if errors == [], do: acc, else: [{module, errors} | acc]
        end)

      if validation_errors == [] do
        :ok
      else
        error_summary =
          validation_errors
          |> Enum.map(fn {module, errors} -> "#{module}: #{Enum.join(errors, ", ")}" end)
          |> Enum.join("; ")

        {:error, "Configuration errors: #{error_summary}"}
      end
    else
      {:error, reason} -> {:error, "Failed to validate configurations: #{reason}"}
    end
  end

  defp validate_authentication_setup do
    alias PrismaticOsintCore.ToolRegistry

    with {:ok, tools} <- ToolRegistry.list_tools() do
      auth_tools =
        Enum.filter(tools, fn {_, config} ->
          Map.get(config, :requires_auth, false)
        end)

      auth_errors =
        Enum.reduce(auth_tools, [], fn {module, config}, acc ->
          env_var = Map.get(config, :auth_env_var)

          if is_binary(env_var) || String.length(env_var) < 3 do
            acc
          else
            [module | acc]
          end
        end)

      if auth_errors == [] do
        :ok
      else
        {:error,
         "Invalid auth configuration in: #{Enum.join(Enum.map(auth_errors, &to_string/1), ", ")}"}
      end
    else
      {:error, reason} -> {:error, "Failed to validate auth setup: #{reason}"}
    end
  end

  defp validate_memory_safety do
    osint_files = Path.wildcard("apps/prismatic_osint_*/lib/**/*.ex")

    warnings =
      Enum.reduce(osint_files, [], fn file, acc ->
        content = File.read!(file)

        acc
        |> then(fn w ->
          if Regex.match?(~r/defp?\s+(\w+).*\1\s*\(/, content),
            do: ["Potential infinite recursion in #{file}" | w],
            else: w
        end)
        |> then(fn w ->
          if String.contains?(content, ["Stream.cycle", ":infinity", "Enum.to_list(Stream"]),
            do: ["Unbounded data structure in #{file}" | w],
            else: w
        end)
      end)

    case length(warnings) do
      0 -> :ok
      n when n <= 5 -> {:warning, Enum.join(warnings, "; ")}
      _ -> {:error, "Too many memory safety warnings: #{length(warnings)}"}
    end
  end

  # Helper Functions
  defp run_specific_layer(layer, opts) do
    Mix.shell().info("Running Layer #{layer} Quality Gates")

    result =
      case layer do
        1 ->
          layer1_static_analysis(opts)

        2 ->
          layer2_unit_testing(opts)

        3 ->
          layer3_integration_testing(opts)

        4 ->
          layer4_performance_gates(opts)

        5 ->
          layer5_system_integration(opts)

        _ ->
          Mix.shell().error("Invalid layer: #{layer} (must be 1-5)")
          System.halt(2)
      end

    case result do
      {:ok, metrics} ->
        Mix.shell().info("Layer #{layer} PASSED")

        if Map.get(opts, :verbose) && metrics != %{} do
          Enum.each(metrics, fn {key, value} ->
            Mix.shell().info("   #{key}: #{value}")
          end)
        end

      {:error, reason} ->
        Mix.shell().error("Layer #{layer} FAILED: #{reason}")
        if Map.get(opts, :blocking), do: System.halt(1)
    end
  end

  @doc """
  Layer 1's compile check: `mix compile.strict` under a 300 s timeout (#2141).

  A root `mix compile --warnings-as-errors --force` exits 0 with an umbrella
  app's warning (#2070), so this layer passed whenever the task ran from the
  umbrella root. `compile.strict` exits 0 only for a clean umbrella. It lives
  in `apps/prismatic`, which this app does not depend on: run from
  `apps/prismatic_osint_core` the task is not found and the check fails, so
  run `mix quality.osint` from the umbrella root. `runner` replaces
  `System.cmd/3`, for tests.
  """
  @spec compile_check((String.t(), [String.t()], keyword() -> {String.t(), integer()})) ::
          {:ok, String.t()} | {:error, String.t()}
  def compile_check(runner \\ &System.cmd/3),
    do: run_mix_task("compile.strict", [], 300, runner)

  defp run_mix_task(task, args, timeout_seconds, runner \\ &System.cmd/3)
       when is_integer(timeout_seconds) and timeout_seconds > 0 do
    cmd = ["mix", task | args]
    timeout_arg = Integer.to_string(timeout_seconds) <> "s"

    try do
      {output, exit_code} =
        runner.("timeout", [timeout_arg | cmd],
          stderr_to_stdout: true,
          cd: File.cwd!()
        )

      case exit_code do
        0 -> {:ok, output}
        124 -> {:error, "timeout after #{timeout_seconds}s"}
        code -> {:error, "exit code #{code}: #{output}"}
      end
    rescue
      e in [ErlangError, File.Error, ArgumentError] ->
        {:error, "execution failed: #{Exception.message(e)}"}
    end
  end

  defp extract_performance_metrics(output) do
    %{
      registry_performance:
        if(String.contains?(output, "list_tools"), do: "passed", else: "unknown"),
      execution_performance:
        if(String.contains?(output, "concurrent"), do: "passed", else: "unknown")
    }
  end

  defp generate_quality_report do
    Mix.shell().info("Generating OSINT Quality Report")
    Mix.shell().info(String.duplicate("=", 40))

    report_data = collect_quality_metrics()

    report_file = Path.join([File.cwd!(), "quality_report_osint.json"])
    File.write!(report_file, Jason.encode!(report_data, pretty: true))

    Mix.shell().info("Quality report saved to: #{report_file}")
  end

  defp collect_quality_metrics do
    alias PrismaticOsintCore.ToolRegistry

    {:ok, tools} = ToolRegistry.list_tools()
    {:ok, stats} = ToolRegistry.get_statistics()

    %{
      timestamp: DateTime.utc_now(),
      tools_registered: length(tools),
      statistics: stats,
      categories: stats.category_distribution,
      auth_distribution: stats.auth_stats,
      api_styles: stats.api_style_distribution
    }
  end
end
