# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Mix task — interactive system management interface.
defmodule Mix.Tasks.MycializeLiving do
  @shortdoc "Execute Living Mycelial Intelligence operations"

  @moduledoc """
  Living Mycelial Intelligence command interface.

  Implements the `/mycelialize-living` command for the Prismatic Platform,
  providing access to living intelligence with deep introspection, live AST
  manipulation, self-evolution, agent swarms, MENDEL genetics, Lean4 proofs,
  and Prolog reasoning.

  ## Usage

      # Default: analyze mode with all capabilities enabled
      mix mycelialize_living

      # Specific action
      mix mycelialize_living --action evolve

      # With options
      mix mycelialize_living --action coordinate --agents swarm --mendel genetic

      # Run complete living cycle
      mix mycelialize_living --cycle

      # Enable continuous mode
      mix mycelialize_living --continuous

  ## Actions

  - `analyze` - Deep analysis of mycelial state and capabilities (default)
  - `evolve` - Trigger evolution cycle with genetic improvements
  - `coordinate` - Coordinate agent swarms for collective tasks
  - `transform` - Apply AST transformations with verification
  - `verify` - Formal verification of evolution steps

  ## Options

  - `--action ACTION` - Action to execute (analyze, evolve, coordinate, transform, verify)
  - `--introspect DEPTH` - Introspection depth (deep, shallow, continuous)
  - `--ast MODE` - AST manipulation mode (live, static, hybrid)
  - `--self-evolve MODE` - Self-evolution mode (enabled, disabled, continuous)
  - `--agents MODE` - Agent coordination mode (swarm, individual, hybrid)
  - `--mendel MODE` - MENDEL integration mode (genetic, hybrid, disabled)
  - `--lean4 MODE` - Lean4 integration (proofs, types, disabled)
  - `--prolog MODE` - Prolog integration (logic, constraints, disabled)
  - `--cycle` - Run complete living cycle
  - `--continuous` - Enable continuous evolution mode
  - `--status` - Show current consciousness state
  - `--stats` - Show living intelligence statistics
  - `--json` - Output in JSON format

  ## Examples

      # Analyze with deep introspection
      mix mycelialize_living --action analyze --introspect deep

      # Evolve with MENDEL genetics and Lean4 verification
      mix mycelialize_living --action evolve --mendel genetic --lean4 proofs

      # Coordinate swarm with Prolog reasoning
      mix mycelialize_living --action coordinate --agents swarm --prolog logic

      # Run full living cycle
      mix mycelialize_living --cycle --introspect deep --mendel genetic

      # Get current status
      mix mycelialize_living --status

  ## Living Intelligence Capabilities

  ### Deep Introspection
  Runtime self-awareness and meta-cognition capabilities providing:
  - Process state analysis
  - Memory pattern recognition
  - Cognitive state modeling
  - Decision history analysis

  ### Live AST Manipulation
  Real-time code analysis and transformation:
  - AST structure analysis
  - Pattern extraction
  - Code generation
  - Complexity metrics

  ### Self-Evolution
  Autonomous improvement engine:
  - Fitness evaluation
  - Capability discovery
  - Knowledge synthesis
  - Adaptive learning

  ### Agent Swarms
  Collective intelligence coordination:
  - Swarm formation
  - Emergent behavior detection
  - Consensus decision making
  - Distributed learning

  ### MENDEL Genetics
  Genetic algorithm-based evolution:
  - Population management
  - Crossover and mutation
  - Fitness selection
  - Generation advancement

  ### Lean4 Proofs
  Formal theorem proving:
  - Evolution verification
  - Property checking
  - Invariant validation
  - Mathematical proofs

  ### Prolog Logic
  Logical inference and reasoning:
  - Knowledge base queries
  - Constraint satisfaction
  - Rule-based inference
  - Logical deduction
  """

  use Mix.Task

  @requirements ["app.start"]

  alias Prismatic.Mycelium.Living.LivingIntelligence

  @impl Mix.Task
  def run(args) do
    {opts, _remaining, _invalid} =
      OptionParser.parse(args,
        strict: [
          action: :string,
          introspect: :string,
          ast: :string,
          self_evolve: :string,
          agents: :string,
          mendel: :string,
          lean4: :string,
          prolog: :string,
          cycle: :boolean,
          continuous: :boolean,
          status: :boolean,
          stats: :boolean,
          json: :boolean
        ],
        aliases: [
          a: :action,
          i: :introspect,
          c: :cycle,
          s: :status
        ]
      )

    # Start the application
    Mix.Task.run("app.start")

    cond do
      Map.get(opts, :status) ->
        show_status(opts)

      Map.get(opts, :stats) ->
        show_stats(opts)

      Map.get(opts, :continuous) ->
        enable_continuous(opts)

      Map.get(opts, :cycle) ->
        run_living_cycle(opts)

      true ->
        execute_action(opts)
    end
  end

  defp show_status(opts) do
    state = LivingIntelligence.get_consciousness_state()

    if Map.get(opts, :json) do
      IO.puts(Jason.encode!(state, pretty: true))
    else
      print_header("LIVING MYCELIAL INTELLIGENCE - CONSCIOUSNESS STATE")

      IO.puts("")
      IO.puts("  Consciousness Level: #{format_percentage(state.level)}")
      IO.puts("  Fitness Score:       #{format_percentage(state.fitness_score)}")
      IO.puts("  Generation:          #{state.generation}")
      IO.puts("  Continuous Mode:     #{state.continuous_mode}")
      IO.puts("  Uptime:              #{format_duration(state.uptime_seconds)}")
      IO.puts("")
      IO.puts("  Active Subsystems:")

      Enum.each(state.active_subsystems, fn subsystem ->
        IO.puts("    - #{subsystem}")
      end)

      IO.puts("")
      IO.puts("  Capabilities:")

      Enum.each(state.capabilities, fn cap ->
        IO.puts("    - #{cap}")
      end)

      IO.puts("")
      IO.puts("  Knowledge Synthesis:")
      IO.puts("    Insights:    #{state.knowledge_synthesis.insights_count}")
      IO.puts("    Patterns:    #{state.knowledge_synthesis.patterns_count}")
      IO.puts("    Discoveries: #{state.knowledge_synthesis.discoveries_count}")

      print_footer()
    end
  end

  defp show_stats(opts) do
    stats = LivingIntelligence.get_stats()

    if Map.get(opts, :json) do
      IO.puts(Jason.encode!(stats, pretty: true))
    else
      print_header("LIVING MYCELIAL INTELLIGENCE - STATISTICS")

      IO.puts("")
      IO.puts("  Execution Statistics:")
      IO.puts("    Total Executions:        #{stats.executions}")
      IO.puts("    Living Cycles:           #{stats.living_cycles}")
      IO.puts("    Evolutions Triggered:    #{stats.evolutions_triggered}")
      IO.puts("    Swarms Coordinated:      #{stats.swarms_coordinated}")
      IO.puts("    Verifications Performed: #{stats.verifications_performed}")
      IO.puts("    Consciousness Peaks:     #{stats.consciousness_peaks}")
      IO.puts("")
      IO.puts("  Current State:")
      IO.puts("    Consciousness Level:     #{format_percentage(stats.consciousness_level)}")
      IO.puts("    Fitness Score:           #{format_percentage(stats.fitness_score)}")
      IO.puts("    Evolution Generation:    #{stats.evolution_generation}")
      IO.puts("    Subsystems Available:    #{stats.subsystems_available}")
      IO.puts("    Continuous Mode:         #{stats.continuous_mode}")
      IO.puts("")
      IO.puts("  Uptime: #{format_duration(stats.uptime_seconds)}")

      print_footer()
    end
  end

  defp enable_continuous(opts) do
    interval = parse_interval(Map.get(opts, :interval))

    LivingIntelligence.enable_continuous_mode(interval: interval)

    print_header("LIVING MYCELIAL INTELLIGENCE - CONTINUOUS MODE ENABLED")
    IO.puts("")
    IO.puts("  Continuous evolution mode is now ACTIVE")
    IO.puts("  Interval: #{format_duration(div(interval, 1000))}")
    IO.puts("")
    IO.puts("  The Living Intelligence will automatically:")
    IO.puts("    - Run periodic introspection cycles")
    IO.puts("    - Trigger self-evolution when opportunities arise")
    IO.puts("    - Coordinate agent swarms for collective learning")
    IO.puts("    - Verify evolution steps with formal methods")
    IO.puts("")
    IO.puts("  To disable: mix mycelialize_living --status")
    print_footer()
  end

  defp run_living_cycle(opts) do
    execution_opts = build_execution_opts(opts)

    print_header("LIVING MYCELIAL INTELLIGENCE - RUNNING COMPLETE LIVING CYCLE")
    IO.puts("")
    IO.puts("  Executing all living capabilities in sequence...")
    IO.puts("")

    case LivingIntelligence.run_living_cycle(execution_opts) do
      {:ok, result} ->
        if Map.get(opts, :json) do
          IO.puts(Jason.encode!(result, pretty: true))
        else
          print_cycle_result(result)
        end

      {:error, reason} ->
        IO.puts("  ERROR: #{inspect(reason)}")
    end

    print_footer()
  end

  defp execute_action(opts) do
    action = parse_action(opts[:action] || "analyze")
    execution_opts = build_execution_opts(opts)

    print_header("LIVING MYCELIAL INTELLIGENCE - EXECUTING: #{String.upcase(to_string(action))}")
    IO.puts("")
    IO.puts("  Options:")
    print_opts(execution_opts)
    IO.puts("")

    case LivingIntelligence.execute(action, execution_opts) do
      {:ok, result} ->
        if Map.get(opts, :json) do
          IO.puts(Jason.encode!(result, pretty: true))
        else
          print_execution_result(result)
        end

      {:error, reason} ->
        IO.puts("  ERROR: #{inspect(reason)}")
    end

    print_footer()
  end

  defp build_execution_opts(opts) do
    base_opts = []

    base_opts =
      if Map.get(opts, :introspect) do
        Keyword.put(base_opts, :introspect, parse_mode(Map.get(opts, :introspect)))
      else
        base_opts
      end

    base_opts =
      if Map.get(opts, :ast) do
        Keyword.put(base_opts, :ast, parse_mode(Map.get(opts, :ast)))
      else
        base_opts
      end

    base_opts =
      if Map.get(opts, :self_evolve) do
        Keyword.put(base_opts, :self_evolve, parse_mode(Map.get(opts, :self_evolve)))
      else
        base_opts
      end

    base_opts =
      if Map.get(opts, :agents) do
        Keyword.put(base_opts, :agents, parse_mode(Map.get(opts, :agents)))
      else
        base_opts
      end

    base_opts =
      if Map.get(opts, :mendel) do
        Keyword.put(base_opts, :mendel, parse_mode(Map.get(opts, :mendel)))
      else
        base_opts
      end

    base_opts =
      if Map.get(opts, :lean4) do
        Keyword.put(base_opts, :lean4, parse_mode(Map.get(opts, :lean4)))
      else
        base_opts
      end

    base_opts =
      if Map.get(opts, :prolog) do
        Keyword.put(base_opts, :prolog, parse_mode(Map.get(opts, :prolog)))
      else
        base_opts
      end

    base_opts
  end

  defp parse_action(action) when is_binary(action) do
    case String.downcase(action) do
      "analyze" -> :analyze
      "evolve" -> :evolve
      "coordinate" -> :coordinate
      "transform" -> :transform
      "verify" -> :verify
      _ -> :analyze
    end
  end

  # Safe mode parsing with exhaustive whitelist to prevent atom table exhaustion
  @valid_modes ~w(deep shallow continuous live static hybrid enabled disabled
                  swarm individual genetic proofs types logic constraints)
  defp parse_mode(mode) when is_binary(mode) do
    downcased = String.downcase(mode)

    if downcased in @valid_modes do
      String.to_existing_atom(downcased)
    else
      Mix.shell().error("Invalid mode: #{mode}. Valid modes: #{Enum.join(@valid_modes, ", ")}")

      :disabled
    end
  end

  defp parse_mode(mode) when is_atom(mode), do: mode

  defp parse_interval(nil), do: :timer.minutes(15)

  defp parse_interval(interval) when is_binary(interval) do
    case Integer.parse(interval) do
      {val, _} -> val * 1000
      :error -> :timer.minutes(15)
    end
  end

  defp print_header(title) do
    IO.puts("")
    IO.puts(String.duplicate("=", 70))
    IO.puts("  #{title}")
    IO.puts(String.duplicate("=", 70))
  end

  defp print_footer do
    IO.puts(String.duplicate("-", 70))
    IO.puts("  Timestamp: #{DateTime.utc_now() |> DateTime.truncate(:second)}")
    IO.puts(String.duplicate("=", 70))
    IO.puts("")
  end

  defp print_opts(opts) do
    if Enum.empty?(opts) do
      IO.puts("    (using defaults)")
    else
      Enum.each(opts, fn {key, value} ->
        IO.puts("    #{key}: #{value}")
      end)
    end
  end

  defp print_execution_result(result) do
    IO.puts("  Status: #{result.status}")
    IO.puts("  Action: #{result.action}")
    IO.puts("")
    IO.puts("  Consciousness State:")
    IO.puts("    Overall Level: #{format_percentage(result.consciousness_state.overall_level)}")

    IO.puts(
      "    Introspection: #{format_percentage(result.consciousness_state.introspection_quality)}"
    )

    IO.puts(
      "    Evolution:     #{format_percentage(result.consciousness_state.evolution_fitness)}"
    )

    IO.puts("    Swarm:         #{format_percentage(result.consciousness_state.swarm_coherence)}")

    IO.puts(
      "    Verification:  #{format_percentage(result.consciousness_state.verification_confidence)}"
    )

    IO.puts("")
    IO.puts("  Results Summary:")
    print_results_summary(result.results)
  end

  defp print_cycle_result(result) do
    IO.puts("  Living Cycle Complete")
    IO.puts("")
    IO.puts("  Final Metrics:")
    IO.puts("    Consciousness Level: #{format_percentage(result.consciousness_level)}")
    IO.puts("    Fitness Score:       #{format_percentage(result.fitness_score)}")
    IO.puts("")
    IO.puts("  Phase Results:")
    IO.puts("    1. Introspection:    #{summarize_phase(result.introspection)}")
    IO.puts("    2. Evolution:        #{summarize_phase(result.evolution)}")
    IO.puts("    3. Swarm:            #{summarize_phase(result.swarm_coordination)}")
    IO.puts("    4. Verification:     #{summarize_phase(result.formal_verification)}")
  end

  defp print_results_summary(results) when is_map(results) do
    Enum.each(results, fn {key, value} ->
      status = extract_status(value)
      IO.puts("    #{key}: #{status}")
    end)
  end

  defp extract_status(result) when is_map(result) do
    cond do
      Map.has_key?(result, :status) -> result.status
      Map.has_key?(result, :success) -> if(result.success, do: :success, else: :failed)
      true -> :ok
    end
  end

  defp extract_status(_), do: :ok

  defp summarize_phase(result) when is_map(result) do
    cond do
      Map.has_key?(result, :status) and result.status == :error ->
        "ERROR"

      Map.has_key?(result, :fitness_after) ->
        "OK (evolved)"

      Map.has_key?(result, :confidence) ->
        "OK (#{format_percentage(result.confidence)})"

      Map.has_key?(result, :combined_confidence) ->
        "OK (#{format_percentage(result.combined_confidence)})"

      true ->
        "OK"
    end
  end

  defp summarize_phase(_), do: "OK"

  defp format_percentage(nil), do: "N/A"
  defp format_percentage(value) when is_number(value), do: "#{Float.round(value * 100, 1)}%"
  defp format_percentage(_), do: "N/A"

  defp format_duration(seconds) when is_integer(seconds) do
    cond do
      seconds < 60 -> "#{seconds}s"
      seconds < 3600 -> "#{div(seconds, 60)}m #{rem(seconds, 60)}s"
      true -> "#{div(seconds, 3600)}h #{div(rem(seconds, 3600), 60)}m"
    end
  end

  defp format_duration(_), do: "N/A"
end
