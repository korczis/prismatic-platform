defmodule Prismatic.OSINT.FeedbackLoopControls do
  @moduledoc """
  Safety controls for OSINT ↔ IR reasoning feedback loops.

  Prevents infinite loops, signal explosion, and resource exhaustion through:
  - Circuit breakers for rapid signal generation
  - Infinite loop detection
  - Convergence analysis
  - Signal deduplication
  - Depth limit enforcement

  ## Architecture

  ```
  FeedbackLoopControls (safety layer)
       ↓
       ├─→ CircuitBreaker (rate limiting)
       ├─→ ConvergenceDetector (termination condition)
       ├─→ LoopDetector (cycle prevention)
       ├─→ Deduplicator (signal uniqueness)
       └─→ DepthGuard (recursion limit)
  ```

  ## Safety Thresholds

  - **Max iterations**: 5 (absolute limit)
  - **Convergence threshold**: 0.95 (95% similarity)
  - **Rate limit**: 100 signals per minute per session
  - **Max depth**: 5 levels
  - **Circuit breaker window**: 60 seconds

  ## Usage

      # Check circuit breaker before starting loop
      case FeedbackLoopControls.check_circuit_breaker(session_id) do
        :ok -> proceed_with_loop()
        {:error, :rate_limited} -> {:error, :too_many_signals}
      end

      # Detect infinite loop
      if FeedbackLoopControls.detect_infinite_loop(loop_state) do
        {:error, :infinite_loop_detected}
      end

      # Check convergence
      if FeedbackLoopControls.check_convergence(graph_history) do
        {:ok, :converged}
      end
  """

  require Logger

  # Safety configuration
  @max_iterations 5
  @convergence_threshold 0.95
  @rate_limit_window_ms 60_000
  @max_signals_per_minute 100
  @max_depth 5
  @circuit_breaker_reset_timeout :timer.minutes(5)

  @type loop_state :: %{
          iteration: non_neg_integer(),
          signal_history: [map()],
          graph_history: [map()],
          started_at: DateTime.t(),
          last_progress: DateTime.t()
        }

  @type circuit_breaker_state :: %{
          status: :open | :half_open | :closed,
          failure_count: non_neg_integer(),
          last_failure_at: DateTime.t() | nil,
          success_count: non_neg_integer()
        }

  ## ============================================================================
  ## PUBLIC API - Circuit Breaker
  ## ============================================================================

  @doc """
  Check circuit breaker for session-specific rate limiting.

  Prevents signal explosion by limiting signal generation rate per session.

  ## Parameters

  - `session_id` - SessionContext ID

  ## Returns

  - `:ok` - Circuit is closed, proceed with operation
  - `{:error, :rate_limited}` - Circuit is open, too many signals

  ## Examples

      iex> FeedbackLoopControls.check_circuit_breaker("session-123")
      :ok

      # After 100 signals in 60s
      iex> FeedbackLoopControls.check_circuit_breaker("session-123")
      {:error, :rate_limited}
  """
  @spec check_circuit_breaker(String.t()) :: :ok | {:error, :rate_limited}
  def check_circuit_breaker(session_id) when is_binary(session_id) do
    circuit_state = get_circuit_state(session_id)

    case circuit_state.status do
      :closed ->
        # Check signal count in window
        signal_count = count_recent_signals(session_id, @rate_limit_window_ms)

        if signal_count >= @max_signals_per_minute do
          open_circuit(session_id)

          Logger.warning(
            "[FeedbackLoopControls] Circuit breaker opened for session #{session_id}",
            signal_count: signal_count,
            window_ms: @rate_limit_window_ms
          )

          {:error, :rate_limited}
        else
          :ok
        end

      :open ->
        # Check if reset timeout elapsed
        if circuit_should_reset?(circuit_state) do
          half_open_circuit(session_id)
          :ok
        else
          {:error, :rate_limited}
        end

      :half_open ->
        # Allow limited traffic to test recovery
        :ok
    end
  end

  ## ============================================================================
  ## PUBLIC API - Loop Detection
  ## ============================================================================

  @doc """
  Detect infinite loops in feedback iteration.

  Identifies infinite loops by detecting:
  - No progress for 2+ consecutive iterations
  - Identical signal patterns repeating
  - Stalled execution (no new signals or graphs)

  ## Parameters

  - `state` - Loop state with iteration history

  ## Returns

  - `true` if infinite loop detected
  - `false` otherwise

  ## Examples

      state = %{
        iteration: 3,
        signal_history: [signals1, signals2, signals3],
        graph_history: [graph1, graph2, graph3],
        started_at: ~U[2025-11-19 10:00:00Z],
        last_progress: ~U[2025-11-19 10:00:01Z]
      }

      iex> FeedbackLoopControls.detect_infinite_loop(state)
      false
  """
  @spec detect_infinite_loop(loop_state()) :: boolean()
  def detect_infinite_loop(%{iteration: iteration}) when iteration > @max_iterations do
    Logger.warning("[FeedbackLoopControls] Max iterations exceeded",
      iteration: iteration,
      max_iterations: @max_iterations
    )

    true
  end

  def detect_infinite_loop(%{signal_history: signal_history})
      when length(signal_history) < 2 do
    # Need at least 2 iterations to detect loops
    false
  end

  def detect_infinite_loop(%{signal_history: signal_history} = state) do
    # Check for stalled execution (no progress in last 2 iterations)
    stalled? = check_stalled_execution(state)

    # Check for repeating signal patterns
    repeating? = check_repeating_patterns(signal_history)

    stalled? or repeating?
  end

  ## ============================================================================
  ## PUBLIC API - Convergence Detection
  ## ============================================================================

  @doc """
  Check if reasoning loop has converged.

  Convergence is detected when:
  - Graph similarity > 95% between consecutive iterations
  - No new insights generated
  - Signal patterns stabilize

  ## Parameters

  - `graph_history` - List of IR graphs from consecutive iterations

  ## Returns

  - `true` if converged
  - `false` otherwise

  ## Examples

      graphs = [graph1, graph2, graph3]  # Very similar graphs

      iex> FeedbackLoopControls.check_convergence(graphs)
      true
  """
  @spec check_convergence([map()]) :: boolean()
  def check_convergence([]), do: false
  def check_convergence([_single_graph]), do: false

  def check_convergence(graph_history) when length(graph_history) >= 2 do
    # Compare last two graphs for similarity
    [latest | [previous | _rest]] = graph_history

    similarity = calculate_graph_similarity(latest, previous)

    converged = similarity >= @convergence_threshold

    if converged do
      Logger.info("[FeedbackLoopControls] Convergence detected",
        similarity: similarity,
        threshold: @convergence_threshold
      )
    end

    converged
  end

  ## ============================================================================
  ## PUBLIC API - Signal Deduplication
  ## ============================================================================

  @doc """
  Deduplicate signals to prevent redundant processing.

  Removes duplicate signals based on:
  - Signal ID
  - Content hash (category + source + evidence types)

  ## Parameters

  - `signals` - List of signals to deduplicate

  ## Returns

  - List of unique signals

  ## Examples

      signals = [signal1, signal2, signal1]  # signal1 duplicated

      iex> FeedbackLoopControls.deduplicate_signals(signals)
      [signal1, signal2]  # Only unique signals
  """
  @spec deduplicate_signals([Prismatic.Detection.Signal.t()]) ::
          [Prismatic.Detection.Signal.t()]
  def deduplicate_signals(signals) when is_list(signals) do
    signals
    |> Enum.uniq_by(fn signal ->
      # Create unique hash from signal properties
      {signal.id, signal.category, signal.source, extract_evidence_types(signal.evidence)}
    end)
  end

  ## ============================================================================
  ## PUBLIC API - Depth Limit
  ## ============================================================================

  @doc """
  Check if depth limit exceeded.

  Prevents deep recursion by enforcing maximum feedback loop depth.

  ## Parameters

  - `current_depth` - Current iteration depth

  ## Returns

  - `:ok` if within limit
  - `{:error, :depth_exceeded}` if depth limit reached

  ## Examples

      iex> FeedbackLoopControls.check_depth_limit(3)
      :ok

      iex> FeedbackLoopControls.check_depth_limit(6)
      {:error, :depth_exceeded}
  """
  @spec check_depth_limit(non_neg_integer()) :: :ok | {:error, :depth_exceeded}
  def check_depth_limit(current_depth) when current_depth <= @max_depth, do: :ok

  def check_depth_limit(current_depth) do
    Logger.warning("[FeedbackLoopControls] Depth limit exceeded",
      current_depth: current_depth,
      max_depth: @max_depth
    )

    {:error, :depth_exceeded}
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Circuit Breaker
  ## ============================================================================

  @spec get_circuit_state(String.t()) :: circuit_breaker_state()
  defp get_circuit_state(session_id) do
    # Retrieve circuit state from ETS (or initialize)
    case :ets.lookup(:feedback_loop_circuits, session_id) do
      [{^session_id, state}] ->
        state

      [] ->
        initial_state = %{
          status: :closed,
          failure_count: 0,
          last_failure_at: nil,
          success_count: 0
        }

        :ets.insert(:feedback_loop_circuits, {session_id, initial_state})
        initial_state
    end
  end

  @spec open_circuit(String.t()) :: :ok
  defp open_circuit(session_id) do
    state = get_circuit_state(session_id)

    updated_state = %{
      state
      | status: :open,
        failure_count: state.failure_count + 1,
        last_failure_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    :ets.insert(:feedback_loop_circuits, {session_id, updated_state})
    :ok
  end

  @spec half_open_circuit(String.t()) :: :ok
  defp half_open_circuit(session_id) do
    state = get_circuit_state(session_id)

    updated_state = %{state | status: :half_open, success_count: 0}

    :ets.insert(:feedback_loop_circuits, {session_id, updated_state})
    :ok
  end

  @spec circuit_should_reset?(circuit_breaker_state()) :: boolean()
  defp circuit_should_reset?(%{last_failure_at: nil}), do: false

  defp circuit_should_reset?(%{last_failure_at: last_failure_at}) do
    elapsed_ms =
      DateTime.diff(
        DateTime.utc_now() |> DateTime.truncate(:second),
        last_failure_at,
        :millisecond
      )

    elapsed_ms >= @circuit_breaker_reset_timeout
  end

  @spec count_recent_signals(String.t(), non_neg_integer()) :: non_neg_integer()
  defp count_recent_signals(session_id, window_ms) do
    # Query signal count from ETS signal log
    cutoff_time =
      DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -window_ms, :millisecond)

    case :ets.lookup(:feedback_loop_signal_log, session_id) do
      [{^session_id, signal_timestamps}] ->
        Enum.count(signal_timestamps, fn timestamp ->
          DateTime.compare(timestamp, cutoff_time) == :gt
        end)

      [] ->
        0
    end
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Loop Detection
  ## ============================================================================

  @spec check_stalled_execution(loop_state()) :: boolean()
  defp check_stalled_execution(%{
         signal_history: signal_history,
         graph_history: graph_history
       })
       when length(signal_history) >= 2 and length(graph_history) >= 2 do
    # Compare last two iterations
    [latest_signals, prev_signals | _] = signal_history
    [latest_graph, prev_graph | _] = graph_history

    # Not stalled if both signal lists are empty (early iterations)
    if Enum.empty?(latest_signals) and Enum.empty?(prev_signals) do
      false
    else
      # Stalled if identical non-empty signals and graphs
      signals_identical =
        MapSet.equal?(
          MapSet.new(Enum.map(latest_signals, & &1.id)),
          MapSet.new(Enum.map(prev_signals, & &1.id))
        )

      graphs_identical = latest_graph == prev_graph

      signals_identical and graphs_identical
    end
  end

  defp check_stalled_execution(_state), do: false

  @spec check_repeating_patterns([list()]) :: boolean()
  defp check_repeating_patterns(signal_history) when length(signal_history) >= 3 do
    # Check if last 2 iterations match pattern from 2 iterations ago
    [latest, prev, older | _] = signal_history

    # Skip check if all lists are empty (early iterations)
    if Enum.empty?(latest) and Enum.empty?(prev) and Enum.empty?(older) do
      false
    else
      latest_pattern = extract_signal_pattern(latest)
      prev_pattern = extract_signal_pattern(prev)
      older_pattern = extract_signal_pattern(older)

      # Pattern repeats if latest matches older (cycle detected)
      # Only flag if patterns are non-empty and matching
      non_empty_pattern = MapSet.size(latest_pattern) > 0

      non_empty_pattern and (latest_pattern == older_pattern or prev_pattern == older_pattern)
    end
  end

  defp check_repeating_patterns(_signal_history), do: false

  @spec extract_signal_pattern(list()) :: MapSet.t()
  defp extract_signal_pattern(signals) do
    signals
    |> Enum.map(fn signal ->
      {signal.category, signal.source, extract_evidence_types(signal.evidence)}
    end)
    |> MapSet.new()
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Convergence
  ## ============================================================================

  @spec calculate_graph_similarity(map(), map()) :: float()
  defp calculate_graph_similarity(graph1, graph2) do
    # Calculate similarity based on:
    # 1. Node count similarity
    # 2. Edge count similarity
    # 3. Node type distribution similarity

    nodes1 = Map.get(graph1, "nodes", Map.get(graph1, :nodes, []))
    nodes2 = Map.get(graph2, "nodes", Map.get(graph2, :nodes, []))
    edges1 = Map.get(graph1, "edges", Map.get(graph1, :edges, []))
    edges2 = Map.get(graph2, "edges", Map.get(graph2, :edges, []))

    node_count_sim = size_similarity(length(nodes1), length(nodes2))
    edge_count_sim = size_similarity(length(edges1), length(edges2))
    node_type_sim = type_distribution_similarity(nodes1, nodes2)

    # Weighted average
    node_count_sim * 0.3 + edge_count_sim * 0.3 + node_type_sim * 0.4
  end

  @spec size_similarity(non_neg_integer(), non_neg_integer()) :: float()
  defp size_similarity(count1, count2) when count1 == 0 and count2 == 0, do: 1.0

  defp size_similarity(count1, count2) do
    max_count = Enum.max([count1, count2])
    min_count = Enum.min([count1, count2])
    min_count / max_count
  end

  @spec type_distribution_similarity([map()], [map()]) :: float()
  defp type_distribution_similarity(nodes1, nodes2) do
    types1 =
      Enum.frequencies_by(nodes1, fn node ->
        Map.get(node, "type", Map.get(node, :type, :unknown))
      end)

    types2 =
      Enum.frequencies_by(nodes2, fn node ->
        Map.get(node, "type", Map.get(node, :type, :unknown))
      end)

    # Jaccard similarity of type distributions
    all_types = MapSet.union(MapSet.new(Map.keys(types1)), MapSet.new(Map.keys(types2)))

    if MapSet.size(all_types) == 0 do
      1.0
    else
      similarity_sum =
        Enum.reduce(all_types, 0.0, fn type, acc ->
          count1 = Map.get(types1, type, 0)
          count2 = Map.get(types2, type, 0)
          max_val = Enum.max([count1, count2, 1])
          acc + Enum.min([count1, count2]) / max_val
        end)

      similarity_sum / MapSet.size(all_types)
    end
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Deduplication
  ## ============================================================================

  @spec extract_evidence_types([map()]) :: MapSet.t()
  defp extract_evidence_types(evidence) do
    evidence
    |> Enum.map(fn item ->
      Map.get(item, :type, Map.get(item, "type", :unknown))
    end)
    |> MapSet.new()
  end

  ## ============================================================================
  ## ETS INITIALIZATION
  ## ============================================================================

  @doc """
  Initialize ETS tables for circuit breaker and signal logging.

  Called automatically on application startup.
  """
  @spec init_ets_tables() :: :ok
  def init_ets_tables do
    # Circuit breaker state table
    unless :ets.whereis(:feedback_loop_circuits) != :undefined do
      :ets.new(:feedback_loop_circuits, [:set, :public, :named_table])
    end

    # Signal timestamp log table
    unless :ets.whereis(:feedback_loop_signal_log) != :undefined do
      :ets.new(:feedback_loop_signal_log, [:set, :public, :named_table])
    end

    :ok
  end

  @doc """
  Log signal generation for rate limiting.

  Called automatically by IRReasoningBridge after signal generation.
  """
  @spec log_signal_generation(String.t(), DateTime.t()) :: :ok
  def log_signal_generation(
        session_id,
        timestamp \\ DateTime.utc_now() |> DateTime.truncate(:second)
      )
      when is_binary(session_id) do
    existing_timestamps =
      case :ets.lookup(:feedback_loop_signal_log, session_id) do
        [{^session_id, timestamps}] -> timestamps
        [] -> []
      end

    # Keep only recent timestamps (within window)
    cutoff_time =
      DateTime.add(
        DateTime.utc_now() |> DateTime.truncate(:second),
        -@rate_limit_window_ms,
        :millisecond
      )

    updated_timestamps =
      [timestamp | existing_timestamps]
      |> Enum.filter(fn ts -> DateTime.compare(ts, cutoff_time) == :gt end)
      |> Enum.take(@max_signals_per_minute)

    :ets.insert(:feedback_loop_signal_log, {session_id, updated_timestamps})
    :ok
  end
end
