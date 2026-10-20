defmodule Prismatic.MycelialHub.CycleDetector do
  @moduledoc """
  Cycle detection for bidirectional propagation in the Mycelial Network.

  Prevents infinite loops when events propagate between MCP, AIAD, and Claude systems
  using Directed Acyclic Graph (DAG) validation and time-based expiration.

  ## Detection Strategies

  ### 1. Path-Based Detection
  Tracks the propagation path through visited nodes:
  - MCP → AIAD → Claude → MCP (CYCLE DETECTED)
  - MCP → AIAD → Claude (OK)

  ### 2. Hash-Based Detection
  Uses content hashing to detect semantically identical events:
  - Same tool name + operation type → Cycle likely
  - Different timestamps → Allow (legitimate update)

  ### 3. Time-Based Expiration
  Events have TTL to prevent stale cycles:
  - Default TTL: 5 minutes
  - Events older than TTL are ignored

  ### 4. Hop Limit
  Maximum propagation hops to prevent runaway propagation:
  - Default max hops: 10
  - After max hops, event is dropped

  ## State Storage

  Uses ETS table for high-performance cycle tracking:
  - Table: `:mycelial_cycle_detector`
  - Keys: Event content hashes
  - Values: Propagation metadata
  - TTL: Automatic cleanup of expired entries

  ## Performance

  - Detection latency: <1ms
  - Memory per event: ~200 bytes
  - Cleanup cycle: 30 seconds
  - Max tracked events: 10,000

  ## Examples

      # Check if event would create cycle
      {:ok, :safe} = CycleDetector.check_event(event)

      # Record event propagation
      :ok = CycleDetector.record_propagation(event)

      # Check cycle with custom path
      {:error, :cycle_detected} = CycleDetector.check_path(["mcp", "aiad", "claude", "mcp"])

      # Get cycle statistics
      {:ok, stats} = CycleDetector.stats()
      # => %{tracked_events: 150, cycles_prevented: 5, avg_path_length: 2.3}
  """

  use GenServer
  require Logger

  alias Prismatic.MycelialHub.Events
  alias PrismaticCore.Utils.EtsInfo

  @ets_table :mycelial_cycle_detector
  @cleanup_interval_ms 30_000
  @default_ttl_seconds 300
  @max_tracked_events 10_000

  ## Client API

  @doc "Start the cycle detector"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check if event would create a propagation cycle.

  ## Returns

    * `{:ok, :safe}` - No cycle detected
    * `{:error, :cycle_detected}` - Cycle would be created
    * `{:error, :max_hops_exceeded}` - Too many hops
    * `{:error, :stale_event}` - Event expired

  ## Examples

      iex> event = Events.new(:mcp_tool_created, :mcp, :aiad, %{...})
      iex> CycleDetector.check_event(event)
      {:ok, :safe}
  """
  @spec check_event(Events.t()) ::
          {:ok, :safe} | {:error, :cycle_detected | :max_hops_exceeded | :stale_event}
  def check_event(%Events{} = event) do
    GenServer.call(__MODULE__, {:check_event, event}, 30_000)
  end

  @doc """
  Record event propagation for future cycle detection.

  ## Examples

      iex> event = Events.new(:mcp_tool_created, :mcp, :aiad, %{...})
      iex> CycleDetector.record_propagation(event)
      :ok
  """
  @spec record_propagation(Events.t()) :: :ok
  def record_propagation(%Events{} = event) do
    GenServer.cast(__MODULE__, {:record_propagation, event})
  end

  @doc """
  Check if propagation path would create a cycle.

  ## Parameters

    * `path` - List of node names in propagation order

  ## Examples

      iex> CycleDetector.check_path(["mcp", "aiad", "claude"])
      {:ok, :safe}

      iex> CycleDetector.check_path(["mcp", "aiad", "mcp"])
      {:error, :cycle_detected}
  """
  @spec check_path([String.t()]) :: {:ok, :safe} | {:error, :cycle_detected}
  def check_path(path) when is_list(path) do
    if has_cycle?(path) do
      {:error, :cycle_detected}
    else
      {:ok, :safe}
    end
  end

  @doc """
  Get cycle detection statistics.

  ## Returns

      {:ok, %{
        tracked_events: 150,
        cycles_prevented: 5,
        avg_path_length: 2.3,
        expired_events: 10,
        cleanup_runs: 20
      }}
  """
  @spec stats() :: {:ok, map()}
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Clear all tracked events (for testing/debugging).
  """
  @spec clear_all() :: :ok
  def clear_all do
    GenServer.cast(__MODULE__, :clear_all)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    # Create ETS table for cycle tracking
    :ets.new(@ets_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Schedule cleanup
    {:ok, cleanup_timer} = :timer.send_interval(@cleanup_interval_ms, self(), :cleanup_expired)

    state = %{
      cleanup_timer: cleanup_timer,
      stats: %{
        tracked_events: 0,
        cycles_prevented: 0,
        max_hops_prevented: 0,
        stale_events_prevented: 0,
        cleanup_runs: 0,
        total_path_length: 0,
        total_events_checked: 0
      }
    }

    Logger.info("[MycelialHub.CycleDetector] Started with ETS table: #{@ets_table}")
    {:ok, state}
  end

  @impl true
  def handle_call({:check_event, event}, _from, state) do
    result = perform_cycle_check(event)

    # Update statistics
    new_state =
      update_in(state, [:stats, :total_events_checked], &(&1 + 1))
      |> update_in([:stats, :total_path_length], &(&1 + length(event.metadata.propagation_path)))
      |> maybe_increment_prevention_stat(result)

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    # @ets_table is created in init/1 and deleted only in terminate/2.
    tracked_count = EtsInfo.size!(@ets_table)

    avg_path_length =
      if state.stats.total_events_checked > 0 do
        state.stats.total_path_length / state.stats.total_events_checked
      else
        0.0
      end

    stats =
      state.stats
      |> Map.put(:tracked_events, tracked_count)
      |> Map.put(:avg_path_length, Float.round(avg_path_length, 2))

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:record_propagation, event}, state) do
    record_event_propagation(event)

    new_stats = Map.update!(state.stats, :tracked_events, &(&1 + 1))
    {:noreply, %{state | stats: new_stats}}
  end

  @impl true
  def handle_cast(:clear_all, state) do
    :ets.delete_all_objects(@ets_table)

    Logger.info("[MycelialHub.CycleDetector] Cleared all tracked events")

    new_state = %{
      state
      | stats: %{
          tracked_events: 0,
          cycles_prevented: 0,
          max_hops_prevented: 0,
          stale_events_prevented: 0,
          cleanup_runs: state.stats.cleanup_runs,
          total_path_length: 0,
          total_events_checked: 0
        }
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    expired_count = cleanup_expired_events()

    Logger.debug("[MycelialHub.CycleDetector] Cleanup: removed #{expired_count} expired events")

    new_stats =
      state.stats
      |> Map.update!(:cleanup_runs, &(&1 + 1))

    {:noreply, %{state | stats: new_stats}}
  end

  @impl true
  def terminate(_reason, state) do
    if state.cleanup_timer do
      :timer.cancel(state.cleanup_timer)
    end

    :ets.delete(@ets_table)
    :ok
  end

  ## Private Cycle Detection Logic

  defp perform_cycle_check(%Events{} = event) do
    # 1. Check if event is stale
    if event_expired?(event) do
      {:error, :stale_event}
    else
      # 2. Check hop limit
      if event.metadata.current_hop >= event.metadata.max_hops do
        {:error, :max_hops_exceeded}
      else
        # 3. Check for path cycle
        if path_has_cycle?(event.metadata.propagation_path) do
          {:error, :cycle_detected}
        else
          # 4. Check for content-based cycle
          if content_cycle_detected?(event) do
            {:error, :cycle_detected}
          else
            {:ok, :safe}
          end
        end
      end
    end
  end

  defp event_expired?(%Events{} = event) do
    if event.created_at do
      age_seconds =
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), event.created_at, :second)

      age_seconds > @default_ttl_seconds
    else
      false
    end
  end

  defp path_has_cycle?(path) when is_list(path) do
    has_cycle?(path)
  end

  defp has_cycle?(path) do
    path_set = MapSet.new(path)
    MapSet.size(path_set) < length(path)
  end

  defp content_cycle_detected?(%Events{} = event) do
    content_hash = compute_content_hash(event)

    case :ets.lookup(@ets_table, content_hash) do
      [{^content_hash, metadata}] ->
        # Found similar event - check if it's within TTL window
        recent_propagation?(metadata)

      [] ->
        # No similar event found
        false
    end
  end

  defp recent_propagation?(metadata) do
    if Map.get(metadata, :last_seen) do
      age_seconds =
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          Map.get(metadata, :last_seen),
          :second
        )

      # Consider it a cycle if seen within last 60 seconds
      age_seconds < 60
    else
      false
    end
  end

  defp record_event_propagation(%Events{} = event) do
    content_hash = compute_content_hash(event)

    metadata = %{
      event_id: event.id,
      type: event.type,
      source: event.source,
      target: event.target,
      propagation_path: event.metadata.propagation_path,
      last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
      created_at: event.created_at
    }

    # Check table size before inserting. A missing table raises a typed error here;
    # :undefined compared as "not below the limit" and sent it down the cleanup path.
    if EtsInfo.size!(@ets_table) < @max_tracked_events do
      :ets.insert(@ets_table, {content_hash, metadata})
    else
      # Table full - cleanup old entries
      cleanup_oldest_entries(100)
      :ets.insert(@ets_table, {content_hash, metadata})
    end

    :ok
  end

  defp cleanup_expired_events do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    expired =
      :ets.select(@ets_table, [
        {
          {:"$1", :"$2"},
          [
            {:andalso, {:"=/=", {:map_get, :last_seen, :"$2"}, :undefined},
             {:>, {:-, {:const, DateTime.to_unix(now)}, {:map_get, :last_seen, :"$2"}},
              @default_ttl_seconds}}
          ],
          [:"$1"]
        }
      ])

    Enum.each(expired, fn key ->
      :ets.delete(@ets_table, key)
    end)

    length(expired)
  end

  defp cleanup_oldest_entries(count) do
    # Get all entries
    all_entries = :ets.tab2list(@ets_table)

    # Sort by last_seen timestamp (oldest first)
    sorted =
      all_entries
      |> Enum.sort_by(fn {_hash, metadata} ->
        DateTime.to_unix(
          Map.get(metadata, :last_seen) || Map.get(metadata, :created_at) ||
            DateTime.utc_now() |> DateTime.truncate(:second)
        )
      end)

    # Delete oldest N entries
    sorted
    |> Enum.take(count)
    |> Enum.each(fn {hash, _metadata} ->
      :ets.delete(@ets_table, hash)
    end)

    :ok
  end

  defp compute_content_hash(%Events{} = event) do
    # Create hash from event type, source, target, and key payload fields
    content = "#{event.type}:#{event.source}:#{event.target}:#{inspect(event.payload)}"
    :crypto.hash(:sha256, content) |> Base.encode64(padding: false)
  end

  defp maybe_increment_prevention_stat(state, result) do
    case result do
      {:error, :cycle_detected} ->
        update_in(state, [:stats, :cycles_prevented], &(&1 + 1))

      {:error, :max_hops_exceeded} ->
        update_in(state, [:stats, :max_hops_prevented], &(&1 + 1))

      {:error, :stale_event} ->
        update_in(state, [:stats, :stale_events_prevented], &(&1 + 1))

      _ ->
        state
    end
  end
end
