defmodule PrismaticStorage.Registry do
  @moduledoc """
  Registry for managing storage adapters.

  This module manages the registration and lookup of storage adapters within
  the PrismaticStorage system. It provides a centralized way to access
  configured adapters by name.

  ## Examples

      # Register an adapter
      adapter = PrismaticStorageEts.new()
      PrismaticStorage.Registry.register(:cache, adapter)

      # Get an adapter
      {:ok, adapter} = PrismaticStorage.Registry.get_adapter(:cache)

      # List all adapters
      adapters = PrismaticStorage.Registry.list_adapters()

  ## Doctests

      iex> defmodule TestAdapterDoc do
      ...>   defstruct [:name]
      ...>   def new(name), do: %__MODULE__{name: name}
      ...> end
      iex> adapter = TestAdapterDoc.new("doctest_adapter")
      iex> PrismaticStorage.Registry.register(:doctest_adapter, adapter)
      :ok
      iex> {:ok, retrieved} = PrismaticStorage.Registry.get_adapter(:doctest_adapter)
      iex> retrieved.name
      "doctest_adapter"
      iex> :doctest_adapter in PrismaticStorage.Registry.list_adapters()
      true

  """

  use GenServer

  @type adapter_name :: atom()
  @type adapter :: term()

  @doc """
  Starts the registry.

  Returns `{:ok, pid}` if successful, or `{:error, {:already_started, pid}}`
  if the registry is already running (which is normal in test environments).

  ## Examples

      iex> result = PrismaticStorage.Registry.start_link([])
      iex> match?({:ok, _}, result) or match?({:error, {:already_started, _}}, result)
      true
      iex> is_pid(Process.whereis(PrismaticStorage.Registry))
      true

  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers an adapter with the given name.

  ## Examples

      iex> adapter = %{id: "test_adapter"}
      iex> PrismaticStorage.Registry.register(:test, adapter)
      :ok

  """
  @spec register(adapter_name(), adapter()) :: :ok
  def register(name, adapter) do
    GenServer.call(__MODULE__, {:register, name, adapter}, 30_000)
  end

  @doc """
  Gets an adapter by name.

  ## Examples

      iex> adapter = %{id: "test_adapter"}
      iex> PrismaticStorage.Registry.register(:test, adapter)
      iex> {:ok, retrieved} = PrismaticStorage.Registry.get_adapter(:test)
      iex> retrieved.id
      "test_adapter"

      iex> PrismaticStorage.Registry.get_adapter(:nonexistent)
      {:error, :adapter_not_found}

  """
  @spec get_adapter(adapter_name()) :: {:ok, adapter()} | {:error, :adapter_not_found}
  def get_adapter(name) do
    GenServer.call(__MODULE__, {:get_adapter, name}, 30_000)
  end

  @doc """
  Unregisters an adapter.

  ## Examples

      iex> adapter = %{id: "test_adapter"}
      iex> PrismaticStorage.Registry.register(:test, adapter)
      iex> PrismaticStorage.Registry.unregister(:test)
      :ok
      iex> PrismaticStorage.Registry.get_adapter(:test)
      {:error, :adapter_not_found}

  """
  @spec unregister(adapter_name()) :: :ok
  def unregister(name) do
    GenServer.call(__MODULE__, {:unregister, name}, 30_000)
  end

  @doc """
  Lists all registered adapter names.

  ## Examples

      iex> PrismaticStorage.Registry.register(:test1, %{})
      iex> PrismaticStorage.Registry.register(:test2, %{})
      iex> adapters = PrismaticStorage.Registry.list_adapters()
      iex> :test1 in adapters
      true
      iex> :test2 in adapters
      true

  """
  @spec list_adapters() :: [adapter_name()]
  def list_adapters do
    GenServer.call(__MODULE__, :list_adapters, 30_000)
  end

  @doc """
  Gets the count of registered adapters.

  ## Examples

      iex> initial_count = PrismaticStorage.Registry.adapter_count()
      iex> PrismaticStorage.Registry.register(:count_test1, %{})
      iex> PrismaticStorage.Registry.register(:count_test2, %{})
      iex> PrismaticStorage.Registry.adapter_count() >= initial_count + 2
      true

  """
  @spec adapter_count() :: non_neg_integer()
  def adapter_count do
    GenServer.call(__MODULE__, :adapter_count, 30_000)
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    # State Recovery: Re-register adapters from application configuration on restart
    # This ensures the Registry recovers its state after supervisor restart
    adapters = recover_adapters_from_config()

    # Emit telemetry for state recovery
    :telemetry.execute(
      [:prismatic_storage, :registry, :init],
      %{adapter_count: map_size(adapters)},
      %{recovered: true}
    )

    {:ok, adapters}
  end

  # State Recovery: Load adapter configurations and instantiate them
  defp recover_adapters_from_config do
    case Application.get_env(:prismatic_storage, :adapters, []) do
      [] ->
        # No configured adapters - start with empty registry
        %{}

      adapter_configs ->
        # Re-register each configured adapter
        Enum.reduce(adapter_configs, %{}, fn {name, config}, acc ->
          case instantiate_adapter(name, config) do
            {:ok, adapter} ->
              Map.put(acc, name, adapter)

            {:error, {:repo_not_available, _error}} ->
              # Silently skip repo-dependent adapters during startup
              # They will be registered later when repos are available
              acc

            {:error, reason} ->
              require Logger

              Logger.warning(
                "Failed to recover adapter #{inspect(name)} from config: #{inspect(reason)}"
              )

              acc
          end
        end)
    end
  end

  # Instantiate adapter from configuration tuple {module, opts}
  defp instantiate_adapter(_name, {module, opts}) when is_atom(module) do
    try do
      # Call adapter's new/1 or new/0 function
      adapter =
        if function_exported?(module, :new, 1) do
          apply(module, :new, [opts])
        else
          apply(module, :new, [])
        end

      {:ok, adapter}
    rescue
      error in [KeyError] ->
        # Handle repo not being available yet during startup
        # This is expected during early application startup
        if error.key == :repo do
          {:error, {:repo_not_available, error}}
        else
          {:error, {:instantiation_failed, error}}
        end

      error ->
        {:error, {:instantiation_failed, error}}
    end
  end

  defp instantiate_adapter(_name, invalid_config) do
    {:error, {:invalid_config, invalid_config}}
  end

  @impl true
  def handle_call({:register, name, adapter}, _from, adapters) do
    updated_adapters = Map.put(adapters, name, adapter)
    {:reply, :ok, updated_adapters}
  end

  @impl true
  def handle_call({:get_adapter, name}, _from, adapters) do
    case Map.get(adapters, name) do
      nil -> {:reply, {:error, :adapter_not_found}, adapters}
      adapter -> {:reply, {:ok, adapter}, adapters}
    end
  end

  @impl true
  def handle_call({:unregister, name}, _from, adapters) do
    updated_adapters = Map.delete(adapters, name)
    {:reply, :ok, updated_adapters}
  end

  @impl true
  def handle_call(:list_adapters, _from, adapters) do
    names = Map.keys(adapters)
    {:reply, names, adapters}
  end

  @impl true
  def handle_call(:adapter_count, _from, adapters) do
    count = map_size(adapters)
    {:reply, count, adapters}
  end
end
