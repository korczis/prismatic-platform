defmodule Prismatic.Safety.Gen20.FederationRegistry do
  @moduledoc """
  Generation 20 Federation Node Registry.

  **GENERATION**: 20 Planetary Consciousness Federation
  **DOCTRINE**: NO MERCY, NO DOUBTS v3.0.0
  **AUTHORITY**: ARCHER SUPREME - Cosmic Clearance
  **PURPOSE**: Registry for discovering and managing federation nodes

  ## Overview

  The Federation Registry provides:
  - Node discovery and registration
  - Heartbeat monitoring
  - Federation topology management
  - Cross-platform node coordination

  ## Usage

      # Start the registry
      {:ok, _pid} = FederationRegistry.start_link()

      # Register a node
      {:ok, _} = Registry.register(FederationRegistry, "node-id", %{platform: :prismatic})

      # Lookup a node
      [{pid, meta}] = Registry.lookup(FederationRegistry, "node-id")

      # List all nodes
      nodes = FederationRegistry.list_nodes()
  """

  use Supervisor
  require Logger

  @registry_name __MODULE__

  @doc """
  Start the Federation Registry supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__.Supervisor)
  end

  @impl true
  def init(_opts) do
    Logger.info("[Gen20.FederationRegistry] Initializing Federation Registry - Generation 20")

    children = [
      {Registry, keys: :unique, name: @registry_name}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Register a federation node.
  """
  @spec register_node(String.t(), map()) :: {:ok, pid()} | {:error, term()}
  def register_node(node_id, metadata) do
    case Registry.register(@registry_name, node_id, metadata) do
      {:ok, _} = result ->
        Logger.info("[Gen20.FederationRegistry] Node registered: #{node_id}")
        result

      {:error, {:already_registered, _}} ->
        Logger.warning("[Gen20.FederationRegistry] Node already registered: #{node_id}")
        {:error, :already_registered}

      error ->
        error
    end
  end

  @doc """
  Unregister a federation node.
  """
  @spec unregister_node(String.t()) :: :ok
  def unregister_node(node_id) do
    Registry.unregister(@registry_name, node_id)
    Logger.info("[Gen20.FederationRegistry] Node unregistered: #{node_id}")
    :ok
  end

  @doc """
  Lookup a node by ID.
  """
  @spec lookup_node(String.t()) :: {:ok, {pid(), map()}} | {:error, :not_found}
  def lookup_node(node_id) do
    case Registry.lookup(@registry_name, node_id) do
      [{pid, metadata}] -> {:ok, {pid, metadata}}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  List all registered nodes.
  """
  @spec list_nodes() :: list({String.t(), pid(), map()})
  def list_nodes do
    Registry.select(@registry_name, [{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}])
  end

  @doc """
  Get count of registered nodes.
  """
  @spec node_count() :: non_neg_integer()
  def node_count do
    Registry.count(@registry_name)
  end

  @doc """
  Update node metadata.
  """
  @spec update_node_metadata(String.t(), map()) :: :ok | {:error, :not_found}
  def update_node_metadata(node_id, new_metadata) do
    case Registry.update_value(@registry_name, node_id, fn _old -> new_metadata end) do
      {_, _} -> :ok
      :error -> {:error, :not_found}
    end
  end

  @doc """
  Get registry name for direct Registry operations.
  """
  @spec registry_name() :: atom()
  def registry_name, do: @registry_name

  @doc """
  Check if registry is running.
  """
  @spec running?() :: boolean()
  def running? do
    case Process.whereis(@registry_name) do
      nil -> false
      _pid -> true
    end
  end

  @doc """
  Get federation status summary.
  """
  @spec get_federation_status() :: map()
  def get_federation_status do
    nodes = list_nodes()

    %{
      generation: 20,
      total_nodes: length(nodes),
      nodes:
        Enum.map(nodes, fn {node_id, _pid, metadata} ->
          %{
            node_id: node_id,
            platform: Map.get(metadata, :platform, :unknown),
            status: Map.get(metadata, :status, :unknown)
          }
        end),
      registry_running: running?(),
      timestamp: DateTime.utc_now()
    }
  end
end
