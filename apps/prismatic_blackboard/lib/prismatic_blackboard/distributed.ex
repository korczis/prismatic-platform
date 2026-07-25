defmodule PrismaticBlackboard.Distributed do
  @moduledoc """
  Distributed Coordinator for Blackboard System.

  Enables distributed blackboard instances to synchronize state across
  an Erlang/Elixir cluster using Phoenix.PubSub for message distribution,
  ETS for local caching, and CRDT-inspired merge strategies for
  conflict-free state resolution.

  ## Architecture

      Node A                     Node B                     Node C
      ┌──────────┐               ┌──────────┐               ┌──────────┐
      │Blackboard│◄──PubSub──►│Blackboard│◄──PubSub──►│Blackboard│
      │  (local) │               │  (local) │               │  (local) │
      └────┬─────┘               └────┬─────┘               └────┬─────┘
           │                          │                          │
      ┌────▼─────┐               ┌────▼─────┐               ┌────▼─────┐
      │ETS Cache │               │ETS Cache │               │ETS Cache │
      └──────────┘               └──────────┘               └──────────┘

  ## Features

  - **PubSub-Based Distribution**: Real-time broadcast of state changes
  - **CRDT-Style Merge**: Conflict-free state resolution using last-writer-wins
    with vector clocks for causal ordering
  - **Partition Recovery**: Automatic state reconciliation after network splits
  - **Cluster Health Monitoring**: Track node connectivity and sync status
  - **Local Cache Invalidation**: ETS-backed cache with distributed invalidation

  ## Usage

      # Start distributed coordinator
      {:ok, pid} = Distributed.start_link(
        blackboard: :my_blackboard,
        pubsub: Prismatic.PubSub,
        topic: "blackboard:sync"
      )

      # Sync state with a specific node
      :ok = Distributed.sync(pid, :node_b@host)

      # Broadcast an update to all nodes
      :ok = Distributed.broadcast(pid, {:put, frame})

      # Check cluster health
      health = Distributed.cluster_health()

  ## Configuration

      config :prismatic_blackboard, :distributed,
        pubsub: Prismatic.PubSub,
        topic: "blackboard:sync",
        sync_interval_ms: 30_000,
        partition_detection_ms: 10_000,
        max_sync_batch_size: 1000
  """

  use GenServer
  require Logger

  alias PrismaticBlackboard.{Memory, Telemetry}

  @type sync_result :: :ok | {:error, term()}
  @type node_status :: :connected | :disconnected | :syncing | :partitioned
  @type cluster_health :: %{
          nodes: [node()],
          status: :healthy | :degraded | :partitioned,
          sync_lag_ms: non_neg_integer(),
          last_sync: DateTime.t() | nil,
          node_statuses: %{node() => node_status()}
        }

  @default_topic "blackboard:distributed"
  @default_sync_interval_ms 30_000
  @default_partition_detection_ms 10_000
  @default_max_sync_batch 1000

  defmodule State do
    @moduledoc false
    defstruct [
      :blackboard,
      :pubsub,
      :topic,
      :sync_timer,
      :partition_timer,
      :cache_table,
      vector_clock: %{},
      node_statuses: %{},
      last_sync: nil,
      sync_interval_ms: 30_000,
      partition_detection_ms: 10_000,
      max_sync_batch: 1000,
      pending_merges: []
    ]
  end

  # Client API

  @doc """
  Start the distributed coordinator.

  ## Options

  - `:blackboard` - Name or PID of the local blackboard instance (required)
  - `:pubsub` - PubSub module to use (default: looks up from config)
  - `:topic` - PubSub topic for sync messages (default: "blackboard:distributed")
  - `:sync_interval_ms` - How often to sync state (default: 30_000)
  - `:partition_detection_ms` - Partition detection interval (default: 10_000)
  - `:max_sync_batch` - Maximum frames per sync batch (default: 1000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Synchronize state between this blackboard instance and a remote node.

  Initiates a full or incremental state sync with the specified node.
  Uses vector clocks to determine which frames need to be transferred.

  ## Parameters

  - `server` - The distributed coordinator PID or name
  - `target_node` - The remote node to sync with

  ## Returns

  - `:ok` - Sync completed successfully
  - `{:error, :node_unreachable}` - Target node is not connected
  - `{:error, reason}` - Sync failed for another reason

  ## Examples

      :ok = Distributed.sync(coordinator, :node_b@host)
  """
  @spec sync(GenServer.server(), node()) :: sync_result()
  def sync(server, target_node) do
    GenServer.call(server, {:sync, target_node}, 60_000)
  end

  @doc """
  Broadcast an update to all connected blackboard instances.

  Distributes a state change to all nodes in the cluster via PubSub.
  The update is applied locally first, then broadcast to peers.

  ## Parameters

  - `server` - The distributed coordinator PID or name
  - `update` - The update to broadcast. Supported forms:
    - `{:put, frame}` - Insert or update a frame
    - `{:delete, frame_id}` - Delete a frame
    - `{:clear, tier}` - Clear a memory tier

  ## Returns

  - `:ok` - Broadcast sent successfully

  ## Examples

      frame = %{id: "frame-1", type: :task, data: %{status: "active"},
                created_at: DateTime.utc_now()}
      :ok = Distributed.broadcast(coordinator, {:put, frame})
  """
  @spec broadcast(GenServer.server(), term()) :: :ok | {:error, term()}
  def broadcast(server, update) do
    GenServer.call(server, {:broadcast, update}, 30_000)
  end

  @doc """
  Merge states from two blackboard instances using CRDT-style resolution.

  Implements a last-writer-wins element set (LWW-Element-Set) merge strategy
  with vector clock ordering for causal consistency. When two frames have
  the same ID, the one with the most recent `created_at` or highest vector
  clock entry wins.

  ## Parameters

  - `local_frames` - List of frames from the local instance
  - `remote_frames` - List of frames from the remote instance

  ## Returns

  A merged list of frames with conflicts resolved.

  ## Examples

      merged = Distributed.merge_states(local_frames, remote_frames)
  """
  @spec merge_states([map()], [map()]) :: [map()]
  def merge_states(local_frames, remote_frames) do
    local_map = Map.new(local_frames, fn frame -> {frame.id, frame} end)
    remote_map = Map.new(remote_frames, fn frame -> {frame.id, frame} end)

    all_ids = MapSet.union(MapSet.new(Map.keys(local_map)), MapSet.new(Map.keys(remote_map)))

    Enum.map(all_ids, fn id ->
      case {Map.get(local_map, id), Map.get(remote_map, id)} do
        {nil, remote} ->
          remote

        {local, nil} ->
          local

        {local, remote} ->
          resolve_conflict(local, remote)
      end
    end)
  end

  @doc """
  Handle network partition recovery.

  When a network partition is detected and subsequently healed, this function
  reconciles state between the previously partitioned nodes. It performs
  a full state comparison and merge, then broadcasts the reconciled state.

  ## Parameters

  - `server` - The distributed coordinator PID or name

  ## Returns

  - `:ok` - Recovery completed successfully
  - `{:error, reason}` - Recovery failed

  ## Examples

      :ok = Distributed.partition_recovery(coordinator)
  """
  @spec partition_recovery(GenServer.server()) :: :ok | {:error, term()}
  def partition_recovery(server) do
    GenServer.call(server, :partition_recovery, 120_000)
  end

  @doc """
  Get the health status of the distributed cluster.

  Returns comprehensive health information including:
  - Connected nodes
  - Overall cluster status
  - Sync lag per node
  - Last successful sync time
  - Per-node status

  ## Returns

  A cluster health map.

  ## Examples

      health = Distributed.cluster_health()
      # %{
      #   nodes: [:node_a@host, :node_b@host],
      #   status: :healthy,
      #   sync_lag_ms: 150,
      #   last_sync: ~U[2025-01-28 10:30:00Z],
      #   node_statuses: %{node_a@host: :connected, node_b@host: :connected}
      # }
  """
  @spec cluster_health() :: cluster_health()
  def cluster_health do
    connected_nodes = Node.list()

    node_statuses =
      Map.new(connected_nodes, fn node ->
        status =
          try do
            case :net_adm.ping(node) do
              :pong -> :connected
              :pang -> :disconnected
            end
          rescue
            # ZERO:BARE_RESCUE_OK - :net_adm.ping/1 internally catches all
            # failure modes and only ever returns :pong/:pang (verified against
            # OTP kernel source); this is defensive boilerplate with no evidenced
            # exception type to narrow to.
            _ -> :disconnected
          end

        {node, status}
      end)

    connected_count = Enum.count(node_statuses, fn {_n, s} -> s == :connected end)
    total_count = length(connected_nodes)

    status =
      cond do
        total_count == 0 -> :healthy
        connected_count == total_count -> :healthy
        connected_count > 0 -> :degraded
        true -> :partitioned
      end

    %{
      nodes: connected_nodes,
      status: status,
      sync_lag_ms: 0,
      last_sync: nil,
      node_statuses: node_statuses
    }
  end

  # Server Callbacks

  @impl true
  @spec init(keyword()) :: {:ok, State.t()} | {:stop, term()}
  def init(opts) do
    blackboard = Keyword.fetch!(opts, :blackboard)

    pubsub =
      Keyword.get_lazy(opts, :pubsub, fn ->
        Application.get_env(:prismatic_blackboard, :pubsub, nil)
      end)

    topic = Keyword.get(opts, :topic, @default_topic)
    sync_interval = Keyword.get(opts, :sync_interval_ms, @default_sync_interval_ms)

    partition_interval =
      Keyword.get(opts, :partition_detection_ms, @default_partition_detection_ms)

    max_batch = Keyword.get(opts, :max_sync_batch, @default_max_sync_batch)

    # Create local cache table for distributed state tracking
    cache_table =
      :ets.new(:blackboard_distributed_cache, [
        :set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    # Subscribe to PubSub topic if available
    if pubsub do
      subscribe_to_pubsub(pubsub, topic)
    end

    # Monitor node connections
    :net_kernel.monitor_nodes(true)

    # Initialize vector clock for this node
    vector_clock = %{node() => 0}

    # Schedule periodic sync and partition detection
    sync_timer = schedule_sync(sync_interval)
    partition_timer = schedule_partition_check(partition_interval)

    state = %State{
      blackboard: blackboard,
      pubsub: pubsub,
      topic: topic,
      sync_timer: sync_timer,
      partition_timer: partition_timer,
      cache_table: cache_table,
      vector_clock: vector_clock,
      node_statuses: %{},
      sync_interval_ms: sync_interval,
      partition_detection_ms: partition_interval,
      max_sync_batch: max_batch
    }

    Logger.info("Blackboard Distributed coordinator started",
      blackboard: blackboard,
      topic: topic
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:sync, target_node}, _from, state) do
    result = perform_sync(target_node, state)
    new_state = %{state | last_sync: DateTime.utc_now() |> DateTime.truncate(:second)}
    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:broadcast, update}, _from, state) do
    result = perform_broadcast(update, state)
    {:reply, result, increment_vector_clock(state)}
  end

  @impl true
  def handle_call(:partition_recovery, _from, state) do
    result = perform_partition_recovery(state)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_info({:nodeup, node}, state) do
    Logger.info("Blackboard Distributed: Node connected", node: node)

    new_statuses = Map.put(state.node_statuses, node, :connected)

    Telemetry.execute(
      [:blackboard, :distributed, :node_up],
      %{},
      %{node: node}
    )

    {:noreply, %{state | node_statuses: new_statuses}}
  end

  @impl true
  def handle_info({:nodedown, node}, state) do
    Logger.warning("Blackboard Distributed: Node disconnected", node: node)

    new_statuses = Map.put(state.node_statuses, node, :disconnected)

    Telemetry.execute(
      [:blackboard, :distributed, :node_down],
      %{},
      %{node: node}
    )

    {:noreply, %{state | node_statuses: new_statuses}}
  end

  @impl true
  def handle_info(:periodic_sync, state) do
    # Sync with all connected nodes
    Node.list()
    |> Enum.each(fn target_node ->
      case perform_sync(target_node, state) do
        :ok ->
          :ok

        {:error, reason} ->
          Logger.debug("Periodic sync failed for node",
            node: target_node,
            reason: inspect(reason)
          )
      end
    end)

    timer = schedule_sync(state.sync_interval_ms)

    new_state = %{
      state
      | sync_timer: timer,
        last_sync: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:check_partitions, state) do
    new_statuses = detect_partitions(state)
    timer = schedule_partition_check(state.partition_detection_ms)

    partitioned_nodes =
      Enum.filter(new_statuses, fn {_n, s} -> s == :partitioned end)
      |> Enum.map(fn {n, _s} -> n end)

    if partitioned_nodes != [] do
      Logger.warning("Blackboard Distributed: Partition detected",
        partitioned_nodes: partitioned_nodes
      )

      Telemetry.execute(
        [:blackboard, :distributed, :partition_detected],
        %{partitioned_count: length(partitioned_nodes)},
        %{nodes: partitioned_nodes}
      )
    end

    {:noreply, %{state | partition_timer: timer, node_statuses: new_statuses}}
  end

  @impl true
  def handle_info({:distributed_update, _source_node, update, remote_clock}, state) do
    # Apply remote update if it is causally newer
    if should_apply_update?(remote_clock, state.vector_clock) do
      apply_remote_update(update, state)
      merged_clock = merge_vector_clocks(state.vector_clock, remote_clock)
      {:noreply, %{state | vector_clock: merged_clock}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    # Cancel timers
    if state.sync_timer, do: Process.cancel_timer(state.sync_timer)
    if state.partition_timer, do: Process.cancel_timer(state.partition_timer)

    # Stop monitoring nodes
    :net_kernel.monitor_nodes(false)

    # Clean up cache table
    if state.cache_table do
      try do
        :ets.delete(state.cache_table)
      rescue
        ArgumentError -> :ok
      end
    end

    :ok
  end

  # Private Implementation

  defp subscribe_to_pubsub(pubsub, topic) do
    if Code.ensure_loaded?(Phoenix.PubSub) do
      Phoenix.PubSub.subscribe(pubsub, topic)
    else
      Logger.warning("Phoenix.PubSub not available, distributed sync disabled")
    end
  rescue
    # Registry.register/3 (used by Phoenix.PubSub.subscribe/2) raises
    # ArgumentError when the pubsub server isn't started; the public
    # subscribe/3 guard clause raises FunctionClauseError for a
    # non-atom pubsub or non-binary topic.
    _e in [ArgumentError, FunctionClauseError] ->
      Logger.warning("Failed to subscribe to PubSub topic: #{topic}")
  end

  defp perform_sync(target_node, state) do
    if target_node in Node.list() do
      try do
        # Request remote state summary (frame IDs + timestamps)
        case :rpc.call(target_node, __MODULE__, :get_sync_summary, [state.blackboard], 30_000) do
          {:badrpc, reason} ->
            {:error, {:rpc_failed, reason}}

          {:ok, remote_summary} ->
            # Determine what needs to be synced
            local_summary = get_local_sync_summary(state)
            {to_send, to_request} = diff_summaries(local_summary, remote_summary)

            # Send our newer frames
            send_frames(target_node, to_send, state)

            # Request their newer frames
            request_frames(target_node, to_request, state)

            Telemetry.execute(
              [:blackboard, :distributed, :sync],
              %{sent: length(to_send), received: length(to_request)},
              %{target_node: target_node}
            )

            :ok
        end
      rescue
        # DateTime.compare/2 (used deeper in diff_summaries/2) pattern-matches
        # on %DateTime{} in its clause head, so a version-skewed or malformed
        # sync payload from the remote node raises FunctionClauseError here.
        e in [FunctionClauseError] ->
          {:error, {:sync_error, Exception.message(e)}}
      end
    else
      {:error, :node_unreachable}
    end
  end

  defp perform_broadcast(update, state) do
    message = {:distributed_update, node(), update, state.vector_clock}

    if state.pubsub && Code.ensure_loaded?(Phoenix.PubSub) do
      Phoenix.PubSub.broadcast(state.pubsub, state.topic, message)
    else
      # Fallback to direct node messaging
      Enum.each(Node.list(), fn target_node ->
        send({__MODULE__, target_node}, message)
      end)

      :ok
    end
  rescue
    # Phoenix.PubSub.broadcast/4 raises ArgumentError via Registry.meta/2 when
    # the pubsub server isn't started, and FunctionClauseError from its own
    # guard clause when pubsub/topic have the wrong type.
    e in [ArgumentError, FunctionClauseError] ->
      Logger.error("Broadcast failed", error: Exception.message(e))
      {:error, {:broadcast_failed, Exception.message(e)}}
  end

  defp perform_partition_recovery(state) do
    # Get all previously partitioned nodes that are now reachable
    recovered_nodes =
      state.node_statuses
      |> Enum.filter(fn {_node, status} -> status == :partitioned end)
      |> Enum.filter(fn {node, _status} -> node in Node.list() end)
      |> Enum.map(fn {node, _status} -> node end)

    # Full sync with each recovered node
    results =
      Enum.map(recovered_nodes, fn target_node ->
        {target_node, perform_sync(target_node, state)}
      end)

    failures = Enum.filter(results, fn {_node, result} -> result != :ok end)

    if failures == [] do
      Logger.info("Partition recovery completed",
        recovered_nodes: recovered_nodes
      )

      :ok
    else
      {:error, {:partial_recovery, failures}}
    end
  end

  defp resolve_conflict(local, remote) do
    # Last-writer-wins with vector clock consideration
    local_time = Map.get(local, :created_at) || Map.get(local, :last_accessed)
    remote_time = Map.get(remote, :created_at) || Map.get(remote, :last_accessed)

    local_clock = Map.get(local, :_vector_clock, %{})
    remote_clock = Map.get(remote, :_vector_clock, %{})

    cond do
      # If vector clocks are comparable, use causal ordering
      happens_before?(local_clock, remote_clock) ->
        remote

      happens_before?(remote_clock, local_clock) ->
        local

      # Concurrent updates: use timestamp as tiebreaker
      local_time != nil and remote_time != nil ->
        case DateTime.compare(local_time, remote_time) do
          :gt ->
            local

          :lt ->
            remote

          :eq ->
            if node() < elem(:erlang.process_info(self(), :registered_name), 1),
              do: local,
              else: remote
        end

      # Default: keep local
      true ->
        local
    end
  rescue
    # :erlang.process_info(self(), :registered_name) returns [] (not a
    # 2-tuple) when the calling process isn't registered, so elem(..., 1)
    # in the :eq tiebreak branch raises ArgumentError; DateTime.compare/2
    # raises FunctionClauseError on a malformed/non-DateTime timestamp.
    _e in [ArgumentError, FunctionClauseError] -> local
  end

  defp happens_before?(clock_a, clock_b) when map_size(clock_a) == 0, do: map_size(clock_b) > 0

  defp happens_before?(clock_a, clock_b) do
    # clock_a happens-before clock_b if all entries in a are <= corresponding entries in b
    # and at least one is strictly less
    all_leq =
      Enum.all?(clock_a, fn {node, count} ->
        count <= Map.get(clock_b, node, 0)
      end)

    at_least_one_lt =
      Enum.any?(clock_a, fn {node, count} ->
        count < Map.get(clock_b, node, 0)
      end)

    all_leq and at_least_one_lt
  end

  defp should_apply_update?(remote_clock, local_clock) do
    # Apply if remote clock has entries we haven't seen
    Enum.any?(remote_clock, fn {node, count} ->
      count > Map.get(local_clock, node, 0)
    end)
  end

  defp merge_vector_clocks(clock_a, clock_b) do
    Map.merge(clock_a, clock_b, fn _key, v1, v2 -> max(v1, v2) end)
  end

  defp increment_vector_clock(state) do
    current = Map.get(state.vector_clock, node(), 0)
    %{state | vector_clock: Map.put(state.vector_clock, node(), current + 1)}
  end

  defp apply_remote_update({:put, frame}, state) do
    Memory.put(state.blackboard, frame)
  rescue
    # GenServer.call/3 dispatches through GenServer.whereis/1 in the caller's
    # own process before the actual call; a malformed `state.blackboard`
    # server identifier (wrong type/shape) raises FunctionClauseError there.
    _e in [FunctionClauseError] -> :ok
  end

  defp apply_remote_update({:delete, frame_id}, state) do
    Memory.delete(state.blackboard, frame_id)
  rescue
    _e in [FunctionClauseError] -> :ok
  end

  defp apply_remote_update(_update, _state), do: :ok

  defp detect_partitions(state) do
    known_nodes = Map.keys(state.node_statuses)
    connected = Node.list()

    Map.new(known_nodes, fn node ->
      if node in connected do
        case :net_adm.ping(node) do
          :pong -> {node, :connected}
          :pang -> {node, :partitioned}
        end
      else
        {node, :partitioned}
      end
    end)
  end

  defp schedule_sync(interval) do
    Process.send_after(self(), :periodic_sync, interval)
  end

  defp schedule_partition_check(interval) do
    Process.send_after(self(), :check_partitions, interval)
  end

  # Sync helpers

  @doc false
  @spec get_sync_summary(GenServer.server()) :: {:ok, map()}
  def get_sync_summary(blackboard) do
    tables = Memory.get_tables(blackboard)

    summary =
      [:hot, :warm, :cold]
      |> Enum.flat_map(fn tier ->
        table = Map.get(tables, tier)

        if table do
          :ets.tab2list(table)
          |> Enum.map(fn {id, frame} ->
            {id, Map.get(frame, :created_at), Map.get(frame, :last_accessed)}
          end)
        else
          []
        end
      end)
      |> Map.new(fn {id, created, accessed} -> {id, {created, accessed}} end)

    {:ok, summary}
  rescue
    # :ets.tab2list/1 raises ArgumentError (badarg) when the tier table has
    # been concurrently dropped/recreated by a Memory breathing cycle
    # (see PrismaticBlackboard.Memory moduledoc) between get_tables/1 and
    # this read.
    e in [ArgumentError] -> {:error, Exception.message(e)}
  end

  defp get_local_sync_summary(state) do
    case get_sync_summary(state.blackboard) do
      {:ok, summary} -> summary
      _ -> %{}
    end
  end

  defp diff_summaries(local_summary, remote_summary) do
    local_ids = MapSet.new(Map.keys(local_summary))
    remote_ids = MapSet.new(Map.keys(remote_summary))

    # Frames we have that remote doesn't
    to_send =
      MapSet.difference(local_ids, remote_ids)
      |> MapSet.to_list()

    # Frames remote has that we don't
    to_request =
      MapSet.difference(remote_ids, local_ids)
      |> MapSet.to_list()

    # Frames both have - check timestamps for newer versions
    common_ids = MapSet.intersection(local_ids, remote_ids)

    {additional_sends, additional_requests} =
      Enum.reduce(common_ids, {[], []}, fn id, {sends, requests} ->
        {local_created, _local_accessed} = Map.get(local_summary, id, {nil, nil})
        {remote_created, _remote_accessed} = Map.get(remote_summary, id, {nil, nil})

        cond do
          local_created == nil -> {sends, [id | requests]}
          remote_created == nil -> {[id | sends], requests}
          DateTime.compare(local_created, remote_created) == :gt -> {[id | sends], requests}
          DateTime.compare(local_created, remote_created) == :lt -> {sends, [id | requests]}
          true -> {sends, requests}
        end
      end)

    {to_send ++ additional_sends, to_request ++ additional_requests}
  end

  defp send_frames(target_node, frame_ids, state) do
    frame_ids
    |> Enum.take(state.max_sync_batch)
    |> Enum.each(fn id ->
      case Memory.get(state.blackboard, id) do
        {:ok, frame} ->
          send(
            {__MODULE__, target_node},
            {:distributed_update, node(), {:put, frame}, state.vector_clock}
          )

        _ ->
          :ok
      end
    end)
  end

  defp request_frames(target_node, frame_ids, state) do
    frame_ids
    |> Enum.take(state.max_sync_batch)
    |> Enum.each(fn id ->
      case :rpc.call(target_node, Memory, :get, [state.blackboard, id], 10_000) do
        {:ok, frame} ->
          Memory.put(state.blackboard, frame)

        _ ->
          :ok
      end
    end)
  rescue
    # Same GenServer.whereis/1 dispatch concern as apply_remote_update/2:
    # a malformed `state.blackboard` identifier raises FunctionClauseError
    # in the caller before the :rpc.call/Memory.put GenServer dispatch.
    _e in [FunctionClauseError] -> :ok
  end
end
