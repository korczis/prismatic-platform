defmodule PrismaticStorage.DistributedSupervisor do
  @moduledoc """
  Distributed supervisor for managing storage processes across multiple nodes using Horde.

  This module wraps `Horde.DynamicSupervisor` to provide distributed process supervision
  across a cluster of Prismatic Platform nodes. Processes started under this supervisor
  are automatically redistributed when nodes join or leave the cluster.

  ## Features

  - **Distributed Process Management**: Processes are distributed across cluster nodes
  - **Automatic Load Balancing**: New processes are balanced across available nodes
  - **Fault Tolerance**: Processes automatically restart on node failures
  - **CRDT-based Coordination**: Uses delta-CRDTs for consistent state
  - **Multi-Node Support**: Seamlessly works across multiple nodes

  ## Use Cases

  - Storage adapter workers
  - Telemetry collectors
  - Background jobs
  - Rate limiters
  - Circuit breakers

  ## Cluster Configuration

  Requires libcluster to be configured for automatic node discovery:

      # config/config.exs
      config :libcluster,
        topologies: [
          prismatic_cluster: [
            strategy: Cluster.Strategy.Gossip,
            config: [port: 45892]
          ]
        ]

  ## Starting Multiple Nodes

      # Terminal 1
      iex --sname node1 -S mix phx.server

      # Terminal 2
      iex --sname node2 -S mix phx.server

  Processes will be automatically distributed and balanced across nodes.

  ## Examples

      # Start a child process (will be placed on any node in cluster)
      child_spec = {MyWorker, arg: "value"}
      {:ok, pid} = PrismaticStorage.DistributedSupervisor.start_child(child_spec)

      # List all children across the cluster
      children = PrismaticStorage.DistributedSupervisor.which_children()

      # Count total processes across all nodes
      count = PrismaticStorage.DistributedSupervisor.count_children()

  ## Integration with libcluster

  This supervisor automatically integrates with libcluster to:
  - Discover new nodes joining the cluster
  - Update Horde membership when topology changes
  - Rebalance processes when nodes leave/join

  """

  @supervisor_name __MODULE__

  @doc """
  Child spec for starting the distributed supervisor under a supervisor.

  ## Examples

      children = [
        {PrismaticStorage.DistributedSupervisor, [strategy: :one_for_one]}
      ]

  """
  @spec child_spec(term()) :: term()
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: :infinity
    }
  end

  @doc """
  Starts the distributed supervisor.

  This starts a Horde.DynamicSupervisor process that participates in the
  cluster-wide process distribution.

  ## Options

  - `:name` - Supervisor name (default: `#{inspect(@supervisor_name)}`)
  - `:strategy` - Restart strategy (default: `:one_for_one`)
  - `:max_restarts` - Maximum restarts (default: `3`)
  - `:max_seconds` - Time window for max_restarts (default: `5`)

  ## Examples

      {:ok, _pid} = PrismaticStorage.DistributedSupervisor.start_link([])

  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, @supervisor_name)
    strategy = Keyword.get(opts, :strategy, :one_for_one)
    max_restarts = Keyword.get(opts, :max_restarts, 3)
    max_seconds = Keyword.get(opts, :max_seconds, 5)

    Horde.DynamicSupervisor.start_link(
      name: name,
      strategy: strategy,
      max_restarts: max_restarts,
      max_seconds: max_seconds,
      members: :auto,
      distribution_strategy: Horde.UniformQuorumDistribution
    )
  end

  @doc """
  Starts a child process under the distributed supervisor.

  The process will be started on one of the nodes in the cluster, chosen
  automatically based on load balancing.

  ## Examples

      child_spec = {MyWorker, arg: "value"}
      {:ok, pid} = PrismaticStorage.DistributedSupervisor.start_child(child_spec)

  """
  @spec start_child(term()) :: {:ok, pid()} | {:error, term()}
  def start_child(child_spec) do
    try do
      Horde.DynamicSupervisor.start_child(@supervisor_name, child_spec)
    rescue
      ArgumentError -> {:error, :invalid_child_spec}
      error -> {:error, error}
    end
  end

  @doc """
  Terminates a child process.

  ## Examples

      {:ok, pid} = PrismaticStorage.DistributedSupervisor.start_child(child_spec)
      :ok = PrismaticStorage.DistributedSupervisor.terminate_child(pid)

  """
  @spec terminate_child(term()) :: term()
  def terminate_child(pid) when is_pid(pid) do
    case Horde.DynamicSupervisor.terminate_child(@supervisor_name, pid) do
      :ok -> :ok
      {:error, :not_found} -> {:error, :not_found}
      error -> error
    end
  end

  @spec terminate_child(term()) :: term()
  def terminate_child(_invalid) do
    {:error, :invalid_pid}
  end

  @doc """
  Returns all children across the cluster.

  ## Examples

      children = PrismaticStorage.DistributedSupervisor.which_children()
      # => [{:undefined, #PID<0.123.0>, :worker, [MyWorker]}, ...]

  """
  @spec which_children() :: term()
  def which_children do
    Horde.DynamicSupervisor.which_children(@supervisor_name)
  end

  @doc """
  Counts children across all nodes in the cluster.

  ## Examples

      count = PrismaticStorage.DistributedSupervisor.count_children()
      # => %{active: 10, specs: 10, supervisors: 0, workers: 10}

  """
  @spec count_children() :: non_neg_integer()
  def count_children do
    Horde.DynamicSupervisor.count_children(@supervisor_name)
  end

  @doc """
  Returns the cluster members participating in the distributed supervisor.

  ## Examples

      PrismaticStorage.DistributedSupervisor.members()
      # => [{:node1@localhost, #PID<0.123.0>}, {:node2@localhost, #PID<0.456.0>}]

  """
  @spec members() :: term()
  def members do
    Horde.Cluster.members(@supervisor_name)
  end

  @doc """
  Checks the health of the distributed supervisor.

  ## Examples

      PrismaticStorage.DistributedSupervisor.health_check()
      # => %{
      #   status: :healthy,
      #   member_count: 2,
      #   total_children: 10,
      #   local_node: :node1@localhost,
      #   cluster_nodes: [:node1@localhost, :node2@localhost]
      # }

  """
  @spec health_check() :: term()
  def health_check do
    members = members()
    children = count_children()

    %{
      status: if(length(members) > 0, do: :healthy, else: :degraded),
      member_count: length(members),
      total_children: Map.get(children, :active, 0),
      local_node: node(),
      cluster_nodes: Enum.map(members, fn {node, _pid} -> node end)
    }
  end

  @doc """
  Waits for the distributed supervisor to initialize and sync with cluster.

  Useful during application startup to ensure Horde is ready before
  starting dependent processes.

  ## Options

  - `:timeout` - Maximum wait time in milliseconds (default: `5000`)
  - `:min_members` - Minimum cluster members to wait for (default: `1`)

  ## Examples

      :ok = PrismaticStorage.DistributedSupervisor.wait_for_quorum(timeout: 10_000, min_members: 2)

  """
  @spec wait_for_quorum(term()) :: term()
  def wait_for_quorum(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    min_members = Keyword.get(opts, :min_members, 1)

    wait_until = System.monotonic_time(:millisecond) + timeout

    do_wait_for_quorum(min_members, wait_until)
  end

  defp do_wait_for_quorum(min_members, wait_until) do
    current_time = System.monotonic_time(:millisecond)

    if current_time >= wait_until do
      {:error, :timeout}
    else
      case length(members()) do
        count when count >= min_members ->
          :ok

        _count ->
          # Use receive/after instead of Process.sleep to allow message handling
          # and avoid blocking the process scheduler
          ref = make_ref()
          Process.send_after(self(), {__MODULE__, :quorum_check_retry, ref}, 100)

          receive do
            {__MODULE__, :quorum_check_retry, ^ref} ->
              do_wait_for_quorum(min_members, wait_until)
          after
            # Safety timeout slightly longer than delay
            200 -> do_wait_for_quorum(min_members, wait_until)
          end
      end
    end
  end
end
