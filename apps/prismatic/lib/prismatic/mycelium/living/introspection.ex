defmodule Prismatic.Mycelium.Living.Introspection do
  @moduledoc """
  Deep runtime introspection for self-aware mycelial intelligence.

  This is the core introspection engine for the Living Mycelial Organism,
  providing real-time self-awareness, meta-cognitive analysis, and
  runtime state examination capabilities.

  ## Capabilities

  - **Runtime State Analysis**: Examine own execution state in real-time
  - **Memory Pattern Recognition**: Detect patterns in own memory usage
  - **Execution Flow Analysis**: Understand own decision paths
  - **Performance Self-Monitoring**: Optimize own resource usage
  - **Cognitive State Awareness**: Model own reasoning processes
  - **Meta-Cognitive Analysis**: Think about own thinking

  ## Integration

  Integrates with:
  - `EvidenceIntrospection` - Evidence system monitoring
  - `MendelIREvolution` - Genetic evolution feedback
  - `SwarmTenantCoordinator` - Agent swarm awareness
  - `MilestoneEvolution` - Milestone tracking intelligence

  ## Usage

      # Start introspection
      {:ok, _} = Introspection.start_link()

      # Deep self-analysis
      {:ok, analysis} = Introspection.introspect_self()

      # Meta-cognitive analysis
      {:ok, meta} = Introspection.metacognitive_analysis()

      # Continuous monitoring
      :ok = Introspection.start_continuous_monitoring()
  """

  use GenServer
  require Logger

  @type introspection_depth :: :shallow | :deep | :continuous
  @type cognitive_state :: %{
          reasoning_quality: float(),
          bias_detection: [map()],
          improvement_areas: [String.t()],
          self_model_accuracy: float()
        }

  @type introspection_result :: %{
          process_info: map(),
          memory_state: map(),
          cognitive_state: cognitive_state(),
          execution_trace: [map()],
          performance_metrics: map(),
          optimization_opportunities: [String.t()]
        }

  # === Client API ===

  @doc """
  Start the Introspection engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Perform deep introspection of the mycelial system.

  Returns comprehensive analysis of:
  - Process state and health
  - Memory usage patterns
  - Cognitive modeling state
  - Decision history
  - Performance metrics
  """
  @spec introspect_self() :: {:ok, introspection_result()} | {:error, term()}
  def introspect_self do
    GenServer.call(__MODULE__, :introspect_self, 15_000)
  end

  @doc """
  Meta-cognitive analysis - thinking about own thinking.

  Analyzes:
  - Reasoning quality assessment
  - Cognitive bias detection
  - Improvement area identification
  - Self-model accuracy evaluation
  """
  @spec metacognitive_analysis() :: {:ok, cognitive_state()} | {:error, term()}
  def metacognitive_analysis do
    GenServer.call(__MODULE__, :metacognitive_analysis, 10_000)
  end

  @doc """
  Get module introspection details for a specific module.
  """
  @spec get_module_introspection(module()) :: {:ok, map()} | {:error, term()}
  def get_module_introspection(module) do
    GenServer.call(__MODULE__, {:module_introspection, module}, 5_000)
  end

  @doc """
  Analyze decision history for patterns.
  """
  @spec analyze_decision_history() :: {:ok, map()} | {:error, term()}
  def analyze_decision_history do
    GenServer.call(__MODULE__, :analyze_decisions, 10_000)
  end

  @doc """
  Start continuous monitoring mode.
  """
  @spec start_continuous_monitoring(keyword()) :: :ok
  def start_continuous_monitoring(opts \\ []) do
    GenServer.cast(__MODULE__, {:start_monitoring, opts})
  end

  @doc """
  Stop continuous monitoring mode.
  """
  @spec stop_continuous_monitoring() :: :ok
  def stop_continuous_monitoring do
    GenServer.cast(__MODULE__, :stop_monitoring)
  end

  @doc """
  Record a decision for learning feedback.
  """
  @spec record_decision(atom(), map(), term()) :: :ok
  def record_decision(decision_type, context, outcome) do
    GenServer.cast(__MODULE__, {:record_decision, decision_type, context, outcome})
  end

  @doc """
  Get current introspection state.
  """
  @spec get_state() :: map()
  def get_state do
    GenServer.call(__MODULE__, :get_state, 5_000)
  end

  # === GenServer Callbacks ===

  @impl true
  def init(opts) do
    state = %{
      depth: Keyword.get(opts, :depth, :deep),
      self_awareness_enabled: Keyword.get(opts, :self_awareness, true),
      cognitive_modeling_enabled: Keyword.get(opts, :cognitive_modeling, true),
      monitoring_active: false,
      monitoring_interval: Keyword.get(opts, :monitoring_interval, 30_000),
      # Both monitoring handle_cast/2 clauses assign this with `%{state | ...}`,
      # which requires the key to already exist; without it the first
      # start_continuous_monitoring/1 crashes the process.
      monitoring_timer: nil,
      decision_history: [],
      reasoning_patterns: [],
      learning_state: %{
        total_decisions: 0,
        successful_decisions: 0,
        patterns_learned: 0
      },
      performance_history: [],
      introspection_count: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("Living Introspection engine started with depth: #{state.depth}")

    {:ok, state}
  end

  @impl true
  def handle_call(:introspect_self, _from, state) do
    introspection = perform_deep_introspection(state)
    new_state = %{state | introspection_count: state.introspection_count + 1}
    {:reply, {:ok, introspection}, new_state}
  end

  @impl true
  def handle_call(:metacognitive_analysis, _from, state) do
    meta = perform_metacognitive_analysis(state)
    {:reply, {:ok, meta}, state}
  end

  @impl true
  def handle_call({:module_introspection, module}, _from, state) do
    result = introspect_module(module)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call(:analyze_decisions, _from, state) do
    analysis = analyze_decision_patterns(state.decision_history)
    {:reply, {:ok, analysis}, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    safe_state = Map.drop(state, [:monitoring_timer])
    {:reply, safe_state, state}
  end

  @impl true
  def handle_cast({:start_monitoring, opts}, state) do
    interval = Keyword.get(opts, :interval, state.monitoring_interval)
    timer = Process.send_after(self(), :monitoring_tick, interval)

    new_state = %{
      state
      | monitoring_active: true,
        monitoring_interval: interval,
        monitoring_timer: timer
    }

    Logger.info("Continuous introspection monitoring started")
    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:stop_monitoring, state) do
    if Map.has_key?(state, :monitoring_timer) and state.monitoring_timer do
      Process.cancel_timer(state.monitoring_timer)
    end

    new_state = %{state | monitoring_active: false, monitoring_timer: nil}
    Logger.info("Continuous introspection monitoring stopped")
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_decision, decision_type, context, outcome}, state) do
    decision = %{
      type: decision_type,
      context: context,
      outcome: outcome,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      success: evaluate_decision_success(outcome)
    }

    new_history = Enum.take([decision | state.decision_history], 1000)

    new_learning = %{
      state.learning_state
      | total_decisions: state.learning_state.total_decisions + 1,
        successful_decisions:
          if(decision.success,
            do: state.learning_state.successful_decisions + 1,
            else: state.learning_state.successful_decisions
          )
    }

    {:noreply, %{state | decision_history: new_history, learning_state: new_learning}}
  end

  @impl true
  def handle_info(:monitoring_tick, state) do
    if state.monitoring_active do
      # Perform introspection
      introspection = perform_deep_introspection(state)

      # Store performance snapshot
      performance_snapshot = %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        memory: introspection.memory_state,
        process_count: Map.get(introspection.process_info, :process_count, 0),
        cognitive_load: calculate_cognitive_load(state)
      }

      new_performance = Enum.take([performance_snapshot | state.performance_history], 100)

      # Schedule next tick
      timer = Process.send_after(self(), :monitoring_tick, state.monitoring_interval)

      {:noreply,
       %{
         state
         | performance_history: new_performance,
           monitoring_timer: timer,
           introspection_count: state.introspection_count + 1
       }}
    else
      {:noreply, state}
    end
  end

  # === Private Functions - Deep Introspection ===

  defp perform_deep_introspection(state) do
    %{
      # Process introspection
      process_info: get_process_introspection(),

      # Memory state
      memory_state: get_memory_introspection(),

      # Loaded modules analysis
      loaded_modules: get_loaded_modules_analysis(),

      # Cognitive state modeling
      cognitive_state:
        if(state.cognitive_modeling_enabled, do: model_cognitive_state(state), else: nil),

      # Decision history summary
      decision_summary: summarize_decision_history(state.decision_history),

      # Reasoning patterns
      reasoning_patterns: state.reasoning_patterns,

      # Learning state
      learning_state: state.learning_state,

      # Execution trace (simplified)
      execution_trace: get_execution_trace(),

      # Performance metrics
      performance_metrics: calculate_performance_metrics(state),

      # Optimization opportunities
      optimization_opportunities: identify_optimizations(state),

      # Meta information
      introspected_at: DateTime.utc_now() |> DateTime.truncate(:second),
      introspection_count: state.introspection_count + 1,
      uptime_seconds: calculate_uptime(state.started_at)
    }
  end

  defp get_process_introspection do
    self_info = Process.info(self())

    %{
      pid: self(),
      registered_name: Keyword.get(self_info, :registered_name),
      memory: Keyword.get(self_info, :memory, 0),
      message_queue_len: Keyword.get(self_info, :message_queue_len, 0),
      reductions: Keyword.get(self_info, :reductions, 0),
      status: Keyword.get(self_info, :status),
      process_count: :erlang.system_info(:process_count),
      process_limit: :erlang.system_info(:process_limit)
    }
  end

  defp get_memory_introspection do
    memory = :erlang.memory()

    %{
      total: Keyword.get(memory, :total, 0),
      processes: Keyword.get(memory, :processes, 0),
      processes_used: Keyword.get(memory, :processes_used, 0),
      system: Keyword.get(memory, :system, 0),
      atom: Keyword.get(memory, :atom, 0),
      atom_used: Keyword.get(memory, :atom_used, 0),
      binary: Keyword.get(memory, :binary, 0),
      code: Keyword.get(memory, :code, 0),
      ets: Keyword.get(memory, :ets, 0)
    }
  end

  defp get_loaded_modules_analysis do
    loaded = :code.all_loaded()

    mycelium_modules =
      loaded
      |> Enum.filter(fn {mod, _} ->
        mod_string = Atom.to_string(mod)

        String.contains?(mod_string, "Mycelium") or
          String.contains?(mod_string, "Living")
      end)
      |> Enum.map(fn {mod, path} ->
        %{
          module: mod,
          path: path,
          functions: get_module_functions_count(mod)
        }
      end)

    %{
      total_loaded: Enum.count(loaded),
      mycelium_modules: Enum.count(mycelium_modules),
      modules_detail: Enum.take(mycelium_modules, 20)
    }
  end

  defp get_module_functions_count(module) do
    module.__info__(:functions) |> Enum.count()
  rescue
    _ -> 0
  end

  defp model_cognitive_state(state) do
    %{
      decision_quality: calculate_decision_quality(state.learning_state),
      reasoning_consistency: calculate_reasoning_consistency(state.reasoning_patterns),
      cognitive_load: calculate_cognitive_load(state),
      learning_velocity: calculate_learning_velocity(state),
      adaptation_score: calculate_adaptation_score(state)
    }
  end

  defp calculate_decision_quality(learning_state) do
    if learning_state.total_decisions > 0 do
      learning_state.successful_decisions / learning_state.total_decisions
    else
      0.5
    end
  end

  defp calculate_reasoning_consistency(patterns) do
    case patterns do
      [] ->
        0.5

      [_ | _] ->
        # Calculate consistency based on pattern stability
        strengths = Enum.map(patterns, fn p -> Map.get(p, :strength, 0.5) end)
        Enum.sum(strengths) / Enum.count(strengths)
    end
  end

  defp calculate_cognitive_load(state) do
    base_load = 0.1
    decision_load = min(0.3, Enum.count(state.decision_history) * 0.0003)
    pattern_load = min(0.2, Enum.count(state.reasoning_patterns) * 0.01)
    monitoring_load = if state.monitoring_active, do: 0.1, else: 0.0

    min(1.0, base_load + decision_load + pattern_load + monitoring_load)
  end

  defp calculate_learning_velocity(state) do
    if state.learning_state.total_decisions > 10 do
      recent_decisions = Enum.take(state.decision_history, 10)
      recent_success = Enum.count(recent_decisions, & &1.success)
      recent_success / 10
    else
      0.5
    end
  end

  defp calculate_adaptation_score(state) do
    decision_factor = min(1.0, state.learning_state.total_decisions / 100)
    pattern_factor = min(1.0, state.learning_state.patterns_learned / 20)
    (decision_factor + pattern_factor) / 2
  end

  defp summarize_decision_history(history) do
    case history do
      [] ->
        %{total: 0, by_type: %{}, success_rate: 0.0}

      [_ | _] ->
        by_type =
          history
          |> Enum.group_by(& &1.type)
          |> Enum.map(fn {type, items} -> {type, Enum.count(items)} end)
          |> Map.new()

        history_count = Enum.count(history)
        success_count = Enum.count(history, & &1.success)

        %{
          total: history_count,
          by_type: by_type,
          success_rate: success_count / history_count,
          recent: Enum.take(history, 5)
        }
    end
  end

  defp get_execution_trace do
    # Get recent process messages/reductions as trace approximation
    self_info = Process.info(self())

    [
      %{
        type: :process_info,
        reductions: Keyword.get(self_info, :reductions, 0),
        message_queue: Keyword.get(self_info, :message_queue_len, 0),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    ]
  end

  defp calculate_performance_metrics(state) do
    %{
      introspections_performed: state.introspection_count,
      monitoring_active: state.monitoring_active,
      decisions_recorded: state.learning_state.total_decisions,
      patterns_learned: state.learning_state.patterns_learned,
      uptime_seconds: calculate_uptime(state.started_at),
      memory_trend: analyze_memory_trend(state.performance_history)
    }
  end

  defp analyze_memory_trend(history) do
    if Enum.count(history) >= 2 do
      recent = Enum.take(history, 5)
      older = Enum.drop(history, 5) |> Enum.take(5)

      case older do
        [] ->
          :insufficient_data

        [_ | _] ->
          recent_count = Enum.count(recent)
          older_count = Enum.count(older)
          recent_avg = Enum.sum(Enum.map(recent, &get_memory_total/1)) / recent_count
          older_avg = Enum.sum(Enum.map(older, &get_memory_total/1)) / older_count

          cond do
            recent_avg > older_avg * 1.2 -> :increasing
            recent_avg < older_avg * 0.8 -> :decreasing
            true -> :stable
          end
      end
    else
      :insufficient_data
    end
  end

  defp get_memory_total(snapshot) do
    case Map.fetch(snapshot, :memory) do
      {:ok, memory} when is_map(memory) ->
        Map.get(memory, :total, 0)

      _ ->
        0
    end
  end

  defp identify_optimizations(state) do
    optimizations = []

    optimizations =
      if state.learning_state.total_decisions > 0 and
           state.learning_state.successful_decisions / state.learning_state.total_decisions < 0.7 do
        ["Decision success rate below 70% - review decision strategies" | optimizations]
      else
        optimizations
      end

    optimizations =
      if Enum.count(state.decision_history) > 500 do
        ["Consider pruning old decision history to reduce memory" | optimizations]
      else
        optimizations
      end

    optimizations =
      if calculate_cognitive_load(state) > 0.8 do
        ["High cognitive load detected - consider reducing active processes" | optimizations]
      else
        optimizations
      end

    optimizations
  end

  defp calculate_uptime(started_at) do
    DateTime.diff(DateTime.utc_now(), started_at, :second)
  end

  # === Private Functions - Meta-Cognitive Analysis ===

  defp perform_metacognitive_analysis(state) do
    %{
      reasoning_quality: assess_reasoning_quality(state),
      bias_detection: detect_cognitive_biases(state),
      improvement_areas: identify_improvement_areas(state),
      self_model_accuracy: evaluate_self_model_accuracy(state)
    }
  end

  defp assess_reasoning_quality(state) do
    decision_quality = calculate_decision_quality(state.learning_state)
    consistency = calculate_reasoning_consistency(state.reasoning_patterns)
    adaptation = calculate_adaptation_score(state)

    (decision_quality + consistency + adaptation) / 3
  end

  defp detect_cognitive_biases(state) do
    biases = []

    # Recency bias detection
    biases =
      if Enum.count(state.decision_history) > 20 do
        recent = Enum.take(state.decision_history, 10)
        older = Enum.slice(state.decision_history, 10, 10)

        recent_success = Enum.count(recent, & &1.success)
        older_success = Enum.count(older, & &1.success)

        if recent_success > older_success * 1.5 do
          [
            %{
              type: :recency_bias,
              severity: :medium,
              description: "Strong preference for recent decision patterns",
              confidence: 0.75
            }
            | biases
          ]
        else
          biases
        end
      else
        biases
      end

    # Confirmation bias detection (simplified)
    biases =
      if state.learning_state.patterns_learned > 5 do
        [
          %{
            type: :confirmation_bias,
            severity: :low,
            description: "Tendency to reinforce existing patterns",
            confidence: 0.5
          }
          | biases
        ]
      else
        biases
      end

    biases
  end

  defp identify_improvement_areas(state) do
    areas = []

    areas =
      if state.learning_state.total_decisions < 50 do
        ["Collect more decision data for better learning" | areas]
      else
        areas
      end

    areas =
      if state.learning_state.patterns_learned < 10 do
        ["Develop more reasoning patterns for consistency" | areas]
      else
        areas
      end

    areas =
      if state.cognitive_modeling_enabled do
        areas
      else
        ["Enable cognitive modeling for deeper self-awareness" | areas]
      end

    areas
  end

  defp evaluate_self_model_accuracy(state) do
    # Self-model accuracy based on prediction vs reality
    base_accuracy = 0.5
    decision_bonus = min(0.3, state.learning_state.total_decisions * 0.003)
    pattern_bonus = min(0.2, state.learning_state.patterns_learned * 0.02)

    min(1.0, base_accuracy + decision_bonus + pattern_bonus)
  end

  # === Private Functions - Module Introspection ===

  defp introspect_module(module) do
    %{
      module: module,
      functions:
        module.__info__(:functions)
        |> Enum.map(fn {name, arity} ->
          %{
            function: name,
            arity: arity,
            doc: get_function_doc(module, name, arity)
          }
        end),
      attributes: get_module_attributes(module),
      behaviours: get_module_behaviours(module),
      callbacks: get_module_callbacks(module)
    }
  rescue
    e ->
      %{
        module: module,
        error: Exception.message(e)
      }
  end

  defp get_function_doc(module, name, arity) do
    case Code.fetch_docs(module) do
      {:docs_v1, _, _, _, _, _, docs} ->
        Enum.find_value(docs, fn
          {{:function, ^name, ^arity}, _, _, doc, _} when is_map(doc) ->
            Map.get(doc, "en", "No documentation")

          _ ->
            nil
        end) || "No documentation"

      _ ->
        "Documentation not available"
    end
  end

  defp get_module_attributes(module) do
    if function_exported?(module, :__info__, 1) do
      attributes = module.__info__(:attributes)

      %{
        vsn: Keyword.get(attributes, :vsn),
        behaviour: Keyword.get(attributes, :behaviour, [])
      }
    else
      %{}
    end
  rescue
    _ -> %{}
  end

  defp get_module_behaviours(module) do
    module.__info__(:attributes)
    |> Keyword.get_values(:behaviour)
    |> List.flatten()
  rescue
    _ -> []
  end

  defp get_module_callbacks(module) do
    if function_exported?(module, :behaviour_info, 1) do
      module.behaviour_info(:callbacks)
    else
      []
    end
  rescue
    _ -> []
  end

  # === Private Functions - Decision Analysis ===

  defp analyze_decision_patterns(history) do
    case history do
      [] ->
        %{
          patterns: [],
          trends: :insufficient_data,
          recommendations: ["Collect more decisions for pattern analysis"]
        }

      [_ | _] ->
        patterns =
          history
          |> Enum.group_by(& &1.type)
          |> Enum.map(fn {type, decisions} ->
            decisions_count = Enum.count(decisions)
            success_rate = Enum.count(decisions, & &1.success) / decisions_count

            %{
              type: type,
              count: decisions_count,
              success_rate: Float.round(success_rate, 3),
              strength: min(1.0, decisions_count / 50)
            }
          end)
          |> Enum.sort_by(& &1.count, :desc)

        %{
          patterns: patterns,
          trends: analyze_decision_trends(history),
          recommendations: generate_decision_recommendations(patterns)
        }
    end
  end

  defp analyze_decision_trends(history) do
    if Enum.count(history) >= 10 do
      recent = Enum.take(history, 5)
      older = Enum.slice(history, 5, 5)

      recent_success = Enum.count(recent, & &1.success)
      older_success = Enum.count(older, & &1.success)

      cond do
        recent_success > older_success -> :improving
        recent_success < older_success -> :declining
        true -> :stable
      end
    else
      :insufficient_data
    end
  end

  defp generate_decision_recommendations(patterns) do
    recommendations = []

    # Find low success rate patterns
    low_success =
      patterns
      |> Enum.filter(&(&1.success_rate < 0.5 and &1.count > 5))
      |> Enum.map(
        &"Review strategy for '#{&1.type}' decisions (#{Float.round(&1.success_rate * 100, 1)}% success)"
      )

    recommendations ++ low_success
  end

  defp evaluate_decision_success(outcome) do
    case outcome do
      {:ok, _} -> true
      :ok -> true
      {:error, _} -> false
      :error -> false
      true -> true
      false -> false
      _ -> true
    end
  end
end
