defmodule PrismaticMycelialNx.Meta.Introspection.Registry do
  @moduledoc """
  Component registry for runtime introspection.

  Maintains a registry of all Mycelial NX components including
  stages, caches, graphs, and propagators for runtime discovery
  and management.

  ## Features

  - **Auto-registration**: Components register on startup
  - **Discovery**: Find components by type, capability, or metadata
  - **Health Monitoring**: Track component health status
  - **Metrics**: Aggregate component metrics

  ## Usage

      # Start the registry
      {:ok, _pid} = Registry.start_link(name: :mycelial_registry)

      # Register a component
      :ok = Registry.register(:mycelial_registry, :stage, MyStage, %{domain: :osint})

      # Discover components
      stages = Registry.lookup_by_type(:mycelial_registry, :stage)

      # Get all components
      all = Registry.list(:mycelial_registry)

  ## Component Types

  - `:stage` - Flow/Broadway stages
  - `:cache` - Cache stores
  - `:graph` - DAG instances
  - `:propagator` - Signal propagators
  - `:orchestrator` - Task orchestrators

  ## Telemetry

  Emits events:
  - `[:mycelial_nx, :registry, :register]`
  - `[:mycelial_nx, :registry, :unregister]`
  - `[:mycelial_nx, :registry, :lookup]`
  """

  use GenServer

  require Logger

  @type component_type :: :stage | :cache | :graph | :propagator | :orchestrator | atom()
  @type component_id :: term()
  @type component_meta :: map()
  @type registry_name :: atom() | pid()

  defstruct components: %{},
            by_type: %{},
            by_capability: %{}

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the registry.

  ## Options

  - `:name` - Registry name (default: __MODULE__)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Registers a component.

  ## Parameters

  - `registry` - Registry name or pid
  - `type` - Component type
  - `id` - Unique component identifier
  - `metadata` - Component metadata

  ## Returns

  `:ok`

  ## Examples

      :ok = Registry.register(:my_registry, :stage, MyStage, %{domain: :osint})
  """
  @spec register(registry_name(), component_type(), component_id(), component_meta()) :: :ok
  def register(registry \\ __MODULE__, type, id, metadata \\ %{}) do
    GenServer.call(registry, {:register, type, id, metadata}, 5_000)
  end

  @doc """
  Unregisters a component.

  ## Parameters

  - `registry` - Registry name or pid
  - `id` - Component identifier

  ## Returns

  `:ok`
  """
  @spec unregister(registry_name(), component_id()) :: :ok
  def unregister(registry \\ __MODULE__, id) do
    GenServer.call(registry, {:unregister, id}, 5_000)
  end

  @doc """
  Looks up a component by ID.

  ## Returns

  - `{:ok, component}` if found
  - `{:error, :not_found}` if not found
  """
  @spec lookup(registry_name(), component_id()) :: {:ok, map()} | {:error, :not_found}
  def lookup(registry \\ __MODULE__, id) do
    GenServer.call(registry, {:lookup, id}, 5_000)
  end

  @doc """
  Lists components by type.

  ## Returns

  List of component entries.
  """
  @spec lookup_by_type(registry_name(), component_type()) :: [map()]
  def lookup_by_type(registry \\ __MODULE__, type) do
    GenServer.call(registry, {:lookup_by_type, type}, 5_000)
  end

  @doc """
  Lists components by capability.

  ## Returns

  List of component entries with the capability.
  """
  @spec lookup_by_capability(registry_name(), atom()) :: [map()]
  def lookup_by_capability(registry \\ __MODULE__, capability) do
    GenServer.call(registry, {:lookup_by_capability, capability}, 5_000)
  end

  @doc """
  Lists all registered components.

  ## Returns

  List of all component entries.
  """
  @spec list(registry_name()) :: [map()]
  def list(registry \\ __MODULE__) do
    GenServer.call(registry, :list, 5_000)
  end

  @doc """
  Returns registry statistics.

  ## Returns

  Map with registry stats.
  """
  @spec stats(registry_name()) :: map()
  def stats(registry \\ __MODULE__) do
    GenServer.call(registry, :stats, 5_000)
  end

  @doc """
  Updates component metadata.

  ## Parameters

  - `registry` - Registry name or pid
  - `id` - Component identifier
  - `updates` - Map of metadata updates

  ## Returns

  - `:ok` on success
  - `{:error, :not_found}` if component doesn't exist
  """
  @spec update_metadata(registry_name(), component_id(), map()) :: :ok | {:error, :not_found}
  def update_metadata(registry \\ __MODULE__, id, updates) do
    GenServer.call(registry, {:update_metadata, id, updates}, 5_000)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      components: %{},
      by_type: %{},
      by_capability: %{}
    }

    Logger.info("[Registry] Started component registry")
    {:ok, state}
  end

  @impl true
  def handle_call({:register, type, id, metadata}, _from, state) do
    component = %{
      id: id,
      type: type,
      metadata: metadata,
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      capabilities: Map.get(metadata, :capabilities, [])
    }

    # Update main index
    components = Map.put(state.components, id, component)

    # Update type index
    type_list = Map.get(state.by_type, type, [])
    by_type = Map.put(state.by_type, type, [id | type_list])

    # Update capability index
    by_capability =
      Enum.reduce(component.capabilities, state.by_capability, fn cap, acc ->
        cap_list = Map.get(acc, cap, [])
        Map.put(acc, cap, [id | cap_list])
      end)

    new_state = %{state | components: components, by_type: by_type, by_capability: by_capability}

    emit_telemetry(:register, %{type: type, id: id})
    Logger.debug("[Registry] Registered #{type}: #{inspect(id)}")

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:unregister, id}, _from, state) do
    case Map.get(state.components, id) do
      nil ->
        {:reply, :ok, state}

      component ->
        # Remove from main index
        components = Map.delete(state.components, id)

        # Remove from type index
        type_list = Map.get(state.by_type, component.type, [])
        by_type = Map.put(state.by_type, component.type, List.delete(type_list, id))

        # Remove from capability index
        by_capability =
          Enum.reduce(component.capabilities, state.by_capability, fn cap, acc ->
            cap_list = Map.get(acc, cap, [])
            Map.put(acc, cap, List.delete(cap_list, id))
          end)

        new_state = %{state | components: components, by_type: by_type, by_capability: by_capability}

        emit_telemetry(:unregister, %{type: component.type, id: id})
        Logger.debug("[Registry] Unregistered #{component.type}: #{inspect(id)}")

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:lookup, id}, _from, state) do
    result =
      case Map.get(state.components, id) do
        nil -> {:error, :not_found}
        component -> {:ok, component}
      end

    emit_telemetry(:lookup, %{id: id, found: match?({:ok, _}, result)})
    {:reply, result, state}
  end

  @impl true
  def handle_call({:lookup_by_type, type}, _from, state) do
    ids = Map.get(state.by_type, type, [])

    components =
      ids
      |> Enum.map(&Map.get(state.components, &1))
      |> Enum.reject(&is_nil/1)

    {:reply, components, state}
  end

  @impl true
  def handle_call({:lookup_by_capability, capability}, _from, state) do
    ids = Map.get(state.by_capability, capability, [])

    components =
      ids
      |> Enum.map(&Map.get(state.components, &1))
      |> Enum.reject(&is_nil/1)

    {:reply, components, state}
  end

  @impl true
  def handle_call(:list, _from, state) do
    components = Map.values(state.components)
    {:reply, components, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      total_components: map_size(state.components),
      by_type:
        state.by_type
        |> Enum.map(fn {type, ids} -> {type, length(ids)} end)
        |> Map.new(),
      by_capability:
        state.by_capability
        |> Enum.map(fn {cap, ids} -> {cap, length(ids)} end)
        |> Map.new()
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:update_metadata, id, updates}, _from, state) do
    case Map.get(state.components, id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      component ->
        updated = %{component | metadata: Map.merge(component.metadata, updates)}
        components = Map.put(state.components, id, updated)
        {:reply, :ok, %{state | components: components}}
    end
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_mycelial_nx, :registry, event],
      %{timestamp: System.monotonic_time(:microsecond)},
      metadata
    )
  end
end
