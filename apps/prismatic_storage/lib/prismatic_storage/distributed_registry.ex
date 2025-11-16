defmodule PrismaticStorage.DistributedRegistry do
  @moduledoc """
  Distributed registry for managing storage adapters across multiple nodes using Horde.

  This module wraps `Horde.Registry` to provide distributed adapter registration
  and lookup across a cluster of Prismatic Platform nodes. It maintains the same
  API as `PrismaticStorage.Registry` but provides cluster-wide adapter visibility.

  ## Features

  - **Distributed Adapter Registry**: Adapters registered on any node are visible to all nodes
  - **Automatic Failover**: If a node goes down, adapters are automatically re-registered
  - **CRDT-based Consistency**: Uses delta-CRDTs for eventually consistent state
  - **Multi-Node Support**: Run multiple `iex -S mix phx.server` instances seamlessly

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

  Nodes will automatically discover each other and share adapter registrations.

  ## Examples

      # Register an adapter (visible across all nodes)
      adapter = PrismaticStorageEts.new()
      PrismaticStorage.DistributedRegistry.register(:cache, adapter)

      # Get an adapter (from any node in the cluster)
      {:ok, adapter} = PrismaticStorage.DistributedRegistry.get_adapter(:cache)

      # List all adapters (across all nodes)
      adapters = PrismaticStorage.DistributedRegistry.list_adapters()

  ## Integration with libcluster

  This registry automatically integrates with libcluster to:
  - Discover new nodes joining the cluster
  - Update Horde membership when topology changes
  - Redistribute adapters when nodes leave/join

  """

  @type adapter_name :: atom()
  @type adapter :: term()

  @registry_name __MODULE__

  @doc """
  Child spec for starting the distributed registry under a supervisor.

  ## Examples

      children = [
        {PrismaticStorage.DistributedRegistry, []}
      ]

  """
  @spec child_spec(term()) :: term()
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: 5000
    }
  end

  @doc """
  Starts the distributed registry.

  This starts a Horde.Registry process that participates in the cluster-wide
  adapter registry.

  ## Options

  - `:name` - Registry name (default: `#{inspect(@registry_name)}`)
  - `:keys` - Key uniqueness (default: `:unique`)

  ## Examples

      {:ok, _pid} = PrismaticStorage.DistributedRegistry.start_link([])

  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, @registry_name)
    keys = Keyword.get(opts, :keys, :unique)

    Horde.Registry.start_link(
      name: name,
      keys: keys,
      members: :auto
    )
  end

  @doc """
  Registers an adapter with the given name.

  The adapter will be visible across all nodes in the cluster.

  ## Examples

      adapter = %{id: "test_adapter"}
      PrismaticStorage.DistributedRegistry.register(:test, adapter)
      :ok

  """
  @spec register(adapter_name(), adapter()) :: {:ok, pid()} | {:error, term()}
  def register(name, adapter) do
    # Register the adapter value directly with Horde.Registry
    # We use the calling process as the owner
    case Horde.Registry.register(@registry_name, name, adapter) do
      {:ok, _pid} = result -> result
      {:error, {:already_registered, _pid}} -> {:error, :already_registered}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Gets an adapter by name from anywhere in the cluster.

  ## Examples

      adapter = %{id: "test_adapter"}
      PrismaticStorage.DistributedRegistry.register(:test, adapter)
      {:ok, retrieved} = PrismaticStorage.DistributedRegistry.get_adapter(:test)
      retrieved.id
      "test_adapter"

      PrismaticStorage.DistributedRegistry.get_adapter(:nonexistent)
      {:error, :adapter_not_found}

  """
  @spec get_adapter(adapter_name()) :: {:ok, adapter()} | {:error, :adapter_not_found}
  def get_adapter(name) do
    case Horde.Registry.lookup(@registry_name, name) do
      [{_pid, adapter}] -> {:ok, adapter}
      [] -> {:error, :adapter_not_found}
    end
  end

  @doc """
  Unregisters an adapter.

  ## Examples

      adapter = %{id: "test_adapter"}
      PrismaticStorage.DistributedRegistry.register(:test, adapter)
      PrismaticStorage.DistributedRegistry.unregister(:test)
      :ok

      PrismaticStorage.DistributedRegistry.get_adapter(:test)
      {:error, :adapter_not_found}

  """
  @spec unregister(adapter_name()) :: :ok | {:error, :adapter_not_found}
  def unregister(name) do
    # Check if the adapter exists before unregistering
    case get_adapter(name) do
      {:ok, _adapter} ->
        Horde.Registry.unregister(@registry_name, name)
        :ok

      {:error, :adapter_not_found} ->
        {:error, :adapter_not_found}
    end
  end

  @doc """
  Lists all registered adapter names across the cluster.

  ## Examples

      PrismaticStorage.DistributedRegistry.register(:cache, %{})
      PrismaticStorage.DistributedRegistry.register(:database, %{})
      adapters = PrismaticStorage.DistributedRegistry.list_adapters()
      # => [:cache, :database]

  """
  @spec list_adapters() :: [adapter_name()]
  def list_adapters do
    @registry_name
    |> Horde.Registry.select([{{:"$1", :_, :_}, [], [:"$1"]}])
    |> Enum.uniq()
  end

  @doc """
  Counts the total number of registered adapters across the cluster.

  ## Examples

      PrismaticStorage.DistributedRegistry.count_adapters()
      # => 3

  """
  @spec count_adapters() :: non_neg_integer()
  def count_adapters do
    @registry_name
    |> Horde.Registry.select([{{:"$1", :_, :_}, [], [true]}])
    |> length()
  end

  @doc """
  Returns the cluster members participating in the distributed registry.

  ## Examples

      PrismaticStorage.DistributedRegistry.members()
      # => [{:node1@localhost, #PID<0.123.0>}, {:node2@localhost, #PID<0.456.0>}]

  """
  @spec members() :: term()
  def members do
    Horde.Cluster.members(@registry_name)
  end

  @doc """
  Checks the health of the distributed registry.

  ## Examples

      PrismaticStorage.DistributedRegistry.health_check()
      # => %{
      #   status: :healthy,
      #   member_count: 2,
      #   adapter_count: 5,
      #   local_node: :node1@localhost,
      #   cluster_nodes: [:node1@localhost, :node2@localhost]
      # }

  """
  @spec health_check() :: term()
  def health_check do
    members = members()
    adapter_count = count_adapters()

    %{
      status: if(length(members) > 0, do: :healthy, else: :degraded),
      member_count: length(members),
      adapter_count: adapter_count,
      local_node: node(),
      cluster_nodes: Enum.map(members, fn {node, _pid} -> node end)
    }
  end
end
