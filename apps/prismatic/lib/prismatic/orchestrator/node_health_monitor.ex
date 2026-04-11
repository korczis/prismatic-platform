defmodule Prismatic.Orchestrator.NodeHealthMonitor do
  @moduledoc """
  Node health monitoring with heartbeat broadcasting and failure detection.

  The NodeHealthMonitor tracks the health and capabilities of all nodes in the cluster,
  broadcasting heartbeats via Phoenix.PubSub and detecting node failures.

  ## Architecture

      NodeHealthMonitor (GenServer)
      ├── Heartbeat broadcasting (every 5 seconds)
      ├── Node state tracking (ETS)
      ├── Failure detection (<15 seconds)
      └── Capability tracking (CPU, memory, GPU)

  ## PubSub Topics

  - `"orchestrator:nodes"` - Node heartbeat and status updates

  ## Features

  - **Automatic heartbeat** - Broadcasts node health every 5 seconds
  - **Failure detection** - Marks nodes unhealthy after 15 seconds of no heartbeat
  - **Capability tracking** - Tracks CPU, memory, network, GPU resources
  - **ETS storage** - Fast concurrent access to node state
  - **Metrics collection** - Track uptime, response times, failures

  ## Usage

      # Start monitor
      {:ok, _pid} = NodeHealthMonitor.start_link([])

      # List healthy nodes
      {:ok, nodes} = NodeHealthMonitor.list_healthy_nodes()

      # Get node info
      {:ok, node_info} = NodeHealthMonitor.get_node_info(:node@host)

      # Get all nodes (including unhealthy)
      {:ok, all_nodes} = NodeHealthMonitor.list_all_nodes()

  ## Node Capabilities

  Each node reports:
  - `:cpu_cores` - Total CPU cores
  - `:cpu_available` - Available CPU cores (1.0 - load_average)
  - `:memory_mb` - Total memory in MB
  - `:memory_available_mb` - Available memory in MB
  - `:network_bandwidth_mbps` - Network bandwidth
  - `:gpu_units` - GPU units (0 if none)

  ## Supervision

  Should be supervised under `Orchestrator.Supervisor`:

      children = [
        {NodeHealthMonitor, []},
        {DistributedOrchestrator, []},
        # ... other children
      ]
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:health_status_bounded,
    level: :L1,
    description: "Health status is bounded to :healthy, :degraded, :unhealthy",
    verification: :test
  )

  invariant(:check_interval_positive,
    level: :L1,
    description: "Health check interval is always positive",
    verification: :test
  )

  require Logger

  alias Prismatic.Orchestrator.EventStreamingAdapter

  @ets_table :node_health_state
  @pubsub Prismatic.PubSub
  @heartbeat_interval :timer.seconds(5)
  @failure_threshold :timer.seconds(15)

  defstruct [
    :node_name,
    :ets_table,
    :heartbeat_timer,
    :cleanup_timer,
    :metrics
  ]

  @type node_name :: atom()

  @type node_state :: :healthy | :degraded | :unhealthy | :unknown

  @type node_capabilities :: %{
          cpu_cores: float(),
          cpu_available: float(),
          memory_mb: non_neg_integer(),
          memory_available_mb: non_neg_integer(),
          network_bandwidth_mbps: non_neg_integer(),
          gpu_units: non_neg_integer()
        }

  @type node_info :: %{
          node: node_name(),
          state: node_state(),
          capabilities: node_capabilities(),
          last_heartbeat: DateTime.t(),
          uptime_seconds: non_neg_integer(),
          metadata: map()
        }

  @type t :: %__MODULE__{
          node_name: node_name(),
          ets_table: atom(),
          heartbeat_timer: reference() | nil,
          cleanup_timer: reference() | nil,
          metrics: map()
        }

  # === Client API ===

  @doc """
  Start the NodeHealthMonitor GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:ets_table` - ETS table name (default: :node_health_state)
  - `:heartbeat_interval` - Heartbeat interval in ms (default: 5000)
  - `:failure_threshold` - Failure detection threshold in ms (default: 15_000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc """
  List all healthy nodes in the cluster.

  ## Returns

  - `{:ok, nodes}` - List of healthy node info maps
  """
  @spec list_healthy_nodes() :: {:ok, [node_info()]}
  def list_healthy_nodes do
    GenServer.call(__MODULE__, :list_healthy_nodes, 30_000)
  end

  @doc """
  List all nodes (including unhealthy).

  ## Returns

  - `{:ok, nodes}` - List of all node info maps with health status
  """
  @spec list_all_nodes() :: {:ok, [node_info()]}
  def list_all_nodes do
    GenServer.call(__MODULE__, :list_all_nodes, 30_000)
  end

  @doc """
  Get specific node information.

  ## Parameters

  - `node` - Node name (atom)

  ## Returns

  - `{:ok, node_info}` - Node found with details
  - `{:error, :not_found}` - Node not in cluster
  """
  @spec get_node_info(node_name()) :: {:ok, node_info()} | {:error, :not_found}
  def get_node_info(node) when is_atom(node) do
    GenServer.call(__MODULE__, {:get_node_info, node}, 30_000)
  end

  @doc """
  Get health monitoring metrics.

  ## Returns

  - `{:ok, metrics}` - Metrics map with node counts, heartbeat stats
  """
  @spec metrics() :: {:ok, map()}
  def metrics do
    GenServer.call(__MODULE__, :metrics, 30_000)
  end

  # === GenServer Callbacks ===

  @impl true
  def init(opts) do
    # Create ETS table for node state
    ets_table = Keyword.get(opts, :ets_table, @ets_table)

    ets_table =
      case :ets.whereis(ets_table) do
        :undefined ->
          :ets.new(ets_table, [
            :set,
            :named_table,
            :public,
            read_concurrency: true,
            write_concurrency: true
          ])

        existing ->
          existing
      end

    # Subscribe to PubSub topic for heartbeats from other nodes
    :ok = Phoenix.PubSub.subscribe(@pubsub, "orchestrator:nodes")

    # Schedule heartbeat broadcast
    heartbeat_timer = Process.send_after(self(), :broadcast_heartbeat, @heartbeat_interval)

    # Schedule cleanup of stale nodes
    cleanup_timer = Process.send_after(self(), :cleanup_stale_nodes, @heartbeat_interval)

    state = %__MODULE__{
      node_name: node(),
      ets_table: ets_table,
      heartbeat_timer: heartbeat_timer,
      cleanup_timer: cleanup_timer,
      metrics: %{
        heartbeats_sent: 0,
        heartbeats_received: 0,
        nodes_marked_unhealthy: 0,
        nodes_recovered: 0
      }
    }

    # Broadcast initial heartbeat immediately
    send(self(), :broadcast_heartbeat)

    # Emit startup event
    emit_event(:monitor_started, %{
      node: node(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    Logger.info("NodeHealthMonitor started on node: #{node()}")

    {:ok, state}
  end

  @impl true
  def handle_call(:list_healthy_nodes, _from, state) do
    healthy_nodes =
      state.ets_table
      |> :ets.tab2list()
      |> Enum.filter(fn {_node, info} -> info.state == :healthy end)
      |> Enum.map(fn {_node, info} -> info end)
      |> Enum.sort_by(& &1.node)

    {:reply, {:ok, healthy_nodes}, state}
  end

  @impl true
  def handle_call(:list_all_nodes, _from, state) do
    all_nodes =
      state.ets_table
      |> :ets.tab2list()
      |> Enum.map(fn {_node, info} -> info end)
      |> Enum.sort_by(& &1.node)

    {:reply, {:ok, all_nodes}, state}
  end

  @impl true
  def handle_call({:get_node_info, node}, _from, state) do
    case :ets.lookup(state.ets_table, node) do
      [{^node, info}] -> {:reply, {:ok, info}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call(:metrics, _from, state) do
    node_counts = %{
      total_nodes: :ets.info(state.ets_table, :size),
      healthy_nodes: count_nodes_by_state(state, :healthy),
      degraded_nodes: count_nodes_by_state(state, :degraded),
      unhealthy_nodes: count_nodes_by_state(state, :unhealthy),
      unknown_nodes: count_nodes_by_state(state, :unknown)
    }

    enhanced_metrics =
      Map.merge(state.metrics, node_counts)
      |> Map.put(:monitor_node, state.node_name)
      |> Map.put(:uptime_seconds, :erlang.monotonic_time(:second))

    {:reply, {:ok, enhanced_metrics}, state}
  end

  @impl true
  def handle_info(:broadcast_heartbeat, state) do
    # Collect current node capabilities
    capabilities = collect_node_capabilities()

    # Broadcast heartbeat via PubSub
    :ok =
      Phoenix.PubSub.broadcast(@pubsub, "orchestrator:nodes", {
        :node_heartbeat,
        state.node_name,
        capabilities,
        DateTime.utc_now() |> DateTime.truncate(:second)
      })

    # Update own node info in ETS
    node_info = %{
      node: state.node_name,
      state: :healthy,
      capabilities: capabilities,
      last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second),
      uptime_seconds: :erlang.statistics(:wall_clock) |> elem(0) |> div(1000),
      metadata: %{
        otp_release: :erlang.system_info(:otp_release) |> to_string(),
        erts_version: :erlang.system_info(:version) |> to_string(),
        os: :os.type() |> inspect()
      }
    }

    :ets.insert(state.ets_table, {state.node_name, node_info})

    # Update metrics
    updated_metrics = Map.update!(state.metrics, :heartbeats_sent, &(&1 + 1))

    # Schedule next heartbeat
    heartbeat_timer = Process.send_after(self(), :broadcast_heartbeat, @heartbeat_interval)

    {:noreply, %{state | heartbeat_timer: heartbeat_timer, metrics: updated_metrics}}
  end

  @impl true
  def handle_info(:cleanup_stale_nodes, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    threshold_time = DateTime.add(now, -div(@failure_threshold, 1000), :second)

    # Find stale nodes
    stale_nodes =
      state.ets_table
      |> :ets.tab2list()
      |> Enum.filter(fn {_node, info} ->
        DateTime.compare(info.last_heartbeat, threshold_time) == :lt and
          info.state != :unhealthy
      end)
      |> Enum.map(fn {node, _info} -> node end)

    # Mark stale nodes as unhealthy
    updated_state =
      Enum.reduce(stale_nodes, state, fn node, acc_state ->
        case :ets.lookup(acc_state.ets_table, node) do
          [{^node, info}] ->
            updated_info = %{info | state: :unhealthy}
            :ets.insert(acc_state.ets_table, {node, updated_info})

            # Broadcast node failure
            :ok =
              Phoenix.PubSub.broadcast(@pubsub, "orchestrator:nodes", {
                :node_failed,
                node
              })

            emit_event(:node_marked_unhealthy, %{
              node: node,
              last_heartbeat: info.last_heartbeat
            })

            Logger.warning("Node marked unhealthy: #{node}")

            %{
              acc_state
              | metrics: Map.update!(acc_state.metrics, :nodes_marked_unhealthy, &(&1 + 1))
            }

          [] ->
            acc_state
        end
      end)

    # Schedule next cleanup
    cleanup_timer = Process.send_after(self(), :cleanup_stale_nodes, @heartbeat_interval)

    {:noreply, %{updated_state | cleanup_timer: cleanup_timer}}
  end

  @impl true
  def handle_info({:node_heartbeat, node, capabilities, timestamp}, state) do
    # Ignore own heartbeats
    if node == state.node_name do
      {:noreply, state}
    else
      # Update or create node info
      existing_info = :ets.lookup(state.ets_table, node)

      {node_info, metrics_update} =
        case existing_info do
          [{^node, info}] ->
            # Update existing node
            recovered = info.state == :unhealthy

            updated_info = %{
              info
              | state: :healthy,
                capabilities: capabilities,
                last_heartbeat: timestamp
            }

            if recovered do
              emit_event(:node_recovered, %{node: node})
              Logger.info("Node recovered: #{node}")
            end

            metrics_fn =
              if recovered do
                &Map.update!(&1, :nodes_recovered, fn x -> x + 1 end)
              else
                & &1
              end

            {updated_info, metrics_fn}

          [] ->
            # New node discovered
            new_info = %{
              node: node,
              state: :healthy,
              capabilities: capabilities,
              last_heartbeat: timestamp,
              uptime_seconds: 0,
              metadata: %{}
            }

            emit_event(:node_discovered, %{node: node, capabilities: capabilities})
            Logger.info("New node discovered: #{node}")

            {new_info, & &1}
        end

      :ets.insert(state.ets_table, {node, node_info})

      updated_metrics =
        state.metrics
        |> Map.update!(:heartbeats_received, &(&1 + 1))
        |> metrics_update.()

      {:noreply, %{state | metrics: updated_metrics}}
    end
  end

  @impl true
  def handle_info({:external_heartbeat, node, capabilities}, state) do
    # Test helper: Allow injection of mock capabilities
    node_info = %{
      node: node,
      state: :healthy,
      capabilities: capabilities,
      last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second),
      uptime_seconds: 0,
      metadata: %{test_injection: true}
    }

    :ets.insert(state.ets_table, {node, node_info})
    Logger.debug("External heartbeat injected for node: #{node}")

    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    # Catch-all handler for unexpected messages
    Logger.debug("NodeHealthMonitor received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # === Private Functions ===

  defp collect_node_capabilities do
    # Get Erlang memory info
    memory_data = :erlang.memory()
    erlang_total_bytes = Keyword.get(memory_data, :total)

    # Estimate available memory: use 50% of Erlang total as a reasonable heuristic
    # In production, use :memsup.get_system_memory_data() if available
    {total_memory_mb, available_memory_mb} =
      try do
        # Try to get actual system memory if memsup is available
        case :memsup.get_system_memory_data() do
          data when is_list(data) ->
            system_total = Keyword.get(data, :system_total_memory, 0)
            free_memory = Keyword.get(data, :free_memory, 0)
            {div(system_total, 1_048_576), max(0, div(free_memory, 1_048_576))}

          _ ->
            # Fallback to Erlang memory info
            mb = div(erlang_total_bytes, 1_048_576)
            {mb * 2, mb}
        end
      rescue
        _ ->
          mb = div(erlang_total_bytes, 1_048_576)
          {mb * 2, mb}
      catch
        _, _ ->
          mb = div(erlang_total_bytes, 1_048_576)
          {mb * 2, mb}
      end

    # Get CPU info (simplified - use :cpu_sup in production)
    schedulers = :erlang.system_info(:schedulers_online)

    # Safe CPU load detection - cpu_sup may not be available
    load_avg =
      try do
        {avg, _} = :cpu_sup.avg1()
        avg
      rescue
        _ -> 0
      catch
        _, _ -> 0
      end

    cpu_available = max(0.1, schedulers - load_avg / 256.0)

    %{
      cpu_cores: schedulers * 1.0,
      cpu_available: cpu_available,
      memory_mb: total_memory_mb,
      # Ensure at least 100MB reported
      memory_available_mb: max(100, available_memory_mb),
      network_bandwidth_mbps: 1000,
      # Default - would need OS-specific detection
      gpu_units: 0
      # Default - would need GPU detection
    }
  rescue
    _error ->
      # Fallback to safe defaults
      schedulers = :erlang.system_info(:schedulers_online)

      %{
        cpu_cores: schedulers * 1.0,
        cpu_available: schedulers * 0.8,
        memory_mb: 8192,
        memory_available_mb: 4096,
        network_bandwidth_mbps: 1000,
        gpu_units: 0
      }
  end

  defp count_nodes_by_state(state, target_state) do
    state.ets_table
    |> :ets.tab2list()
    |> Enum.count(fn {_node, info} -> info.state == target_state end)
  end

  defp emit_event(event_type, metadata) do
    # Use the correct EventStreamingAdapter API - write_event(type, session_id, data)
    # Using "orchestrator.node_health" as the session_id for node health events
    session_id = "orchestrator.node_health"
    EventStreamingAdapter.write_event(event_type, session_id, metadata)
  end
end
