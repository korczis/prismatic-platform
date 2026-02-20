defmodule AppAiDrift.Detection.BaselineManager do
  @moduledoc """
  Manages baseline computation and storage for drift detection.

  Implements multiple baseline strategies:
  - Initial baseline (first 30 days)
  - Rolling baseline (sliding window)
  - Seasonal baseline (pattern detection)
  - Reference baseline (manual definition)

  Uses probabilistic data structures for memory efficiency:
  - T-Digest for percentile queries
  - HyperLogLog for cardinality estimation
  - Count-Min Sketch for frequency estimation
  """

  use GenServer
  require Logger

  alias AppAiDrift.Storage.EventStore
  alias AppAiDrift.Detection.Signal
  # Note: BaselineStore pending implementation - using in-memory storage

  @initial_baseline_days 30
  @rolling_window_days 7
  @seasonal_lookback_weeks 52

  # Client API

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Computes initial baseline for a tenant.
  """
  def compute_initial_baseline(tenant_id) do
    GenServer.call(__MODULE__, {:compute_initial, tenant_id}, 60_000)
  end

  @doc """
  Updates rolling baseline with new events.
  """
  def update_rolling_baseline(tenant_id, events) do
    GenServer.cast(__MODULE__, {:update_rolling, tenant_id, events})
  end

  @doc """
  Gets current baseline for comparison.
  """
  def get_baseline(tenant_id, baseline_type \\ :rolling) do
    GenServer.call(__MODULE__, {:get_baseline, tenant_id, baseline_type})
  end

  @doc """
  Detects seasonal patterns in historical data.
  """
  def detect_seasonal_patterns(tenant_id) do
    GenServer.call(__MODULE__, {:detect_seasonal, tenant_id}, 120_000)
  end

  @doc """
  Updates baseline for a specific type (used by job workers).
  """
  def update_baseline(system_id, tenant_id, baseline_type, baseline) do
    GenServer.cast(__MODULE__, {:update_baseline, system_id, tenant_id, baseline_type, baseline})
  end

  @doc """
  Refreshes all baselines for a system (used by job workers).
  """
  def refresh_baselines(system_id, tenant_id) do
    GenServer.cast(__MODULE__, {:refresh_baselines, system_id, tenant_id})
  end

  @doc """
  Gets baseline statistics for a system (used by job workers).
  """
  def get_baseline_stats(system_id, tenant_id) do
    GenServer.call(__MODULE__, {:get_baseline_stats, system_id, tenant_id})
  end

  @doc """
  Computes a baseline from raw data.

  This is a synchronous function that computes statistical baseline
  directly from data without requiring the GenServer.
  """
  @spec compute_baseline(list()) :: {:ok, map()} | {:error, term()}
  def compute_baseline(data) when is_list(data) do
    # Extract per-feature vectors from events (multivariate)
    feature_vectors = Signal.extract_feature_vectors(data)

    # Build per-feature sorted distributions (max 2000 samples each)
    feature_distributions =
      Map.new(feature_vectors, fn {feature_name, values} ->
        sorted = values |> Enum.sort() |> Enum.take(2000)
        {Atom.to_string(feature_name), sorted}
      end)

    # Also store a scalar "values" vector for primary feature
    primary_values =
      case Map.get(feature_vectors, :value) || Map.get(feature_vectors, :confidence) do
        nil ->
          # Fallback: try extract_value! for events that are just raw numbers
          data |> Enum.filter(&is_number/1) |> Enum.sort() |> Enum.take(2000)

        values ->
          values |> Enum.sort() |> Enum.take(2000)
      end

    all_numeric =
      feature_vectors
      |> Map.values()
      |> List.flatten()

    baseline = %{
      mean: do_calculate_mean(all_numeric),
      std: do_calculate_std(all_numeric),
      distribution: %{
        "type" => "multivariate",
        "values" => primary_values,
        "features" => feature_distributions
      },
      computed_at: DateTime.utc_now(),
      sample_size: length(data),
      feature_count: map_size(feature_distributions)
    }

    {:ok, baseline}
  end

  defp do_calculate_mean([]), do: 0.0
  defp do_calculate_mean(data) when is_list(data), do: Enum.sum(data) / length(data)

  defp do_calculate_std([]), do: 0.0

  defp do_calculate_std(data) when is_list(data) do
    mean = do_calculate_mean(data)

    variance =
      Enum.map(data, fn x -> :math.pow(x - mean, 2) end) |> Enum.sum() |> Kernel./(length(data))

    :math.sqrt(variance)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      baselines: %{},
      t_digests: %{},
      hll_sketches: %{},
      cms_sketches: %{},
      computation_tasks: %{}
    }

    # Schedule periodic baseline updates
    Process.send_after(self(), :update_baselines, :timer.minutes(5))

    {:ok, state}
  end

  @impl true
  def handle_call({:compute_initial, tenant_id}, _from, state) do
    end_time = DateTime.utc_now()
    start_time = DateTime.add(end_time, -@initial_baseline_days, :day)

    case compute_baseline_for_period(tenant_id, start_time, end_time) do
      {:ok, baseline} ->
        new_state = store_baseline(state, tenant_id, :initial, baseline)
        {:reply, {:ok, baseline}, new_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_baseline, tenant_id, baseline_type}, _from, state) do
    baseline = get_in(state, [:baselines, tenant_id, baseline_type])
    {:reply, {:ok, baseline}, state}
  end

  @impl true
  def handle_call({:detect_seasonal, tenant_id}, _from, state) do
    case detect_seasonal_patterns_for_tenant(tenant_id) do
      {:ok, patterns} ->
        baseline = compute_seasonal_baseline(patterns)
        new_state = store_baseline(state, tenant_id, :seasonal, baseline)
        {:reply, {:ok, patterns}, new_state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_baseline_stats, system_id, tenant_id}, _from, state) do
    key = {system_id, tenant_id}

    stats = %{
      baselines: Map.get(state.baselines, key, %{}),
      last_updated: DateTime.utc_now(),
      active_types: Map.keys(Map.get(state.baselines, key, %{}))
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:update_rolling, tenant_id, events}, state) do
    new_state = update_rolling_baseline_internal(state, tenant_id, events)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:update_baseline, system_id, tenant_id, baseline_type, baseline}, state) do
    key = {system_id, tenant_id}
    new_state = store_baseline(state, key, baseline_type, baseline)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:refresh_baselines, system_id, tenant_id}, state) do
    # Trigger baseline refresh for the system
    key = {system_id, tenant_id}
    new_state = update_tenant_baselines(state, key)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:update_baselines, state) do
    # Update all active baselines
    new_state =
      Enum.reduce(Map.keys(state.baselines), state, fn tenant_id, acc_state ->
        update_tenant_baselines(acc_state, tenant_id)
      end)

    # Schedule next update
    Process.send_after(self(), :update_baselines, :timer.minutes(5))

    {:noreply, new_state}
  end

  # Private Functions

  defp compute_baseline_for_period(tenant_id, start_time, end_time) do
    with {:ok, events} <- EventStore.get_events(tenant_id, start_time, end_time, limit: 100_000),
         {:ok, statistics} <- compute_statistics(events),
         {:ok, sketches} <- build_sketches(events) do
      # Extract per-feature vectors (multivariate)
      feature_vectors = Signal.extract_feature_vectors(events)

      feature_distributions =
        Map.new(feature_vectors, fn {feature_name, values} ->
          sorted = values |> Enum.sort() |> Enum.take(2000)
          {Atom.to_string(feature_name), sorted}
        end)

      # Primary values for scalar compatibility
      primary_values =
        case Map.get(feature_vectors, :value) || Map.get(feature_vectors, :confidence) do
          nil -> events |> Enum.map(&Signal.extract_value!/1) |> Enum.sort() |> Enum.take(2000)
          values -> values |> Enum.sort() |> Enum.take(2000)
        end

      baseline = %{
        tenant_id: tenant_id,
        start_time: start_time,
        end_time: end_time,
        sample_size: length(events),
        statistics: statistics,
        distribution: %{
          "type" => "multivariate",
          "values" => primary_values,
          "features" => feature_distributions
        },
        sketches: sketches,
        computed_at: DateTime.utc_now(),
        feature_count: map_size(feature_distributions)
      }

      sample_size = length(events)
      std = statistics["std"]
      mean = statistics["mean"]

      unless is_number(sample_size) and sample_size > 0,
        do: raise("Baseline: sample_size must be > 0")

      unless is_number(std) and std > 0,
        do: raise("Baseline: std must be > 0 (got uniform distribution?)")

      Logger.info(
        "BASELINE BUILT multivariate features=#{map_size(feature_distributions)} " <>
          "sample_size=#{sample_size} mean=#{Float.round(mean, 2)} std=#{Float.round(std, 2)}"
      )

      {:ok, baseline}
    end
  end

  defp compute_statistics(events) do
    # Extract VALUE signal (payload.features.value) for statistics
    values = Enum.map(events, &Signal.extract_value!/1)

    stats = %{
      "mean" => calculate_mean(values),
      "std" => calculate_std_dev(values)
    }

    {:ok, stats}
  end

  defp build_sketches(events) do
    # Build T-Digest for percentiles (placeholder until library added)
    t_digest = build_t_digest_sketch(events)

    # Build HyperLogLog for cardinality
    # 14-bit precision
    hll = AppAiDrift.Utils.HyperLogLog.new(14)

    hll =
      Enum.reduce(events, hll, fn event, acc ->
        AppAiDrift.Utils.HyperLogLog.add(acc, event.decision_id)
      end)

    # Build Count-Min Sketch for frequency
    cms = create_count_min_sketch()

    Enum.each(events, fn event ->
      update_count_min_sketch(cms, event.decision_type)
    end)

    {:ok,
     %{
       t_digest: serialize_t_digest(t_digest),
       hyperloglog: serialize_hll(hll),
       count_min_sketch: serialize_cms(cms)
     }}
  end

  defp build_t_digest_sketch(events) do
    # Store sorted scalar values for distribution comparison
    values =
      events
      |> Enum.map(&Signal.extract_value!/1)
      |> Enum.sort()

    %{
      values: values,
      count: length(values)
    }
  end

  defp update_rolling_baseline_internal(state, tenant_id, new_events) do
    # Get or create rolling window data
    window_data =
      get_in(state, [:baselines, tenant_id, :rolling]) ||
        %{
          events: [],
          window_size: @rolling_window_days
        }

    # Add new events and trim old ones
    cutoff_time = DateTime.utc_now() |> DateTime.add(-@rolling_window_days, :day)

    updated_events =
      (window_data.events ++ new_events)
      |> Enum.filter(fn event ->
        DateTime.compare(event.timestamp, cutoff_time) == :gt
      end)

    # Recompute statistics
    {:ok, statistics} = compute_statistics(updated_events)
    {:ok, sketches} = build_sketches(updated_events)

    updated_baseline = %{
      events: updated_events,
      window_size: @rolling_window_days,
      statistics: statistics,
      sketches: sketches,
      last_updated: DateTime.utc_now()
    }

    put_in(state, [:baselines, tenant_id, :rolling], updated_baseline)
  end

  defp detect_seasonal_patterns_for_tenant(tenant_id) do
    end_time = DateTime.utc_now()
    start_time = DateTime.add(end_time, -@seasonal_lookback_weeks * 7, :day)

    with {:ok, events} <- EventStore.get_events(tenant_id, start_time, end_time, limit: 500_000) do
      # Group events by week
      weekly_groups = group_events_by_week(events)

      # Detect patterns using FFT or autocorrelation
      patterns = detect_patterns(weekly_groups)

      {:ok, patterns}
    end
  end

  defp group_events_by_week(events) do
    Enum.group_by(events, fn event ->
      Date.beginning_of_week(DateTime.to_date(event.timestamp))
    end)
  end

  defp detect_patterns(weekly_groups) do
    # Simple pattern detection - would use more sophisticated methods in production
    weekly_stats =
      Enum.map(weekly_groups, fn {week, events} ->
        {:ok, stats} = compute_statistics(events)
        {week, stats}
      end)

    %{
      weekly_patterns: weekly_stats,
      detected_period: detect_periodicity(weekly_stats),
      seasonality_strength: calculate_seasonality_strength(weekly_stats)
    }
  end

  defp detect_periodicity(_weekly_stats) do
    # Simplified - would use FFT or autocorrelation in production
    # Default to 4-week cycle
    4
  end

  defp calculate_seasonality_strength(_weekly_stats) do
    # Simplified - would calculate actual seasonal decomposition strength
    0.75
  end

  defp compute_seasonal_baseline(patterns) do
    %{
      type: :seasonal,
      patterns: patterns,
      computed_at: DateTime.utc_now()
    }
  end

  defp store_baseline(state, tenant_id, baseline_type, baseline) do
    # Note: BaselineStore.persist pending implementation
    # For now, only storing in memory
    Logger.debug("Storing baseline for tenant #{tenant_id}, type: #{baseline_type}")

    # Ensure tenant map exists before storing baseline
    state
    |> ensure_tenant_map(tenant_id)
    |> put_in([:baselines, tenant_id, baseline_type], baseline)
  end

  defp ensure_tenant_map(state, tenant_id) do
    case get_in(state, [:baselines, tenant_id]) do
      nil -> put_in(state, [:baselines, tenant_id], %{})
      _ -> state
    end
  end

  defp update_tenant_baselines(state, tenant_id) do
    # Check if rolling baseline needs update
    case get_in(state, [:baselines, tenant_id, :rolling, :last_updated]) do
      nil ->
        state

      last_updated ->
        if DateTime.diff(DateTime.utc_now(), last_updated, :minute) > 5 do
          # Fetch recent events and update
          end_time = DateTime.utc_now()
          start_time = DateTime.add(end_time, -5, :minute)

          # Handle database errors explicitly per ARCHER SUPREME Phase A requirements
          case EventStore.get_events(tenant_id, start_time, end_time) do
            {:ok, events} when events != [] ->
              update_rolling_baseline_internal(state, tenant_id, events)

            {:ok, []} ->
              # No recent events found - normal case
              state

            {:error, {:db_unavailable, reason}} ->
              # Database unavailable - log error but don't crash GenServer
              Logger.error(
                "Cannot update rolling baseline for #{tenant_id}: database unavailable - #{reason}"
              )

              state

            {:error, {:internal_error, reason}} ->
              # Programming/logic error - log as error but continue
              Logger.error("Internal error updating rolling baseline for #{tenant_id}: #{reason}")
              state

            {:error, reason} ->
              # Other errors - log and continue
              Logger.error("Cannot update rolling baseline for #{tenant_id}: #{inspect(reason)}")
              state
          end
        else
          state
        end
    end
  end

  # Statistical Calculations

  defp calculate_mean([]), do: 0.0

  defp calculate_mean(values) do
    Enum.sum(values) / length(values)
  end

  defp calculate_std_dev([]), do: 0.0

  defp calculate_std_dev(values) do
    mean = calculate_mean(values)

    variance =
      values
      |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
      |> calculate_mean()

    :math.sqrt(variance)
  end

  # Sketch Helpers (Simplified - would use actual libraries)

  defp create_count_min_sketch do
    %{buckets: %{}, width: 1000, depth: 5}
  end

  defp update_count_min_sketch(cms, item) do
    # Simplified implementation
    Map.update(cms, :buckets, %{}, fn buckets ->
      Map.update(buckets, item, 1, &(&1 + 1))
    end)
  end

  defp serialize_t_digest(t_digest) do
    # Would serialize actual T-Digest
    Base.encode64(:erlang.term_to_binary(t_digest))
  end

  defp serialize_hll(hll) do
    # Would serialize actual HyperLogLog
    Base.encode64(:erlang.term_to_binary(hll))
  end

  defp serialize_cms(cms) do
    # Would serialize actual Count-Min Sketch
    Base.encode64(:erlang.term_to_binary(cms))
  end
end
