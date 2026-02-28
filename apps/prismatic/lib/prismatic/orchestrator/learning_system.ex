defmodule Prismatic.Orchestrator.LearningSystem do
  @moduledoc """
  Machine learning-enhanced orchestration intelligence system.

  Provides execution history analysis, pattern recognition, and predictive
  agent selection to continuously improve orchestration outcomes.

  ## Features

  - **Execution History Analysis** - Learn from past successes and failures
  - **Pattern Recognition** - Identify successful execution patterns
  - **Predictive Selection** - Recommend agents based on historical performance
  - **Performance Metrics** - Track and expose learning effectiveness
  - **Adaptive Strategies** - Automatically adjust selection strategies

  ## Architecture

      LearningSystem (GenServer)
      ├── ETS table for execution history
      ├── Pattern recognition engine
      ├── Performance metrics aggregation
      └── Recommendation system

  ## Usage

      # Start learning system
      {:ok, _pid} = LearningSystem.start_link([])

      # Record execution outcome
      :ok = LearningSystem.record_execution(execution_record)

      # Get agent recommendation
      {:ok, recommendation} = LearningSystem.recommend_agent(task_context)

      # Get learning statistics
      {:ok, stats} = LearningSystem.get_statistics()

  ## Integration with AgentSelector

  The learning system enhances AgentSelector with historical performance data:

      # In AgentSelector, before selecting an agent:
      case LearningSystem.recommend_agent(context) do
        {:ok, %{agent_id: recommended, confidence: confidence}} when confidence > 0.8 ->
          {:ok, recommended}
        _ ->
          # Fall back to standard selection
          select_by_strategy(selector, context)
      end

  """

  use GenServer
  require Logger

  @ets_table :orchestrator_learning_history
  @pattern_table :orchestrator_learned_patterns
  @max_history_entries 10_000
  @pattern_min_occurrences 5
  # Minimum confidence required for recommendations
  # Used in recommend_agent/1 when evaluating historical performance
  @recommendation_confidence_threshold 0.7
  @doc false
  def recommendation_confidence_threshold, do: @recommendation_confidence_threshold

  defstruct [
    :ets_table,
    :pattern_table,
    :metrics,
    :config
  ]

  @type t :: %__MODULE__{
          ets_table: atom(),
          pattern_table: atom(),
          metrics: map(),
          config: map()
        }

  @type execution_record :: %{
          required(:session_id) => String.t(),
          required(:agent_id) => String.t(),
          required(:task_type) => atom() | String.t(),
          required(:outcome) => :success | :failure | :timeout,
          required(:duration_ms) => non_neg_integer(),
          optional(:error) => term(),
          optional(:context) => map(),
          optional(:metadata) => map()
        }

  @type recommendation :: %{
          agent_id: String.t(),
          confidence: float(),
          reasoning: String.t(),
          alternatives: [String.t()]
        }

  # === Client API ===

  @doc """
  Start the LearningSystem GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:max_history` - Maximum history entries (default: 10,000)
  - `:pattern_threshold` - Min occurrences for pattern recognition (default: 5)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc """
  Record an execution outcome for learning.

  ## Parameters

  - `record` - Execution record with outcome data

  ## Returns

  - `:ok` - Record stored successfully
  - `{:error, reason}` - Storage failed

  ## Examples

      LearningSystem.record_execution(%{
        session_id: "sess-123",
        agent_id: "email-intelligence-specialist",
        task_type: :email_analysis,
        outcome: :success,
        duration_ms: 1250,
        context: %{identifier_type: :email}
      })
  """
  @spec record_execution(execution_record()) :: :ok | {:error, term()}
  def record_execution(record) do
    GenServer.call(__MODULE__, {:record_execution, record}, 5_000)
  end

  @doc """
  Get agent recommendation based on task context.

  ## Parameters

  - `context` - Task execution context

  ## Returns

  - `{:ok, recommendation}` - Recommendation with confidence score
  - `{:error, :insufficient_data}` - Not enough historical data

  ## Examples

      {:ok, rec} = LearningSystem.recommend_agent(%{
        task_type: :email_analysis,
        identifier_type: :email,
        priority: :high
      })

      rec.agent_id       # => "email-intelligence-specialist"
      rec.confidence     # => 0.92
      rec.alternatives   # => ["osint-engines-specialist"]
  """
  @spec recommend_agent(map()) :: {:ok, recommendation()} | {:error, term()}
  def recommend_agent(context) do
    GenServer.call(__MODULE__, {:recommend_agent, context}, 5_000)
  end

  @doc """
  Get learning system statistics.

  ## Returns

  Map with learning statistics:
  - `total_executions` - Total recorded executions
  - `success_rate` - Overall success rate
  - `patterns_learned` - Number of recognized patterns
  - `recommendation_accuracy` - Accuracy of recommendations
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 5_000)
  end

  @doc """
  Get performance metrics for a specific agent.

  ## Parameters

  - `agent_id` - Agent ID to query

  ## Returns

  Map with agent performance metrics.
  """
  @spec get_agent_performance(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_agent_performance(agent_id) do
    GenServer.call(__MODULE__, {:get_agent_performance, agent_id}, 5_000)
  end

  @doc """
  Trigger pattern learning cycle.

  Analyzes recent execution history to identify new patterns.

  ## Returns

  - `{:ok, patterns_found}` - Number of new patterns identified
  """
  @spec learn_patterns() :: {:ok, non_neg_integer()}
  def learn_patterns do
    GenServer.call(__MODULE__, :learn_patterns, 30_000)
  end

  # === Server Callbacks ===

  @impl GenServer
  def init(opts) do
    max_history = Keyword.get(opts, :max_history, @max_history_entries)
    pattern_threshold = Keyword.get(opts, :pattern_threshold, @pattern_min_occurrences)

    # Create ETS tables
    ets_table =
      :ets.new(@ets_table, [
        :ordered_set,
        :named_table,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    pattern_table =
      :ets.new(@pattern_table, [
        :set,
        :named_table,
        :public,
        read_concurrency: true
      ])

    state = %__MODULE__{
      ets_table: ets_table,
      pattern_table: pattern_table,
      metrics: initialize_metrics(),
      config: %{
        max_history: max_history,
        pattern_threshold: pattern_threshold
      }
    }

    Logger.info("LearningSystem started",
      max_history: max_history,
      pattern_threshold: pattern_threshold
    )

    # Schedule periodic pattern learning
    schedule_pattern_learning()

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:record_execution, record}, _from, state) do
    timestamp = System.monotonic_time(:millisecond)
    record_id = "exec_#{timestamp}_#{:rand.uniform(1_000_000)}"

    # Store execution record
    entry = {record_id, timestamp, record}
    :ets.insert(state.ets_table, entry)

    # Update agent performance metrics
    update_agent_metrics(state, record)

    # Enforce max history limit
    enforce_history_limit(state)

    # Update aggregate metrics
    updated_metrics = update_aggregate_metrics(state.metrics, record)

    {:reply, :ok, %{state | metrics: updated_metrics}}
  end

  @impl GenServer
  def handle_call({:recommend_agent, context}, _from, state) do
    recommendation = generate_recommendation(state, context)
    {:reply, recommendation, state}
  end

  @impl GenServer
  def handle_call(:get_statistics, _from, state) do
    history_count = :ets.info(state.ets_table, :size)
    pattern_count = :ets.info(state.pattern_table, :size)

    stats = %{
      total_executions: state.metrics.total_executions,
      success_rate: calculate_success_rate(state.metrics),
      failure_rate: calculate_failure_rate(state.metrics),
      timeout_rate: calculate_timeout_rate(state.metrics),
      patterns_learned: pattern_count,
      history_entries: history_count,
      recommendation_accuracy: state.metrics.recommendation_accuracy,
      avg_execution_ms: state.metrics.avg_execution_ms,
      top_performing_agents: get_top_agents(state, 5)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_call({:get_agent_performance, agent_id}, _from, state) do
    case :ets.match_object(state.ets_table, {:_, :_, %{agent_id: agent_id}}) do
      [] ->
        {:reply, {:error, :not_found}, state}

      records ->
        performance = calculate_agent_performance(records)
        {:reply, {:ok, performance}, state}
    end
  end

  @impl GenServer
  def handle_call(:learn_patterns, _from, state) do
    patterns_found = analyze_and_learn_patterns(state)
    {:reply, {:ok, patterns_found}, state}
  end

  @impl GenServer
  def handle_info(:periodic_pattern_learning, state) do
    # Run pattern learning
    analyze_and_learn_patterns(state)

    # Reschedule
    schedule_pattern_learning()

    {:noreply, state}
  end

  # === Private Functions ===

  @spec initialize_metrics() :: map()
  defp initialize_metrics do
    %{
      total_executions: 0,
      total_successes: 0,
      total_failures: 0,
      total_timeouts: 0,
      total_duration_ms: 0,
      avg_execution_ms: 0,
      recommendation_accuracy: 0.0,
      agent_metrics: %{}
    }
  end

  @spec update_agent_metrics(t(), execution_record()) :: :ok
  defp update_agent_metrics(state, record) do
    agent_id = record.agent_id
    key = {:agent_metrics, agent_id}

    current =
      case :ets.lookup(state.pattern_table, key) do
        [{^key, metrics}] -> metrics
        [] -> %{executions: 0, successes: 0, failures: 0, total_ms: 0}
      end

    updated =
      current
      |> Map.update!(:executions, &(&1 + 1))
      |> Map.update!(:total_ms, &(&1 + record.duration_ms))
      |> update_outcome_metric(record.outcome)

    :ets.insert(state.pattern_table, {key, updated})
    :ok
  end

  @spec update_outcome_metric(map(), atom()) :: map()
  defp update_outcome_metric(metrics, :success), do: Map.update!(metrics, :successes, &(&1 + 1))
  defp update_outcome_metric(metrics, :failure), do: Map.update!(metrics, :failures, &(&1 + 1))
  defp update_outcome_metric(metrics, _), do: metrics

  @spec enforce_history_limit(t()) :: :ok
  defp enforce_history_limit(state) do
    current_size = :ets.info(state.ets_table, :size)

    if current_size > state.config.max_history do
      # Delete oldest entries (ordered_set is sorted by key)
      entries_to_delete = current_size - state.config.max_history

      state.ets_table
      |> :ets.tab2list()
      |> Enum.take(entries_to_delete)
      |> Enum.each(fn {key, _, _} -> :ets.delete(state.ets_table, key) end)
    end

    :ok
  end

  @spec update_aggregate_metrics(map(), execution_record()) :: map()
  defp update_aggregate_metrics(metrics, record) do
    updated =
      metrics
      |> Map.update!(:total_executions, &(&1 + 1))
      |> Map.update!(:total_duration_ms, &(&1 + record.duration_ms))
      |> update_outcome_counter(record.outcome)

    # Recalculate average
    avg_ms = div(updated.total_duration_ms, max(updated.total_executions, 1))
    Map.put(updated, :avg_execution_ms, avg_ms)
  end

  @spec update_outcome_counter(map(), atom()) :: map()
  defp update_outcome_counter(metrics, :success),
    do: Map.update!(metrics, :total_successes, &(&1 + 1))

  defp update_outcome_counter(metrics, :failure),
    do: Map.update!(metrics, :total_failures, &(&1 + 1))

  defp update_outcome_counter(metrics, :timeout),
    do: Map.update!(metrics, :total_timeouts, &(&1 + 1))

  defp update_outcome_counter(metrics, _), do: metrics

  @spec generate_recommendation(t(), map()) :: {:ok, recommendation()} | {:error, term()}
  defp generate_recommendation(state, context) do
    task_type = Map.get(context, :task_type)
    identifier_type = Map.get(context, :identifier_type)

    # Find successful executions with similar context
    similar_executions = find_similar_executions(state, context)

    if length(similar_executions) < @pattern_min_occurrences do
      {:error, :insufficient_data}
    else
      # Calculate agent success rates for this context
      agent_scores =
        similar_executions
        |> Enum.group_by(fn {_, _, record} -> record.agent_id end)
        |> Enum.map(fn {agent_id, records} ->
          success_count = Enum.count(records, fn {_, _, r} -> r.outcome == :success end)
          total = length(records)
          avg_duration = calculate_avg_duration(records)

          {agent_id,
           %{
             success_rate: success_count / total,
             total_executions: total,
             avg_duration_ms: avg_duration
           }}
        end)
        |> Enum.sort_by(fn {_, stats} -> stats.success_rate end, :desc)

      case agent_scores do
        [] ->
          {:error, :no_matching_agents}

        [{best_agent, best_stats} | rest] ->
          alternatives = rest |> Enum.take(3) |> Enum.map(fn {id, _} -> id end)

          confidence =
            calculate_confidence(best_stats, length(similar_executions), task_type)

          recommendation = %{
            agent_id: best_agent,
            confidence: confidence,
            reasoning:
              "Based on #{best_stats.total_executions} similar executions " <>
                "with #{Float.round(best_stats.success_rate * 100, 1)}% success rate",
            alternatives: alternatives,
            task_type: task_type,
            identifier_type: identifier_type
          }

          {:ok, recommendation}
      end
    end
  end

  @spec find_similar_executions(t(), map()) :: list()
  defp find_similar_executions(state, context) do
    task_type = Map.get(context, :task_type)
    identifier_type = Map.get(context, :identifier_type)

    state.ets_table
    |> :ets.tab2list()
    |> Enum.filter(fn {_, _, record} ->
      context_matches?(record, task_type, identifier_type)
    end)
  end

  @spec context_matches?(map(), term(), term()) :: boolean()
  defp context_matches?(record, task_type, identifier_type) do
    record_context = Map.get(record, :context, %{})

    (is_nil(task_type) or record.task_type == task_type) and
      (is_nil(identifier_type) or
         Map.get(record_context, :identifier_type) == identifier_type)
  end

  @spec calculate_avg_duration(list()) :: non_neg_integer()
  defp calculate_avg_duration([]), do: 0

  defp calculate_avg_duration(records) do
    total = Enum.reduce(records, 0, fn {_, _, r}, acc -> acc + r.duration_ms end)
    div(total, length(records))
  end

  @spec calculate_confidence(map(), non_neg_integer(), term()) :: float()
  defp calculate_confidence(stats, sample_size, _task_type) do
    # Base confidence from success rate
    base_confidence = stats.success_rate

    # Boost confidence for larger sample sizes (logarithmic scale)
    sample_boost = min(:math.log(sample_size + 1) / :math.log(100), 0.2)

    # Reduce confidence if duration is high (potential issues)
    duration_penalty =
      if stats.avg_duration_ms > 30_000, do: 0.1, else: 0.0

    confidence = base_confidence + sample_boost - duration_penalty

    # Clamp to [0.0, 1.0]
    max(0.0, min(1.0, confidence))
  end

  @spec analyze_and_learn_patterns(t()) :: non_neg_integer()
  defp analyze_and_learn_patterns(state) do
    # Group executions by context signature
    patterns =
      state.ets_table
      |> :ets.tab2list()
      |> Enum.group_by(fn {_, _, record} ->
        create_context_signature(record)
      end)
      |> Enum.filter(fn {_, records} ->
        length(records) >= state.config.pattern_threshold
      end)
      |> Enum.map(fn {signature, records} ->
        best_agent = find_best_agent_for_pattern(records)
        success_rate = calculate_pattern_success_rate(records)

        {signature,
         %{
           best_agent: best_agent,
           success_rate: success_rate,
           sample_size: length(records),
           last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
         }}
      end)

    # Store patterns
    Enum.each(patterns, fn {signature, pattern_data} ->
      :ets.insert(state.pattern_table, {{:pattern, signature}, pattern_data})
    end)

    Logger.info("Pattern learning completed", patterns_found: length(patterns))

    length(patterns)
  end

  @spec create_context_signature(map()) :: String.t()
  defp create_context_signature(record) do
    task_type = record.task_type |> to_string()
    context = Map.get(record, :context, %{})
    identifier_type = Map.get(context, :identifier_type, "unknown") |> to_string()

    "#{task_type}:#{identifier_type}"
  end

  @spec find_best_agent_for_pattern(list()) :: String.t()
  defp find_best_agent_for_pattern(records) do
    records
    |> Enum.group_by(fn {_, _, r} -> r.agent_id end)
    |> Enum.map(fn {agent_id, agent_records} ->
      success_count = Enum.count(agent_records, fn {_, _, r} -> r.outcome == :success end)
      {agent_id, success_count / length(agent_records)}
    end)
    |> Enum.max_by(fn {_, rate} -> rate end, fn -> {"unknown", 0} end)
    |> elem(0)
  end

  @spec calculate_pattern_success_rate(list()) :: float()
  defp calculate_pattern_success_rate(records) do
    success_count = Enum.count(records, fn {_, _, r} -> r.outcome == :success end)
    success_count / length(records)
  end

  @spec calculate_success_rate(map()) :: float()
  defp calculate_success_rate(%{total_executions: 0}), do: 0.0

  defp calculate_success_rate(%{total_successes: s, total_executions: t}),
    do: Float.round(s / t, 4)

  @spec calculate_failure_rate(map()) :: float()
  defp calculate_failure_rate(%{total_executions: 0}), do: 0.0

  defp calculate_failure_rate(%{total_failures: f, total_executions: t}),
    do: Float.round(f / t, 4)

  @spec calculate_timeout_rate(map()) :: float()
  defp calculate_timeout_rate(%{total_executions: 0}), do: 0.0

  defp calculate_timeout_rate(%{total_timeouts: t, total_executions: total}),
    do: Float.round(t / total, 4)

  @spec get_top_agents(t(), non_neg_integer()) :: list()
  defp get_top_agents(state, limit) do
    state.pattern_table
    |> :ets.match_object({{:agent_metrics, :_}, :_})
    |> Enum.map(fn {{:agent_metrics, agent_id}, metrics} ->
      success_rate =
        if metrics.executions > 0, do: metrics.successes / metrics.executions, else: 0

      {agent_id, success_rate, metrics.executions}
    end)
    |> Enum.filter(fn {_, _, execs} -> execs >= 5 end)
    |> Enum.sort_by(fn {_, rate, _} -> rate end, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn {id, rate, execs} ->
      %{agent_id: id, success_rate: Float.round(rate, 3), executions: execs}
    end)
  end

  @spec calculate_agent_performance(list()) :: map()
  defp calculate_agent_performance(records) do
    total = length(records)
    successes = Enum.count(records, fn {_, _, r} -> r.outcome == :success end)
    failures = Enum.count(records, fn {_, _, r} -> r.outcome == :failure end)
    timeouts = Enum.count(records, fn {_, _, r} -> r.outcome == :timeout end)

    total_duration = Enum.reduce(records, 0, fn {_, _, r}, acc -> acc + r.duration_ms end)

    %{
      total_executions: total,
      successes: successes,
      failures: failures,
      timeouts: timeouts,
      success_rate: if(total > 0, do: Float.round(successes / total, 3), else: 0.0),
      avg_duration_ms: if(total > 0, do: div(total_duration, total), else: 0),
      min_duration_ms:
        Enum.min_by(records, fn {_, _, r} -> r.duration_ms end)
        |> elem(2)
        |> Map.get(:duration_ms),
      max_duration_ms:
        Enum.max_by(records, fn {_, _, r} -> r.duration_ms end)
        |> elem(2)
        |> Map.get(:duration_ms)
    }
  end

  @spec schedule_pattern_learning() :: reference()
  defp schedule_pattern_learning do
    # Learn patterns every 5 minutes
    Process.send_after(self(), :periodic_pattern_learning, :timer.minutes(5))
  end
end
