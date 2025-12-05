defmodule PrismaticMcpCluster.Cluster do
  @moduledoc """
  Cluster coordination module for distributed MCP operations.

  Manages node discovery, process distribution, and cluster-wide state
  synchronization using libcluster, Horde, and :pg.
  """

  require Logger

  @doc """
  Get all cluster nodes currently active.
  """
  @spec nodes() :: [node()]
  def nodes do
    [Node.self() | Node.list()]
  end

  @doc """
  Get cluster topology information.
  """
  @spec topology() :: %{
          total_nodes: pos_integer(),
          local_node: node(),
          remote_nodes: [node()],
          registry_members: pos_integer(),
          supervisor_members: pos_integer()
        }
  def topology do
    local_node = Node.self()
    remote_nodes = Node.list()

    %{
      total_nodes: length(remote_nodes) + 1,
      local_node: local_node,
      remote_nodes: remote_nodes,
      registry_members: length(Horde.Registry.members(PrismaticMcpCluster.Registry)),
      supervisor_members: length(Horde.DynamicSupervisor.members(PrismaticMcpCluster.DynamicSupervisor))
    }
  end

  @doc """
  Start a distributed process across the cluster.

  Uses Horde.DynamicSupervisor to automatically place the process
  on the optimal node.
  """
  @spec start_distributed_process(module(), term(), Keyword.t()) :: {:ok, pid()} | {:error, term()}
  def start_distributed_process(module, args, opts \\ []) do
    child_spec = %{
      id: opts[:id] || module,
      start: {module, :start_link, [args]},
      restart: opts[:restart] || :transient,
      shutdown: opts[:shutdown] || 5000,
      type: opts[:type] || :worker
    }

    case Horde.DynamicSupervisor.start_child(PrismaticMcpCluster.DynamicSupervisor, child_spec) do
      {:ok, pid} ->
        Logger.info("Started distributed process #{module} on #{inspect(node(pid))}")
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        Logger.debug("Distributed process #{module} already running on #{inspect(node(pid))}")
        {:ok, pid}

      error ->
        Logger.error("Failed to start distributed process #{module}: #{inspect(error)}")
        error
    end
  end

  @doc """
  Register a process in the distributed registry.
  """
  @spec register(term(), pid(), term()) :: {:ok, pid()} | {:error, term()}
  def register(key, pid, value \\ nil) do
    Horde.Registry.register(PrismaticMcpCluster.Registry, key, value)
  end

  @doc """
  Lookup a process in the distributed registry.
  """
  @spec lookup(term()) :: [{pid(), term()}]
  def lookup(key) do
    Horde.Registry.lookup(PrismaticMcpCluster.Registry, key)
  end

  @doc """
  Join a process group for cluster-wide communication.
  """
  @spec join_group(atom(), pid()) :: :ok
  def join_group(group, pid \\ self()) do
    :pg.join(group, pid)
  end

  @doc """
  Leave a process group.
  """
  @spec leave_group(atom(), pid()) :: :ok
  def leave_group(group, pid \\ self()) do
    :pg.leave(group, pid)
  end

  @doc """
  Get all members of a process group.
  """
  @spec group_members(atom()) :: [pid()]
  def group_members(group) do
    :pg.get_members(group)
  end

  @doc """
  Broadcast a message to all members of a process group.
  """
  @spec broadcast(atom(), term()) :: :ok
  def broadcast(group, message) do
    group
    |> group_members()
    |> Enum.each(&send(&1, message))
  end

  @doc """
  Get cluster health status.
  """
  @spec health() :: %{
          status: :healthy | :degraded | :unhealthy,
          cluster_size: pos_integer(),
          registry_health: :ok | :error,
          supervisor_health: :ok | :error,
          issues: [String.t()]
        }
  def health do
    issues = []
    cluster_size = length(nodes())

    # Check registry health
    {registry_health, issues} =
      try do
        Horde.Registry.members(PrismaticMcpCluster.Registry)
        {:ok, issues}
      rescue
        e ->
          {:error, ["Registry error: #{inspect(e)}" | issues]}
      end

    # Check supervisor health
    {supervisor_health, issues} =
      try do
        Horde.DynamicSupervisor.members(PrismaticMcpCluster.DynamicSupervisor)
        {supervisor_health, issues}
      rescue
        e ->
          {:error, ["Supervisor error: #{inspect(e)}" | issues]}
      end

    # Determine overall status
    status =
      cond do
        cluster_size == 1 and registry_health == :ok and supervisor_health == :ok -> :healthy
        cluster_size > 1 and registry_health == :ok and supervisor_health == :ok -> :healthy
        length(issues) > 0 -> :unhealthy
        true -> :degraded
      end

    %{
      status: status,
      cluster_size: cluster_size,
      registry_health: registry_health,
      supervisor_health: supervisor_health,
      issues: issues
    }
  end

  @doc """
  Get detailed cluster statistics.
  """
  @spec stats() :: map()
  def stats do
    topology_info = topology()

    distributed_processes =
      try do
        children = Horde.DynamicSupervisor.which_children(PrismaticMcpCluster.DynamicSupervisor)
        length(children)
      rescue
        _ -> 0
      end

    registry_entries =
      try do
        entries = Horde.Registry.select(PrismaticMcpCluster.Registry, [{{:"$1", :"$2", :"$3"}, [], [:"$1"]}])
        length(entries)
      rescue
        _ -> 0
      end

    # Process groups stats
    mcp_servers = length(group_members(:mcp_servers))
    mcp_clients = length(group_members(:mcp_clients))
    tool_executors = length(group_members(:tool_executors))

    Map.merge(topology_info, %{
      distributed_processes: distributed_processes,
      registry_entries: registry_entries,
      process_groups: %{
        mcp_servers: mcp_servers,
        mcp_clients: mcp_clients,
        tool_executors: tool_executors
      },
      node_stats: %{
        memory_usage: :erlang.memory(:total),
        process_count: :erlang.system_info(:process_count),
        port_count: :erlang.system_info(:port_count),
        load_avg: :cpu_sup.avg1() / 256
      }
    })
  end
end