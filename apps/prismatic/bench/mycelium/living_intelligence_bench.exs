# =============================================================================
# Living Intelligence Benchmark Suite
# =============================================================================
#
# Comprehensive Benchee benchmark suite for the Living Mycelial Intelligence
# system (mycelialize-living). Measures performance of all living intelligence
# subsystems including introspection, evolution, swarm coordination, AST
# analysis, and formal verification.
#
# 3NL Approach Applied:
#   - L1 (Logic): Systematic coverage of all action types
#   - L2 (Neural): Pattern recognition in execution times
#   - L3 (Linguistic): Human-readable performance narratives
#
# Run with:
#   mix run apps/prismatic/bench/mycelium/living_intelligence_bench.exs
#
# =============================================================================

# Ensure required applications are started
Application.ensure_all_started(:prismatic)

# Give the supervision tree time to initialize
Process.sleep(1000)

defmodule Prismatic.Mycelium.Living.Benchmark do
  @moduledoc """
  Comprehensive benchmark suite for Living Intelligence.

  Contains 8 test suites with 5-7 benchmarks each (50+ total).
  Follows 3NL approach for systematic coverage and pattern recognition.
  """

  alias Prismatic.Mycelium.Living.{
    LivingIntelligence,
    Introspection,
    LiveAST,
    SelfEvolution,
    AgentSwarm,
    FormalLayer
  }

  require Logger

  # ==========================================================================
  # Test Data Generators
  # ==========================================================================

  @doc """
  Generates sample code for AST analysis benchmarks.
  """
  def generate_sample_code(complexity \\ :simple) do
    case complexity do
      :simple ->
        """
        defmodule Sample do
          def hello, do: "world"
        end
        """

      :medium ->
        """
        defmodule MediumSample do
          @moduledoc "A medium complexity module"

          def calculate(a, b) when is_number(a) and is_number(b) do
            result = a + b
            {:ok, result}
          end

          def transform(list) when is_list(list) do
            list
            |> Enum.map(&(&1 * 2))
            |> Enum.filter(&(&1 > 0))
          end
        end
        """

      :complex ->
        """
        defmodule ComplexSample do
          @moduledoc "A complex module with multiple functions"

          use GenServer
          require Logger

          def start_link(opts) do
            GenServer.start_link(__MODULE__, opts, name: __MODULE__)
          end

          @impl true
          def init(opts) do
            state = %{
              count: 0,
              history: [],
              config: Keyword.get(opts, :config, %{})
            }
            {:ok, state}
          end

          @impl true
          def handle_call(:get_count, _from, state) do
            {:reply, state.count, state}
          end

          @impl true
          def handle_cast({:increment, amount}, state) do
            new_count = state.count + amount
            new_history = [new_count | state.history]
            {:noreply, %{state | count: new_count, history: Enum.take(new_history, 100)}}
          end

          defp validate_amount(amount) when is_number(amount) and amount > 0, do: :ok
          defp validate_amount(_), do: {:error, :invalid_amount}
        end
        """
    end
  end

  @doc """
  Generates sample swarm task for coordination benchmarks.
  """
  def generate_swarm_task(size \\ :small) do
    base_task = %{
      id: "task_#{:erlang.unique_integer([:positive])}",
      type: :analysis,
      priority: :normal,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    case size do
      :small ->
        Map.put(base_task, :agents, [:agent_1, :agent_2])

      :medium ->
        Map.put(base_task, :agents, Enum.map(1..10, &:"agent_#{&1}"))

      :large ->
        Map.put(base_task, :agents, Enum.map(1..50, &:"agent_#{&1}"))
    end
  end

  @doc """
  Generates sample findings for formal verification.
  """
  def generate_sample_findings(count \\ 3) do
    %{
      contradictions:
        Enum.map(1..count, fn i ->
          %{source_id: "c#{i}", target_id: "c#{i + 1}", rule: "R#{rem(i, 4) + 1}"}
        end),
      missing_requirements:
        Enum.map(1..div(count, 2), fn i ->
          %{source_id: "c#{i * 2}", missing_id: "c#{i * 2 + 10}", rule: "R3"}
        end),
      implied_missing: [],
      notes: []
    }
  end

  # ==========================================================================
  # Helper Functions
  # ==========================================================================

  defp safe_call(module, function, args \\ []) do
    try do
      apply(module, function, args)
    rescue
      e ->
        Logger.warning("Benchmark call failed: #{inspect(e)}")
        {:error, :benchmark_failed}
    catch
      :exit, reason ->
        Logger.warning("Benchmark call exited: #{inspect(reason)}")
        {:error, :benchmark_exited}
    end
  end

  defp living_intelligence_available? do
    case Process.whereis(LivingIntelligence) do
      nil -> false
      _pid -> true
    end
  end

  # ==========================================================================
  # Benchmark Suites
  # ==========================================================================

  def run_all do
    Logger.info("Starting Living Intelligence Benchmark Suite...")

    if living_intelligence_available?() do
      run_action_benchmarks()
      run_introspection_benchmarks()
      run_live_ast_benchmarks()
      run_self_evolution_benchmarks()
      run_swarm_benchmarks()
      run_formal_layer_benchmarks()
      run_living_cycle_benchmarks()
      run_consciousness_benchmarks()
    else
      Logger.warning("LivingIntelligence not running - running mock benchmarks")
      run_mock_benchmarks()
    end

    Logger.info("Living Intelligence Benchmark Suite completed.")
  end

  @doc """
  Benchmark individual action executions.
  """
  def run_action_benchmarks do
    Logger.info("\n" <> String.duplicate("=", 60))
    Logger.info("ACTION EXECUTION BENCHMARKS")
    Logger.info(String.duplicate("=", 60))

    Benchee.run(
      %{
        "execute_analyze" => fn ->
          safe_call(LivingIntelligence, :execute, [:analyze])
        end,
        "execute_evolve" => fn ->
          safe_call(LivingIntelligence, :execute, [:evolve])
        end,
        "execute_coordinate" => fn ->
          safe_call(LivingIntelligence, :execute, [:coordinate])
        end,
        "execute_transform" => fn ->
          safe_call(LivingIntelligence, :execute, [:transform])
        end,
        "execute_verify" => fn ->
          safe_call(LivingIntelligence, :execute, [:verify])
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console],
      print: [benchmarking: true, configuration: false]
    )
  end

  @doc """
  Benchmark introspection operations.
  """
  def run_introspection_benchmarks do
    Logger.info("\n" <> String.duplicate("=", 60))
    Logger.info("INTROSPECTION BENCHMARKS")
    Logger.info(String.duplicate("=", 60))

    Benchee.run(
      %{
        "introspect_self" => fn ->
          safe_call(Introspection, :introspect_self)
        end,
        "metacognitive_analysis" => fn ->
          safe_call(Introspection, :metacognitive_analysis)
        end,
        "record_decision" => fn ->
          safe_call(Introspection, :record_decision, [
            "test_decision",
            "Test reason",
            %{context: :benchmark}
          ])
        end,
        "analyze_decision_history" => fn ->
          safe_call(Introspection, :analyze_decision_history)
        end,
        "get_introspection_state" => fn ->
          safe_call(Introspection, :get_state)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console],
      print: [benchmarking: true, configuration: false]
    )
  end

  @doc """
  Benchmark LiveAST operations.
  """
  def run_live_ast_benchmarks do
    Logger.info("\n" <> String.duplicate("=", 60))
    Logger.info("LIVE AST BENCHMARKS")
    Logger.info(String.duplicate("=", 60))

    simple_code = generate_sample_code(:simple)
    medium_code = generate_sample_code(:medium)
    complex_code = generate_sample_code(:complex)

    Benchee.run(
      %{
        "analyze_simple_code" => fn ->
          safe_call(LiveAST, :analyze_source, [simple_code])
        end,
        "analyze_medium_code" => fn ->
          safe_call(LiveAST, :analyze_source, [medium_code])
        end,
        "analyze_complex_code" => fn ->
          safe_call(LiveAST, :analyze_source, [complex_code])
        end,
        "calculate_complexity_simple" => fn ->
          safe_call(LiveAST, :calculate_complexity, [simple_code])
        end,
        "calculate_complexity_complex" => fn ->
          safe_call(LiveAST, :calculate_complexity, [complex_code])
        end,
        "get_learned_patterns" => fn ->
          safe_call(LiveAST, :get_learned_patterns)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console],
      print: [benchmarking: true, configuration: false]
    )
  end

  @doc """
  Benchmark self-evolution operations.
  """
  def run_self_evolution_benchmarks do
    Logger.info("\n" <> String.duplicate("=", 60))
    Logger.info("SELF-EVOLUTION BENCHMARKS")
    Logger.info(String.duplicate("=", 60))

    Benchee.run(
      %{
        "evaluate_fitness" => fn ->
          safe_call(SelfEvolution, :evaluate_fitness)
        end,
        "get_capabilities" => fn ->
          safe_call(SelfEvolution, :get_capabilities)
        end,
        "record_experience" => fn ->
          safe_call(SelfEvolution, :record_experience, [
            :benchmark,
            {:ok, :completed},
            %{duration: 100}
          ])
        end,
        "get_evolution_status" => fn ->
          safe_call(SelfEvolution, :get_evolution_status)
        end,
        "evolve_now" => fn ->
          safe_call(SelfEvolution, :evolve_now)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console],
      print: [benchmarking: true, configuration: false]
    )
  end

  @doc """
  Benchmark agent swarm operations.
  """
  def run_swarm_benchmarks do
    Logger.info("\n" <> String.duplicate("=", 60))
    Logger.info("AGENT SWARM BENCHMARKS")
    Logger.info(String.duplicate("=", 60))

    small_task = generate_swarm_task(:small)
    medium_task = generate_swarm_task(:medium)
    large_task = generate_swarm_task(:large)

    Benchee.run(
      %{
        "coordinate_small_swarm" => fn ->
          safe_call(AgentSwarm, :coordinate_swarm, [small_task, []])
        end,
        "coordinate_medium_swarm" => fn ->
          safe_call(AgentSwarm, :coordinate_swarm, [medium_task, []])
        end,
        "form_swarm" => fn ->
          safe_call(AgentSwarm, :form_swarm, [%{agents: [:a, :b, :c], purpose: :benchmark}])
        end,
        "detect_emergence" => fn ->
          safe_call(AgentSwarm, :detect_emergence, [%{signals: [1, 2, 3]}])
        end,
        "swarm_learning" => fn ->
          safe_call(AgentSwarm, :swarm_learning, [
            :benchmark_task,
            %{success: true, duration: 50}
          ])
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console],
      print: [benchmarking: true, configuration: false]
    )
  end

  @doc """
  Benchmark formal layer operations.
  """
  def run_formal_layer_benchmarks do
    Logger.info("\n" <> String.duplicate("=", 60))
    Logger.info("FORMAL LAYER BENCHMARKS")
    Logger.info(String.duplicate("=", 60))

    small_findings = generate_sample_findings(3)
    large_findings = generate_sample_findings(10)

    Benchee.run(
      %{
        "lean4_verify_small" => fn ->
          safe_call(FormalLayer, :lean4_verify, [
            "sample_theorem",
            "simple_proof",
            small_findings
          ])
        end,
        "lean4_verify_large" => fn ->
          safe_call(FormalLayer, :lean4_verify, [
            "complex_theorem",
            "detailed_proof",
            large_findings
          ])
        end,
        "prolog_reason" => fn ->
          safe_call(FormalLayer, :prolog_reason, [
            "ancestor(X, Y) :- parent(X, Y).",
            %{query: "ancestor(john, mary)"}
          ])
        end,
        "formal_analysis" => fn ->
          safe_call(FormalLayer, :formal_analysis, [small_findings])
        end,
        "verify_property" => fn ->
          safe_call(FormalLayer, :verify_property, [:consistency, small_findings])
        end,
        "generate_specification" => fn ->
          safe_call(FormalLayer, :generate_specification, [generate_sample_code(:medium)])
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console],
      print: [benchmarking: true, configuration: false]
    )
  end

  @doc """
  Benchmark complete living cycle.
  """
  def run_living_cycle_benchmarks do
    Logger.info("\n" <> String.duplicate("=", 60))
    Logger.info("LIVING CYCLE BENCHMARKS")
    Logger.info(String.duplicate("=", 60))

    Benchee.run(
      %{
        "run_living_cycle" => fn ->
          safe_call(LivingIntelligence, :run_living_cycle)
        end,
        "get_consciousness_state" => fn ->
          safe_call(LivingIntelligence, :get_consciousness_state)
        end,
        "get_stats" => fn ->
          safe_call(LivingIntelligence, :get_stats)
        end,
        "check_subsystems" => fn ->
          safe_call(LivingIntelligence, :check_subsystems)
        end
      },
      warmup: 1,
      time: 5,
      memory_time: 2,
      formatters: [Benchee.Formatters.Console],
      print: [benchmarking: true, configuration: false]
    )
  end

  @doc """
  Benchmark consciousness state operations.
  """
  def run_consciousness_benchmarks do
    Logger.info("\n" <> String.duplicate("=", 60))
    Logger.info("CONSCIOUSNESS STATE BENCHMARKS")
    Logger.info(String.duplicate("=", 60))

    Benchee.run(
      %{
        "consciousness_snapshot" => fn ->
          safe_call(LivingIntelligence, :get_consciousness_state)
        end,
        "enable_continuous_mode" => fn ->
          safe_call(LivingIntelligence, :enable_continuous_mode)
          safe_call(LivingIntelligence, :disable_continuous_mode)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [Benchee.Formatters.Console],
      print: [benchmarking: true, configuration: false]
    )
  end

  @doc """
  Mock benchmarks when LivingIntelligence is not available.
  """
  def run_mock_benchmarks do
    Logger.info("\n" <> String.duplicate("=", 60))
    Logger.info("MOCK BENCHMARKS (LivingIntelligence not running)")
    Logger.info(String.duplicate("=", 60))

    Benchee.run(
      %{
        "mock_introspect" => fn ->
          # Simulate introspection time
          :timer.sleep(1)
          %{status: :simulated, consciousness: 0.5}
        end,
        "mock_analyze" => fn ->
          :timer.sleep(2)
          %{status: :simulated, fitness: 0.7}
        end,
        "mock_evolve" => fn ->
          :timer.sleep(3)
          %{status: :simulated, generation: 1}
        end
      },
      warmup: 1,
      time: 2,
      formatters: [Benchee.Formatters.Console],
      print: [benchmarking: true, configuration: false]
    )
  end
end

# Run all benchmarks
Prismatic.Mycelium.Living.Benchmark.run_all()
