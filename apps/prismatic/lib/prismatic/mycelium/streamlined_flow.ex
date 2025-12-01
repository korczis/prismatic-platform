defmodule Prismatic.Mycelium.StreamlinedFlow do
  @moduledoc """
  Unified Flow-based processing wrapper for Mycelial data transformations.

  StreamlinedFlow provides a high-level API for parallel data processing that
  integrates seamlessly with the EventStreamingAdapter pipeline, enabling
  automatic migration from sequential to parallel processing patterns.

  ## Architecture

  ```
  Data Source
      ↓
  StreamlinedFlow.from_enumerable/2
      ↓
  Flow.map/filter/reduce (parallel, N stages)
      ↓
  EventStreamingAdapter.write_events/1 (async, 500K/sec)
      ↓
  PatternStreamingPropagator (cross-domain distribution)
  ```

  ## Features

  - **Unified API**: Single interface for sequential and parallel processing
  - **Automatic Partitioning**: Hash-based partitioning by domain/agent/session
  - **Backpressure**: GenStage demand-driven flow control
  - **Telemetry**: Built-in metrics for throughput and latency monitoring
  - **Migration Tools**: Easy conversion from Enum to Flow pipelines

  ## Usage

      # Simple parallel transformation
      patterns = [pattern1, pattern2, pattern3]

      patterns
      |> StreamlinedFlow.from_enumerable(stages: 4)
      |> StreamlinedFlow.map(&transform_pattern/1)
      |> StreamlinedFlow.to_events(:artifact_created)
      |> StreamlinedFlow.emit()

      # Cross-domain propagation
      raw_data_list
      |> StreamlinedFlow.from_enumerable()
      |> StreamlinedFlow.propagate_patterns()
      |> StreamlinedFlow.emit()

      # Partition by domain for domain-specific processing
      events
      |> StreamlinedFlow.from_enumerable()
      |> StreamlinedFlow.partition_by(:domain)
      |> StreamlinedFlow.reduce_by_domain(&aggregate/2)
      |> StreamlinedFlow.emit()

  ## Performance Characteristics

  - **Throughput**: Up to 500,000 events/sec (async mode)
  - **Latency**: <5ms per transformation stage
  - **Memory**: Bounded by GenStage demand (default max: 1000)
  - **CPU**: Scales linearly with stages (default: System.schedulers_online())
  """

  require Logger

  alias Prismatic.Orchestrator.EventStreamingAdapter
  alias Prismatic.Mycelium.PatternStreamingPropagator
  alias Prismatic.Mycelium.PatternEncoder

  @type flow_opts :: [
          stages: non_neg_integer(),
          max_demand: non_neg_integer(),
          min_demand: non_neg_integer(),
          window: term(),
          partition_by: atom() | function()
        ]

  @type emit_opts :: [
          async: boolean(),
          session_id: String.t() | nil,
          event_type: atom()
        ]

  @default_stages System.schedulers_online()
  @default_max_demand 1000
  @default_min_demand 500

  # ============================================================================
  # Flow Construction
  # ============================================================================

  @doc """
  Creates a Flow from an enumerable data source.

  ## Options

  - `:stages` - Number of parallel stages (default: System.schedulers_online())
  - `:max_demand` - Maximum demand per stage (default: 1000)
  - `:min_demand` - Minimum demand before requesting more (default: 500)

  ## Examples

      # Default parallelism
      patterns |> StreamlinedFlow.from_enumerable()

      # Custom parallelism
      patterns |> StreamlinedFlow.from_enumerable(stages: 8)

      # Full configuration
      patterns |> StreamlinedFlow.from_enumerable(
        stages: 4,
        max_demand: 500,
        min_demand: 250
      )
  """
  @spec from_enumerable(Enumerable.t(), flow_opts()) :: Flow.t()
  def from_enumerable(enumerable, opts \\ []) do
    stages = Keyword.get(opts, :stages, @default_stages)
    max_demand = Keyword.get(opts, :max_demand, @default_max_demand)
    min_demand = Keyword.get(opts, :min_demand, @default_min_demand)

    Flow.from_enumerable(enumerable,
      stages: stages,
      max_demand: max_demand,
      min_demand: min_demand
    )
  end

  @doc """
  Creates a Flow from a GenStage producer.

  Useful for connecting to existing EventProducer or custom producers.

  ## Examples

      Flow.from_stage(EventProducer)
      |> StreamlinedFlow.map(&process/1)
      |> StreamlinedFlow.emit()
  """
  @spec from_stage(GenServer.server(), flow_opts()) :: Flow.t()
  def from_stage(producer, opts \\ []) do
    stages = Keyword.get(opts, :stages, @default_stages)
    max_demand = Keyword.get(opts, :max_demand, @default_max_demand)
    min_demand = Keyword.get(opts, :min_demand, @default_min_demand)

    Flow.from_stages([producer],
      stages: stages,
      max_demand: max_demand,
      min_demand: min_demand
    )
  end

  # ============================================================================
  # Transformation Operations
  # ============================================================================

  @doc """
  Maps a function over each element in parallel.

  ## Examples

      flow |> StreamlinedFlow.map(&transform/1)
      flow |> StreamlinedFlow.map(fn item -> item * 2 end)
  """
  @spec map(Flow.t(), (term() -> term())) :: Flow.t()
  def map(flow, fun) when is_function(fun, 1) do
    Flow.map(flow, fun)
  end

  @doc """
  Filters elements based on a predicate in parallel.

  ## Examples

      flow |> StreamlinedFlow.filter(&valid?/1)
      flow |> StreamlinedFlow.filter(fn item -> item.score > 0.7 end)
  """
  @spec filter(Flow.t(), (term() -> boolean())) :: Flow.t()
  def filter(flow, predicate) when is_function(predicate, 1) do
    Flow.filter(flow, predicate)
  end

  @doc """
  Flat maps a function over each element, flattening results.

  ## Examples

      flow |> StreamlinedFlow.flat_map(&expand_pattern/1)
  """
  @spec flat_map(Flow.t(), (term() -> Enumerable.t())) :: Flow.t()
  def flat_map(flow, fun) when is_function(fun, 1) do
    Flow.flat_map(flow, fun)
  end

  @doc """
  Reduces elements within each partition.

  ## Examples

      flow
      |> StreamlinedFlow.partition_by(:domain)
      |> StreamlinedFlow.reduce(fn -> %{} end, &aggregate/2)
  """
  @spec reduce(Flow.t(), (-> acc), (term(), acc -> acc)) :: Flow.t() when acc: term()
  def reduce(flow, acc_fun, reducer) do
    Flow.reduce(flow, acc_fun, reducer)
  end

  @doc """
  Groups elements by a key function.

  ## Examples

      flow |> StreamlinedFlow.group_by(&(&1.domain))
  """
  @spec group_by(Flow.t(), (term() -> term())) :: Flow.t()
  def group_by(flow, key_fun) when is_function(key_fun, 1) do
    Flow.group_by(flow, key_fun)
  end

  # ============================================================================
  # Partitioning Operations
  # ============================================================================

  @doc """
  Partitions flow by a key for domain-specific processing.

  Built-in partition keys:
  - `:domain` - Partition by domain field (osint, nabla, catch, societies)
  - `:agent_id` - Partition by agent identifier
  - `:session_id` - Partition by session identifier

  ## Examples

      # Partition by domain
      flow |> StreamlinedFlow.partition_by(:domain)

      # Partition by agent
      flow |> StreamlinedFlow.partition_by(:agent_id)

      # Custom partition function
      flow |> StreamlinedFlow.partition_by(fn item -> item.custom_key end)
  """
  @spec partition_by(Flow.t(), atom() | (term() -> term())) :: Flow.t()
  def partition_by(flow, :domain) do
    Flow.partition(flow, key: &extract_domain/1)
  end

  def partition_by(flow, :agent_id) do
    Flow.partition(flow, key: &extract_agent_id/1)
  end

  def partition_by(flow, :session_id) do
    Flow.partition(flow, key: &extract_session_id/1)
  end

  def partition_by(flow, key_fun) when is_function(key_fun, 1) do
    Flow.partition(flow, key: key_fun)
  end

  @spec extract_domain(map()) :: atom()
  defp extract_domain(%{domain: domain}) when is_atom(domain), do: domain
  defp extract_domain(%{source_domain: domain}) when is_atom(domain), do: domain
  defp extract_domain(_), do: :unknown

  @spec extract_agent_id(map()) :: String.t()
  defp extract_agent_id(%{agent_id: agent_id}) when is_binary(agent_id), do: agent_id
  defp extract_agent_id(_), do: "unknown"

  @spec extract_session_id(map()) :: String.t()
  defp extract_session_id(%{session_id: session_id}) when is_binary(session_id), do: session_id
  defp extract_session_id(_), do: "default"

  # ============================================================================
  # Pattern Propagation Integration
  # ============================================================================

  @doc """
  Encodes raw data as patterns and prepares for cross-domain propagation.

  Each item in the flow should have `:domain`, `:agent_id`, `:success_metrics`,
  and `:context` fields.

  ## Examples

      raw_data_list
      |> StreamlinedFlow.from_enumerable()
      |> StreamlinedFlow.encode_patterns()
      |> StreamlinedFlow.to_list()
  """
  @spec encode_patterns(Flow.t()) :: Flow.t()
  def encode_patterns(flow) do
    Flow.map(flow, fn raw_data ->
      case PatternEncoder.encode_pattern(raw_data) do
        {:ok, pattern} -> {:ok, pattern}
        {:error, reason} -> {:error, {raw_data, reason}}
      end
    end)
    |> Flow.filter(&match?({:ok, _}, &1))
    |> Flow.map(fn {:ok, pattern} -> pattern end)
  end

  @doc """
  Propagates patterns across compatible domains using PatternStreamingPropagator.

  This is a terminal operation that triggers cross-domain distribution.

  ## Options

  - `:target_domains` - Override automatic domain detection
  - `:priority` - Propagation priority (:critical, :high, :normal, :low)
  - `:emit_signal` - Emit mycelial signal for coordination (default: true)

  ## Examples

      raw_data_list
      |> StreamlinedFlow.from_enumerable()
      |> StreamlinedFlow.propagate_patterns()

      # With custom targets
      raw_data_list
      |> StreamlinedFlow.from_enumerable()
      |> StreamlinedFlow.propagate_patterns(target_domains: [:nabla, :catch])
  """
  @spec propagate_patterns(Flow.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def propagate_patterns(flow, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    # Collect all raw data from flow
    raw_data_list = Enum.to_list(flow)

    if length(raw_data_list) == 0 do
      {:error, :no_data}
    else
      # Use batch propagation for efficiency
      result = PatternStreamingPropagator.propagate_batch(raw_data_list, opts)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      emit_flow_telemetry(:propagate_patterns, length(raw_data_list), duration_ms)

      result
    end
  end

  # ============================================================================
  # Event Emission
  # ============================================================================

  @doc """
  Converts flow items to event tuples for EventStreamingAdapter.

  ## Parameters

  - `flow` - The Flow to convert
  - `event_type` - Event type atom (e.g., :artifact_created, :pattern_propagated)
  - `opts` - Options including :session_id (optional)

  ## Examples

      flow
      |> StreamlinedFlow.to_events(:artifact_created)
      |> StreamlinedFlow.emit()

      flow
      |> StreamlinedFlow.to_events(:pattern_propagated, session_id: "session-123")
      |> StreamlinedFlow.emit()
  """
  @spec to_events(Flow.t(), atom(), keyword()) :: Flow.t()
  def to_events(flow, event_type, opts \\ []) do
    Flow.map(flow, fn item ->
      session_id = Keyword.get(opts, :session_id) || generate_session_id(item)

      {event_type, session_id, normalize_event_data(item)}
    end)
  end

  @doc """
  Emits all events in the flow through EventStreamingAdapter.

  This is a terminal operation that triggers actual event emission.

  ## Options

  - `:async` - Use async mode (default: true)

  ## Examples

      flow
      |> StreamlinedFlow.to_events(:artifact_created)
      |> StreamlinedFlow.emit()

      # Synchronous emission
      flow
      |> StreamlinedFlow.to_events(:artifact_created)
      |> StreamlinedFlow.emit(async: false)
  """
  @spec emit(Flow.t(), emit_opts()) :: :ok | {:error, term()}
  def emit(flow, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    async = Keyword.get(opts, :async, true)

    # Collect all events from flow
    events = Enum.to_list(flow)

    result =
      if async do
        EventStreamingAdapter.write_events(events)
      else
        Enum.each(events, fn {event_type, session_id, data} ->
          EventStreamingAdapter.write_event_sync(event_type, session_id, data)
        end)

        :ok
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    emit_flow_telemetry(:emit, length(events), duration_ms)

    Logger.debug(
      "[StreamlinedFlow] Emitted #{length(events)} events in #{duration_ms}ms (async: #{async})"
    )

    result
  end

  # ============================================================================
  # Collection Operations
  # ============================================================================

  @doc """
  Collects all flow items into a list.

  This is a terminal operation.

  ## Examples

      results = flow |> StreamlinedFlow.to_list()
  """
  @spec to_list(Flow.t()) :: [term()]
  def to_list(flow) do
    Enum.to_list(flow)
  end

  @doc """
  Counts items in the flow.

  This is a terminal operation.

  ## Examples

      count = flow |> StreamlinedFlow.count()
  """
  @spec count(Flow.t()) :: non_neg_integer()
  def count(flow) do
    flow
    |> Flow.reduce(fn -> 0 end, fn _, acc -> acc + 1 end)
    |> Flow.emit(:state)
    |> Enum.sum()
  end

  # ============================================================================
  # Migration Helpers
  # ============================================================================

  @doc """
  Converts a sequential Enum pipeline to parallel Flow.

  This helper makes it easy to migrate existing sequential code to parallel
  processing while maintaining the same semantics.

  ## Examples

      # Before (sequential)
      items
      |> Enum.filter(&valid?/1)
      |> Enum.map(&transform/1)
      |> Enum.to_list()

      # After (parallel)
      items
      |> StreamlinedFlow.migrate_from_enum([
        {:filter, &valid?/1},
        {:map, &transform/1}
      ])
      |> StreamlinedFlow.to_list()
  """
  @spec migrate_from_enum(Enumerable.t(), [{atom(), function()}], flow_opts()) :: Flow.t()
  def migrate_from_enum(enumerable, operations, opts \\ []) do
    flow = from_enumerable(enumerable, opts)

    Enum.reduce(operations, flow, fn
      {:map, fun}, acc ->
        Flow.map(acc, fun)

      {:filter, fun}, acc ->
        Flow.filter(acc, fun)

      {:flat_map, fun}, acc ->
        Flow.flat_map(acc, fun)

      {:reject, fun}, acc ->
        Flow.reject(acc, fun)

      {:take, n}, acc ->
        Flow.take_sort(acc, n, fn a, b -> a <= b end)

      {:uniq_by, fun}, acc ->
        Flow.uniq_by(acc, fun)

      {op, _}, acc ->
        Logger.warning("[StreamlinedFlow] Unknown operation #{op}, skipping")
        acc
    end)
  end

  @doc """
  Benchmarks sequential vs parallel execution for comparison.

  Useful for validating migration benefits.

  ## Examples

      {:ok, comparison} = StreamlinedFlow.benchmark_migration(
        items,
        [{:filter, &valid?/1}, {:map, &transform/1}]
      )
      # => %{
      #   sequential_ms: 1250,
      #   parallel_ms: 320,
      #   speedup: 3.9
      # }
  """
  @spec benchmark_migration(Enumerable.t(), [{atom(), function()}], flow_opts()) ::
          {:ok, map()} | {:error, term()}
  def benchmark_migration(enumerable, operations, opts \\ []) do
    items = Enum.to_list(enumerable)

    # Sequential timing
    seq_start = System.monotonic_time(:millisecond)

    _seq_result =
      Enum.reduce(operations, items, fn
        {:map, fun}, acc -> Enum.map(acc, fun)
        {:filter, fun}, acc -> Enum.filter(acc, fun)
        {:flat_map, fun}, acc -> Enum.flat_map(acc, fun)
        {:reject, fun}, acc -> Enum.reject(acc, fun)
        _, acc -> acc
      end)

    seq_time = System.monotonic_time(:millisecond) - seq_start

    # Parallel timing
    par_start = System.monotonic_time(:millisecond)

    _par_result =
      items
      |> migrate_from_enum(operations, opts)
      |> to_list()

    par_time = System.monotonic_time(:millisecond) - par_start

    speedup =
      if par_time > 0 do
        Float.round(seq_time / par_time, 2)
      else
        :infinity
      end

    {:ok,
     %{
       sequential_ms: seq_time,
       parallel_ms: par_time,
       speedup: speedup,
       item_count: length(items),
       operation_count: length(operations)
     }}
  end

  # ============================================================================
  # Statistics
  # ============================================================================

  @doc """
  Returns StreamlinedFlow configuration and statistics.

  ## Examples

      stats = StreamlinedFlow.stats()
      # => %{
      #   default_stages: 8,
      #   streaming_active: true,
      #   event_stats: %{...}
      # }
  """
  @spec stats() :: map()
  def stats do
    %{
      default_stages: @default_stages,
      default_max_demand: @default_max_demand,
      default_min_demand: @default_min_demand,
      streaming_active: EventStreamingAdapter.streaming_active?(),
      event_stats: EventStreamingAdapter.stats(),
      propagator_stats: PatternStreamingPropagator.stats()
    }
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  @spec generate_session_id(map()) :: String.t()
  defp generate_session_id(%{session_id: session_id}) when is_binary(session_id), do: session_id
  defp generate_session_id(%{fingerprint: fp}) when is_binary(fp), do: "pattern-#{fp}"

  defp generate_session_id(%{agent_id: agent_id}) when is_binary(agent_id),
    do: "agent-#{agent_id}"

  defp generate_session_id(_),
    do: "flow-#{System.unique_integer([:positive])}"

  @spec normalize_event_data(map()) :: map()
  defp normalize_event_data(item) when is_map(item) do
    Map.merge(
      %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        source: :streamlined_flow
      },
      item
    )
  end

  defp normalize_event_data(item),
    do: %{value: item, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}

  @spec emit_flow_telemetry(atom(), non_neg_integer(), non_neg_integer()) :: :ok
  defp emit_flow_telemetry(operation, count, duration_ms) do
    :telemetry.execute(
      [:prismatic, :mycelium, :streamlined_flow, operation],
      %{
        count: count,
        duration_ms: duration_ms,
        throughput: if(duration_ms > 0, do: count / duration_ms * 1000, else: 0)
      },
      %{operation: operation}
    )

    :ok
  end
end
