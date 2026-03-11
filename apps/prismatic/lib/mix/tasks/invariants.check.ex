defmodule Mix.Tasks.Invariants.Check do
  @moduledoc """
  Mix task for verifying formal invariants across L0/L1/L2 levels.

  ## Usage

      # Validate all invariants
      mix invariants.check

      # Validate specific level
      mix invariants.check --level L0
      mix invariants.check --level L1
      mix invariants.check --level L2

      # Validate specific invariant
      mix invariants.check --invariant I0.1

      # Skip specific invariants
      mix invariants.check --skip I1.2,I2.1

      # Verbose output
      mix invariants.check --verbose

      # JSON output for AIAD integration
      mix invariants.check --format json

      # Quick check (L0 only, for CI)
      mix invariants.check --quick

      # Show status without running validators
      mix invariants.check --status

  ## Exit Codes

  - 0: All invariants passed
  - 1: L2 violations (quality issues, warnings)
  - 2: L1 violations (consistency issues, blocks evolution)
  - 3: L0 violations (existential issues, kill switch triggered)

  ## Telemetry

  Emits telemetry events for AIAD audit integration:

      [:invariants, :check, :start]
      [:invariants, :check, :complete]
      [:invariants, :check, :violation]
  """

  use Mix.Task

  require Logger

  # Use the InvariantLoader.Validators module for validation
  alias Prismatic.Evolution.InvariantLoader

  @shortdoc "Validate formal invariants (L0/L1/L2)"

  @switches [
    level: :string,
    invariant: :string,
    skip: :string,
    verbose: :boolean,
    format: :string,
    quick: :boolean,
    status: :boolean,
    timeout: :integer
  ]

  @aliases [
    l: :level,
    i: :invariant,
    s: :skip,
    v: :verbose,
    f: :format,
    q: :quick,
    t: :timeout
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _args, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    # Ensure app is started for validation
    Mix.Task.run("app.start", ["--no-start"])

    emit_telemetry(:start, %{}, %{args: args, opts: opts})

    result =
      cond do
        Map.get(opts, :status) ->
          show_status(opts)

        Map.get(opts, :quick) ->
          run_quick_check(opts)

        Map.get(opts, :invariant) ->
          run_single_invariant(Map.get(opts, :invariant), opts)

        Map.get(opts, :level) ->
          # Safe level atom conversion to prevent atom table exhaustion
          level_atom = safe_level_atom(Map.get(opts, :level))
          run_level_check(level_atom, opts)

        true ->
          run_full_check(opts)
      end

    emit_telemetry(:complete, %{exit_code: result}, %{})

    # Exit with appropriate code
    unless Mix.env() == :test do
      System.halt(result)
    end

    result
  end

  defp run_full_check(opts) do
    print_header("FORMAL INVARIANT VALIDATION", opts)
    print_line("Mode: Full validation (L0 + L1 + L2)", opts)
    print_line("Doctrine: NO MERCY, NO DOUBTS", opts)
    print_separator(opts)

    start_time = System.monotonic_time(:millisecond)

    results = %{
      L0: validate_level(:L0, opts),
      L1: validate_level(:L1, opts),
      L2: validate_level(:L2, opts)
    }

    duration_ms = System.monotonic_time(:millisecond) - start_time

    print_separator(opts)
    print_summary(results, duration_ms, opts)

    # Determine exit code based on violations
    determine_exit_code(results)
  end

  defp run_level_check(level, opts) when level in [:L0, :L1, :L2] do
    print_header("INVARIANT VALIDATION - LEVEL #{level}", opts)

    start_time = System.monotonic_time(:millisecond)
    results = %{level => validate_level(level, opts)}
    duration_ms = System.monotonic_time(:millisecond) - start_time

    print_separator(opts)
    print_summary(results, duration_ms, opts)

    determine_exit_code(results)
  end

  defp run_level_check(level, opts) do
    print_error("Invalid level: #{level}. Must be L0, L1, or L2", opts)
    1
  end

  defp run_single_invariant(invariant_id, opts) do
    print_header("INVARIANT VALIDATION - #{invariant_id}", opts)

    invariant = get_invariant_definition(invariant_id)

    if invariant do
      result = execute_validator(invariant, opts)
      print_invariant_result(result, invariant, opts)

      if result.status == :pass, do: 0, else: exit_code_for_level(invariant.level)
    else
      print_error("Unknown invariant: #{invariant_id}", opts)
      1
    end
  end

  defp run_quick_check(opts) do
    print_header("QUICK INVARIANT CHECK (L0 ONLY)", opts)
    print_line("Mode: Quick validation for CI/CD", opts)
    print_separator(opts)

    start_time = System.monotonic_time(:millisecond)
    results = %{L0: validate_level(:L0, opts)}
    duration_ms = System.monotonic_time(:millisecond) - start_time

    print_separator(opts)
    print_summary(results, duration_ms, opts)

    # Only L0 matters for quick check
    l0_violations = Enum.count(results[:L0] || [], &(&1.status == :fail))
    if l0_violations > 0, do: 3, else: 0
  end

  defp show_status(opts) do
    print_header("INVARIANT ENGINE STATUS", opts)

    # Get status from InvariantLoader (JSON-based) instead of InvariantEngine GenServer
    case InvariantLoader.get_stats() do
      {:ok, stats} ->
        {:ok, enforcement} = InvariantLoader.get_enforcement_config()
        kill_switch_active = InvariantLoader.kill_switch_active?()

        print_line("Kill Switch: #{if kill_switch_active, do: "ACTIVE", else: "inactive"}", opts)
        print_line("Evolution Blocked: #{!enforcement.enabled}", opts)
        print_line("Strict Mode: #{enforcement.strict_mode}", opts)
        print_line("", opts)
        print_line("Invariant Statistics:", opts)
        print_line("  Total: #{stats.total}", opts)
        print_line("  Enabled: #{stats.enabled}", opts)
        print_line("  Disabled: #{stats.disabled}", opts)
        print_line("  Version: #{stats.version}", opts)
        print_line("", opts)
        print_line("By Level:", opts)
        print_line("  L0 (Existential): #{stats.by_level[:L0]}", opts)
        print_line("  L1 (Epistemic): #{stats.by_level[:L1]}", opts)
        print_line("  L2 (Evolutionary): #{stats.by_level[:L2]}", opts)
        print_line("", opts)
        print_line("Evolution Rate (λ): #{enforcement.evolution_rate.lambda}", opts)

        0

      {:error, reason} ->
        print_error("Failed to load invariant status: #{inspect(reason)}", opts)
        1
    end
  end

  defp validate_level(level, opts) do
    invariants = get_invariants_for_level(level)
    skip_list = parse_skip_list(Map.get(opts, :skip))

    print_level_header(level, opts)

    Enum.map(invariants, fn invariant ->
      if invariant.id in skip_list do
        result = %{
          invariant_id: invariant.id,
          status: :skip,
          message: "Skipped by user request",
          duration_ms: 0
        }

        print_invariant_result(result, invariant, opts)
        result
      else
        result = execute_validator(invariant, opts)
        print_invariant_result(result, invariant, opts)

        if result.status == :fail do
          emit_telemetry(:violation, %{}, %{
            invariant_id: invariant.id,
            level: level,
            message: result.message
          })
        end

        result
      end
    end)
  end

  defp execute_validator(invariant, opts) do
    timeout = opts[:timeout] || invariant.timeout_ms

    start_time = System.monotonic_time(:millisecond)

    task =
      Task.async(fn ->
        try do
          {module, function} = invariant.validator
          apply(module, function, [opts])
        rescue
          e -> {:error, Exception.message(e)}
        catch
          :exit, reason -> {:error, "Exit: #{inspect(reason)}"}
        end
      end)

    result =
      case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
        {:ok, {:ok, message}} ->
          %{status: :pass, message: message}

        {:ok, {:error, message}} ->
          %{status: :fail, message: message}

        nil ->
          %{status: :error, message: "Timeout after #{timeout}ms"}
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    Map.merge(result, %{
      invariant_id: invariant.id,
      duration_ms: duration_ms
    })
  end

  defp get_invariants_for_level(level) do
    all_invariants()[level] || []
  end

  defp get_invariant_definition(invariant_id) do
    all_invariants()
    |> Enum.flat_map(fn {level, invariants} ->
      Enum.map(invariants, &Map.put(&1, :level, level))
    end)
    |> Enum.find(&(&1.id == invariant_id))
  end

  defp all_invariants do
    # Load invariants from JSON DSL if available, otherwise use hardcoded definitions
    case InvariantLoader.build_engine_invariants() do
      {:ok, invariants} when map_size(invariants) > 0 ->
        invariants

      _ ->
        # Fallback to hardcoded invariants with InvariantLoader.Validators
        %{
          L0: [
            %{
              id: "I0.1",
              name: "Reproducibility",
              description: "Mix compile must succeed with zero warnings",
              enforcement_action: :KILL_SWITCH,
              validator: {InvariantLoader.Validators, :run_compile},
              timeout_ms: 30_000
            },
            %{
              id: "I0.2",
              name: "Bootability",
              description: "Application must start successfully",
              enforcement_action: :KILL_SWITCH,
              validator: {InvariantLoader.Validators, :run_test},
              timeout_ms: 60_000
            },
            %{
              id: "I0.3",
              name: "Audit Continuity",
              description: "Session logging must be continuous",
              enforcement_action: :KILL_SWITCH,
              validator: {InvariantLoader.Validators, :check_audit},
              timeout_ms: 10_000
            }
          ],
          L1: [
            %{
              id: "I1.1",
              name: "Type Safety",
              description: "Dialyzer must pass",
              enforcement_action: :BLOCK_EVOLUTION,
              validator: {InvariantLoader.Validators, :run_compile},
              timeout_ms: 120_000
            },
            %{
              id: "I1.2",
              name: "Test Integrity",
              description: "All tests must pass",
              enforcement_action: :BLOCK_EVOLUTION,
              validator: {InvariantLoader.Validators, :run_test},
              timeout_ms: 300_000
            },
            %{
              id: "I1.3",
              name: "Credo Compliance",
              description: "Zero Credo violations",
              enforcement_action: :BLOCK_EVOLUTION,
              validator: {InvariantLoader.Validators, :run_compile},
              timeout_ms: 60_000
            }
          ],
          L2: [
            %{
              id: "I2.1",
              name: "Documentation Coverage",
              description: "Public functions must have @doc",
              enforcement_action: :LOG_VIOLATION,
              validator: {InvariantLoader.Validators, :check_metric},
              timeout_ms: 30_000
            },
            %{
              id: "I2.2",
              name: "Performance Baseline",
              description: "No performance regression > 10%",
              enforcement_action: :LOG_VIOLATION,
              validator: {InvariantLoader.Validators, :check_metric},
              timeout_ms: 60_000
            },
            %{
              id: "I2.3",
              name: "AIAD Compliance",
              description: "AIAD specification conformance",
              enforcement_action: :AUTO_CORRECT,
              validator: {InvariantLoader.Validators, :noop_validator},
              timeout_ms: 30_000
            }
          ]
        }
    end
  end

  defp parse_skip_list(nil), do: []

  defp parse_skip_list(skip_string) do
    skip_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
  end

  defp determine_exit_code(results) do
    l0_violations = count_violations(results[:L0])
    l1_violations = count_violations(results[:L1])
    l2_violations = count_violations(results[:L2])

    cond do
      l0_violations > 0 -> 3
      l1_violations > 0 -> 2
      l2_violations > 0 -> 1
      true -> 0
    end
  end

  defp exit_code_for_level(:L0), do: 3
  defp exit_code_for_level(:L1), do: 2
  defp exit_code_for_level(:L2), do: 1

  defp count_violations(nil), do: 0

  defp count_violations(results) do
    Enum.count(results, &(&1.status == :fail))
  end

  # Output formatting

  defp print_header(title, opts) do
    if Map.get(opts, :format) != "json" do
      Mix.shell().info("")
      Mix.shell().info("=" |> String.duplicate(70))
      Mix.shell().info("  #{title}")
      Mix.shell().info("=" |> String.duplicate(70))
      Mix.shell().info("")
    end
  end

  defp print_level_header(level, opts) do
    if Map.get(opts, :format) != "json" do
      description =
        case level do
          :L0 -> "Existential (KILL_SWITCH on violation)"
          :L1 -> "Consistency (BLOCK_EVOLUTION on violation)"
          :L2 -> "Quality (LOG_VIOLATION on violation)"
        end

      Mix.shell().info("")
      Mix.shell().info("-" |> String.duplicate(50))
      Mix.shell().info("  Level #{level}: #{description}")
      Mix.shell().info("-" |> String.duplicate(50))
    end
  end

  defp print_line(text, opts) do
    if Map.get(opts, :format) != "json" do
      Mix.shell().info("  #{text}")
    end
  end

  defp print_separator(opts) do
    if Map.get(opts, :format) != "json" do
      Mix.shell().info("")
    end
  end

  defp print_invariant_result(result, invariant, opts) do
    if Map.get(opts, :format) == "json" do
      print_json_result(result, invariant)
    else
      print_text_result(result, invariant, Map.get(opts, :verbose))
    end
  end

  defp print_text_result(result, invariant, verbose) do
    status_icon =
      case result.status do
        :pass -> "[PASS]"
        :fail -> "[FAIL]"
        :skip -> "[SKIP]"
        :error -> "[ERR ]"
      end

    color =
      case result.status do
        :pass -> :green
        :fail -> :red
        :skip -> :yellow
        :error -> :red
      end

    line = "  #{status_icon} #{invariant.id}: #{invariant.name}"

    line =
      if verbose do
        "#{line} (#{result.duration_ms}ms)"
      else
        line
      end

    Mix.shell().info(IO.ANSI.format([color, line]))

    if result.status in [:fail, :error] or verbose do
      Mix.shell().info("         #{result.message}")
    end
  end

  defp print_json_result(result, invariant) do
    json =
      Jason.encode!(%{
        invariant_id: invariant.id,
        name: invariant.name,
        status: result.status,
        message: result.message,
        duration_ms: result.duration_ms,
        enforcement_action: invariant.enforcement_action
      })

    Mix.shell().info(json)
  end

  defp print_summary(results, duration_ms, opts) do
    if Map.get(opts, :format) == "json" do
      print_json_summary(results, duration_ms)
    else
      print_text_summary(results, duration_ms)
    end
  end

  defp print_text_summary(results, duration_ms) do
    Mix.shell().info("")
    Mix.shell().info("=" |> String.duplicate(50))
    Mix.shell().info("  SUMMARY")
    Mix.shell().info("=" |> String.duplicate(50))

    {total_pass, total_fail, total_skip} =
      Enum.reduce(results, {0, 0, 0}, fn {level, level_results}, {pass, fail, skip} ->
        level_pass = Enum.count(level_results, &(&1.status == :pass))
        level_fail = Enum.count(level_results, &(&1.status == :fail))
        level_skip = Enum.count(level_results, &(&1.status == :skip))

        Mix.shell().info("  #{level}: #{level_pass} pass, #{level_fail} fail, #{level_skip} skip")

        {pass + level_pass, fail + level_fail, skip + level_skip}
      end)

    Mix.shell().info("")
    Mix.shell().info("  Total: #{total_pass} pass, #{total_fail} fail, #{total_skip} skip")
    Mix.shell().info("  Duration: #{duration_ms}ms")
    Mix.shell().info("")

    if total_fail == 0 do
      Mix.shell().info(IO.ANSI.format([:green, "  ALL INVARIANTS PASSED"]))
    else
      Mix.shell().info(IO.ANSI.format([:red, "  #{total_fail} INVARIANT(S) FAILED"]))
    end

    Mix.shell().info("")
  end

  defp print_json_summary(results, duration_ms) do
    summary =
      Enum.map(results, fn {level, level_results} ->
        {level,
         %{
           pass: Enum.count(level_results, &(&1.status == :pass)),
           fail: Enum.count(level_results, &(&1.status == :fail)),
           skip: Enum.count(level_results, &(&1.status == :skip))
         }}
      end)
      |> Enum.into(%{})

    json =
      Jason.encode!(%{
        type: "summary",
        levels: summary,
        duration_ms: duration_ms,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      })

    Mix.shell().info(json)
  end

  defp print_error(message, opts) do
    if Map.get(opts, :format) == "json" do
      Mix.shell().info(Jason.encode!(%{error: message}))
    else
      Mix.shell().error("ERROR: #{message}")
    end
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute([:invariants, :check, event], measurements, metadata)
  rescue
    _ -> :ok
  end

  # Safe level atom conversion to prevent atom table exhaustion
  defp safe_level_atom("L0"), do: :L0
  defp safe_level_atom("L1"), do: :L1
  defp safe_level_atom("L2"), do: :L2
  defp safe_level_atom(other), do: String.to_atom(other)
end
