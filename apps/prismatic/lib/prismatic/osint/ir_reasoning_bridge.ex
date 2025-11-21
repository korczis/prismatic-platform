defmodule Prismatic.OSINT.IRReasoningBridge do
  @moduledoc """
  Bidirectional bridge between OSINT detection and IR/PVM reasoning.

  Enables autonomous intelligence loops with convergence control:
  - OSINT signals → IR reasoning tasks
  - IR reasoning results → new OSINT signals
  - Feedback loop management with safety controls

  ## Architecture

  ```
  OSINT.SignalProcessor
       ↓
  IRReasoningBridge (coordination layer)
       ↓
       ├─→ IR.Pipeline (reasoning execution)
       ├─→ IR.SignalGenerator (pattern detection)
       ├─→ FeedbackLoopControls (safety)
       └─→ MycelialCoordinator (propagation)
  ```

  ## Feedback Loop Flow

  1. **Signal → Task**: Convert OSINT signal to IR reasoning task
  2. **Execute**: Run IR/PVM reasoning on signal patterns
  3. **Results → Signals**: Extract patterns from IR graph → new signals
  4. **Convergence Check**: Detect loop termination conditions
  5. **Propagate**: Emit new signals via MycelialCoordinator

  ## Safety Controls

  - **Max iterations**: 5 (absolute limit)
  - **Convergence threshold**: 0.95 (95% similarity)
  - **Rate limiting**: 100 signals/minute per session
  - **Circuit breaker**: Auto-open on signal explosion
  - **Depth limit**: 5 levels maximum

  ## Usage

      # Convert signals to reasoning tasks
      {:ok, tasks} = IRReasoningBridge.signals_to_reasoning_tasks(signals)

      # Execute reasoning on single task
      {:ok, graph} = IRReasoningBridge.execute_reasoning(task)

      # Run feedback loop with convergence
      {:ok, result} = IRReasoningBridge.feedback_loop(initial_signal,
        max_iterations: 5,
        enable_feedback: true
      )

      # Convert IR results back to signals
      {:ok, new_signals} = IRReasoningBridge.reasoning_results_to_signals(graph)
  """

  require Logger

  alias Prismatic.SessionContext
  alias Prismatic.Detection.Signal
  alias Prismatic.OSINT.{FeedbackLoopControls, SignalProcessor}
  alias Prismatic.SessionContext.MycelialCoordinator

  @type reasoning_task :: %{
          id: String.t(),
          type:
            :pattern_analysis | :correlation_detection | :anomaly_reasoning | :threat_assessment,
          input_signals: [Signal.t()],
          context: map(),
          priority: :low | :normal | :high,
          metadata: map()
        }

  @type loop_result :: %{
          converged: boolean(),
          iterations: non_neg_integer(),
          final_signals: [Signal.t()],
          final_graph: map(),
          duration_ms: non_neg_integer(),
          all_signals: [Signal.t()],
          termination_reason:
            :converged | :max_iterations | :depth_exceeded | :rate_limited | :infinite_loop
        }

  @max_iterations 5
  @default_reasoning_timeout 30_000

  ## ============================================================================
  ## PUBLIC API - Signal to Reasoning Conversion
  ## ============================================================================

  @doc """
  Convert OSINT signals into IR reasoning tasks.

  Analyzes signal patterns and creates reasoning tasks for IR/PVM execution.

  ## Parameters

  - `signals` - List of Signal structs from OSINT detection

  ## Returns

  - `{:ok, [reasoning_task()]}` - List of reasoning tasks
  - `{:error, term()}` - Conversion error

  ## Examples

      signals = [
        Signal.new!(score: 0.9, category: :threat, severity: :high, source: "breach"),
        Signal.new!(score: 0.7, category: :anomaly, severity: :medium, source: "dns")
      ]

      {:ok, tasks} = IRReasoningBridge.signals_to_reasoning_tasks(signals)
      # => [
      #   %{id: "task_...", type: :threat_assessment, input_signals: [signal1], ...},
      #   %{id: "task_...", type: :anomaly_reasoning, input_signals: [signal2], ...}
      # ]
  """
  @spec signals_to_reasoning_tasks([Signal.t()]) :: {:ok, [reasoning_task()]} | {:error, term()}
  def signals_to_reasoning_tasks(signals) when is_list(signals) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("[IRReasoningBridge] Converting signals to reasoning tasks",
      signal_count: length(signals)
    )

    tasks =
      signals
      |> group_signals_by_reasoning_type()
      |> Enum.map(&create_reasoning_task/1)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    Logger.info("[IRReasoningBridge] Reasoning tasks created",
      task_count: length(tasks),
      duration_ms: duration_ms
    )

    emit_telemetry([:signals_to_tasks, :completed], %{
      duration_ms: duration_ms,
      signal_count: length(signals),
      task_count: length(tasks)
    })

    {:ok, tasks}
  end

  ## ============================================================================
  ## PUBLIC API - Reasoning Execution
  ## ============================================================================

  @doc """
  Execute IR reasoning on signal patterns.

  Runs IR/PVM reasoning pipeline on reasoning task to generate insights graph.

  ## Parameters

  - `task` - Reasoning task struct
  - `opts` - Execution options:
    - `:timeout` - Execution timeout (default: 30s)
    - `:session_id` - SessionContext ID for state persistence

  ## Returns

  - `{:ok, graph}` - IR graph with reasoning results
  - `{:error, term()}` - Reasoning execution error

  ## Examples

      task = %{
        id: "task_abc",
        type: :threat_assessment,
        input_signals: [signal1, signal2],
        context: %{},
        priority: :high
      }

      {:ok, graph} = IRReasoningBridge.execute_reasoning(task,
        timeout: 30_000,
        session_id: "session-123"
      )
  """
  @spec execute_reasoning(reasoning_task(), map()) :: {:ok, map()} | {:error, term()}
  def execute_reasoning(%{id: task_id, input_signals: input_signals} = task, opts \\ %{}) do
    start_time = System.monotonic_time(:millisecond)
    timeout = Map.get(opts, :timeout, @default_reasoning_timeout)

    Logger.info("[IRReasoningBridge] Executing reasoning task",
      task_id: task_id,
      task_type: task.type,
      signal_count: length(input_signals)
    )

    # Build IR reasoning input from signals
    reasoning_input = build_reasoning_input(task)

    # Execute reasoning (mock for now - would call actual IR.Pipeline)
    result = execute_reasoning_pipeline(reasoning_input, timeout)

    case result do
      {:ok, graph} ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.info("[IRReasoningBridge] Reasoning completed",
          task_id: task_id,
          duration_ms: duration_ms,
          node_count: length(Map.get(graph, :nodes, []))
        )

        emit_telemetry(
          [:reasoning, :completed],
          %{
            duration_ms: duration_ms,
            node_count: length(Map.get(graph, :nodes, []))
          },
          %{
            task_type: task.type
          }
        )

        {:ok, graph}

      {:error, reason} = error ->
        Logger.error("[IRReasoningBridge] Reasoning failed",
          task_id: task_id,
          error: inspect(reason)
        )

        error
    end
  end

  ## ============================================================================
  ## PUBLIC API - Results to Signals Conversion
  ## ============================================================================

  @doc """
  Convert IR reasoning results back to OSINT signals.

  Analyzes IR graph patterns and generates new detection signals for further
  investigation or reporting.

  ## Parameters

  - `graph` - IR graph from reasoning execution

  ## Returns

  - `{:ok, [Signal.t()]}` - List of generated signals
  - `{:error, term()}` - Conversion error

  ## Examples

      graph = %{
        nodes: [
          %{id: "n1", type: "pattern", confidence: 0.85},
          %{id: "n2", type: "anomaly", confidence: 0.72}
        ],
        edges: [%{from: "n1", to: "n2", relationship: "relates_to"}]
      }

      {:ok, signals} = IRReasoningBridge.reasoning_results_to_signals(graph)
      # => [
      #   %Signal{category: :pattern, score: 0.85, source: "ir_reasoning", ...},
      #   %Signal{category: :anomaly, score: 0.72, source: "ir_reasoning", ...}
      # ]
  """
  @spec reasoning_results_to_signals(map()) :: {:ok, [Signal.t()]} | {:error, term()}
  def reasoning_results_to_signals(graph) when is_map(graph) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("[IRReasoningBridge] Converting IR results to signals",
      node_count: length(Map.get(graph, :nodes, []))
    )

    # Generate signals from graph patterns
    {:ok, patterns} = Prismatic.IR.SignalGenerator.analyze_graph(graph)

    {:ok, signals} =
      Prismatic.IR.SignalGenerator.patterns_to_signals(
        patterns,
        %{source: "ir_reasoning_bridge"}
      )

    duration_ms = System.monotonic_time(:millisecond) - start_time

    Logger.info("[IRReasoningBridge] Signals generated from IR results",
      signal_count: length(signals),
      duration_ms: duration_ms
    )

    emit_telemetry([:results_to_signals, :completed], %{
      duration_ms: duration_ms,
      signal_count: length(signals)
    })

    {:ok, signals}
  end

  ## ============================================================================
  ## PUBLIC API - Feedback Loop
  ## ============================================================================

  @doc """
  Execute feedback loop with convergence detection.

  Runs iterative OSINT → IR → OSINT loop until convergence or limits reached.

  ## Parameters

  - `initial_signal` - Starting signal for feedback loop
  - `opts` - Loop options:
    - `:max_iterations` - Maximum iterations (default: 5)
    - `:enable_feedback` - Enable signal regeneration (default: true)
    - `:session_id` - SessionContext ID for tracking
    - `:timeout` - Per-iteration timeout (default: 30s)

  ## Returns

  - `{:ok, loop_result()}` - Completed loop with convergence status
  - `{:error, term()}` - Loop execution error

  ## Examples

      signal = Signal.new!(score: 0.9, category: :threat, severity: :high, source: "test")

      {:ok, result} = IRReasoningBridge.feedback_loop(signal,
        max_iterations: 5,
        session_id: "session-123"
      )

      result
      # => %{
      #   converged: true,
      #   iterations: 3,
      #   final_signals: [...],
      #   final_graph: %{nodes: [...], edges: [...]},
      #   duration_ms: 4532,
      #   termination_reason: :converged
      # }
  """
  @spec feedback_loop(Signal.t(), map()) :: {:ok, loop_result()} | {:error, term()}
  def feedback_loop(%Signal{} = initial_signal, opts \\ %{}) do
    start_time = System.monotonic_time(:millisecond)
    max_iterations = Map.get(opts, :max_iterations, @max_iterations)
    session_id = Map.get(opts, :session_id, "feedback-#{:erlang.phash2(initial_signal.id)}")

    Logger.info("[IRReasoningBridge] Starting feedback loop",
      session_id: session_id,
      initial_signal_id: initial_signal.id,
      max_iterations: max_iterations
    )

    # Initialize ETS tables for safety controls
    FeedbackLoopControls.init_ets_tables()

    # Check circuit breaker before starting
    case FeedbackLoopControls.check_circuit_breaker(session_id) do
      :ok ->
        # Initialize loop state
        initial_state = %{
          iteration: 0,
          current_signals: [initial_signal],
          signal_history: [],
          graph_history: [],
          started_at: DateTime.utc_now(),
          last_progress: DateTime.utc_now(),
          all_signals: [initial_signal]
        }

        # Execute loop
        case execute_feedback_iterations(initial_state, opts, session_id) do
          {:ok, final_state} ->
            duration_ms = System.monotonic_time(:millisecond) - start_time

            result = %{
              converged: final_state.converged,
              iterations: final_state.iteration,
              final_signals: final_state.current_signals,
              final_graph: List.first(final_state.graph_history),
              duration_ms: duration_ms,
              all_signals: final_state.all_signals,
              termination_reason: final_state.termination_reason
            }

            Logger.info("[IRReasoningBridge] Feedback loop completed",
              session_id: session_id,
              iterations: result.iterations,
              converged: result.converged,
              duration_ms: duration_ms,
              termination_reason: result.termination_reason
            )

            emit_telemetry(
              [:feedback_loop, :completed],
              %{
                duration_ms: duration_ms,
                iterations: result.iterations,
                signal_count: length(result.all_signals)
              },
              %{
                converged: result.converged,
                termination_reason: result.termination_reason
              }
            )

            {:ok, result}

          {:error, reason} = error ->
            Logger.error("[IRReasoningBridge] Feedback loop failed",
              session_id: session_id,
              error: inspect(reason)
            )

            error
        end

      {:error, :rate_limited} = error ->
        Logger.warning("[IRReasoningBridge] Feedback loop blocked by circuit breaker",
          session_id: session_id
        )

        error
    end
  end

  @doc """
  Check if feedback loop has converged.

  ## Parameters

  - `state` - Loop state with history

  ## Returns

  - `true` if converged
  - `false` otherwise
  """
  @spec converged?(map()) :: boolean()
  def converged?(%{graph_history: graph_history}) do
    FeedbackLoopControls.check_convergence(graph_history)
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Signal Grouping
  ## ============================================================================

  @spec group_signals_by_reasoning_type([Signal.t()]) :: [{atom(), [Signal.t()]}]
  defp group_signals_by_reasoning_type(signals) do
    signals
    |> Enum.group_by(&determine_reasoning_type/1)
    |> Enum.to_list()
  end

  @spec determine_reasoning_type(Signal.t()) :: atom()
  defp determine_reasoning_type(%Signal{category: :threat}), do: :threat_assessment
  defp determine_reasoning_type(%Signal{category: :anomaly}), do: :anomaly_reasoning
  defp determine_reasoning_type(%Signal{category: :pattern}), do: :pattern_analysis
  defp determine_reasoning_type(%Signal{category: :correlation}), do: :correlation_detection
  defp determine_reasoning_type(%Signal{category: :indicator}), do: :threat_assessment

  @spec create_reasoning_task({atom(), [Signal.t()]}) :: reasoning_task()
  defp create_reasoning_task({reasoning_type, signals}) do
    task_id = "task_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"

    %{
      id: task_id,
      type: reasoning_type,
      input_signals: signals,
      context: build_task_context(signals),
      priority: determine_task_priority(signals),
      metadata: %{
        created_at: DateTime.utc_now(),
        signal_count: length(signals),
        avg_score: Enum.sum(Enum.map(signals, & &1.score)) / length(signals)
      }
    }
  end

  @spec build_task_context([Signal.t()]) :: map()
  defp build_task_context(signals) do
    %{
      signal_categories: Enum.frequencies_by(signals, & &1.category),
      signal_severities: Enum.frequencies_by(signals, & &1.severity),
      sources: Enum.map(signals, & &1.source) |> Enum.uniq(),
      evidence_types: extract_all_evidence_types(signals)
    }
  end

  @spec determine_task_priority([Signal.t()]) :: :low | :normal | :high
  defp determine_task_priority(signals) do
    avg_score = Enum.sum(Enum.map(signals, & &1.score)) / length(signals)

    cond do
      avg_score >= 0.8 -> :high
      avg_score >= 0.5 -> :normal
      true -> :low
    end
  end

  @spec extract_all_evidence_types([Signal.t()]) :: [atom()]
  defp extract_all_evidence_types(signals) do
    signals
    |> Enum.flat_map(& &1.evidence)
    |> Enum.map(fn evidence ->
      Map.get(evidence, :type, Map.get(evidence, "type", :unknown))
    end)
    |> Enum.uniq()
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Reasoning Execution
  ## ============================================================================

  @spec build_reasoning_input(reasoning_task()) :: map()
  defp build_reasoning_input(%{input_signals: input_signals, context: context}) do
    %{
      signals: Enum.map(input_signals, &Signal.to_map/1),
      context: context,
      reasoning_mode: :pattern_extraction,
      options: %{
        depth: 3,
        breadth: 5
      }
    }
  end

  @spec execute_reasoning_pipeline(map(), non_neg_integer()) :: {:ok, map()} | {:error, term()}
  defp execute_reasoning_pipeline(input, _timeout) do
    # Mock IR reasoning execution (would call actual IR.Pipeline in production)
    # Generate a simple graph based on input signals
    signals = Map.get(input, :signals, [])

    nodes =
      Enum.map(signals, fn signal ->
        %{
          id: Map.get(signal, :id, Map.get(signal, "id")),
          type: Map.get(signal, :category, Map.get(signal, "category")),
          confidence: Map.get(signal, :score, Map.get(signal, "score", 0.5))
        }
      end)

    edges =
      if length(nodes) >= 2 do
        [%{from: Enum.at(nodes, 0).id, to: Enum.at(nodes, 1).id, relationship: "correlates_with"}]
      else
        []
      end

    graph = %{
      nodes: nodes,
      edges: edges,
      metadata: %{
        reasoning_type: :pattern_extraction,
        execution_time: DateTime.utc_now()
      }
    }

    {:ok, graph}
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Feedback Loop Execution
  ## ============================================================================

  @spec execute_feedback_iterations(map(), map(), String.t()) :: {:ok, map()} | {:error, term()}
  defp execute_feedback_iterations(state, opts, session_id) do
    max_iterations = Map.get(opts, :max_iterations, @max_iterations)

    # Check termination conditions
    cond do
      state.iteration >= max_iterations ->
        {:ok, Map.merge(state, %{converged: false, termination_reason: :max_iterations})}

      FeedbackLoopControls.detect_infinite_loop(state) ->
        {:ok, Map.merge(state, %{converged: false, termination_reason: :infinite_loop})}

      FeedbackLoopControls.check_convergence(state.graph_history) ->
        {:ok, Map.merge(state, %{converged: true, termination_reason: :converged})}

      FeedbackLoopControls.check_depth_limit(state.iteration) == {:error, :depth_exceeded} ->
        {:ok, Map.merge(state, %{converged: false, termination_reason: :depth_exceeded})}

      FeedbackLoopControls.check_circuit_breaker(session_id) == {:error, :rate_limited} ->
        {:ok, Map.merge(state, %{converged: false, termination_reason: :rate_limited})}

      true ->
        # Execute next iteration
        case execute_single_iteration(state, opts, session_id) do
          {:ok, next_state} ->
            execute_feedback_iterations(next_state, opts, session_id)

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  @spec execute_single_iteration(map(), map(), String.t()) :: {:ok, map()} | {:error, term()}
  defp execute_single_iteration(state, opts, session_id) do
    # Convert current signals to reasoning tasks
    {:ok, tasks} = signals_to_reasoning_tasks(state.current_signals)

    # Execute reasoning on first task (simplified - would run all tasks in production)
    task = List.first(tasks)

    case execute_reasoning(task, opts) do
      {:ok, graph} ->
        # Convert reasoning results to new signals
        {:ok, new_signals} = reasoning_results_to_signals(graph)

        # Deduplicate signals
        unique_signals = FeedbackLoopControls.deduplicate_signals(new_signals)

        # Log signal generation for rate limiting
        Enum.each(unique_signals, fn _signal ->
          FeedbackLoopControls.log_signal_generation(session_id)
        end)

        # Propagate signals via MycelialCoordinator (if session available)
        if Map.has_key?(opts, :session_context) do
          ctx = Map.get(opts, :session_context)
          MycelialCoordinator.propagate_signals(ctx, unique_signals)
        end

        # Update state
        next_state = %{
          state
          | iteration: state.iteration + 1,
            current_signals: unique_signals,
            signal_history: [unique_signals | state.signal_history],
            graph_history: [graph | state.graph_history],
            last_progress: DateTime.utc_now(),
            all_signals: state.all_signals ++ unique_signals
        }

        {:ok, next_state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## ============================================================================
  ## TELEMETRY
  ## ============================================================================

  @spec emit_telemetry([atom()], map(), map()) :: :ok
  defp emit_telemetry(event_name, measurements, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :osint, :ir_reasoning_bridge] ++ event_name,
      measurements,
      metadata
    )

    :ok
  end
end
