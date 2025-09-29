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

      iex> defmodule TestAdapter do
      ...>   defstruct [:name]
      ...>   def new(name), do: %__MODULE__{name: name}
      ...> end
      iex> adapter = TestAdapter.new("test")
      iex> PrismaticStorage.Registry.register(:test, adapter)
      :ok
      iex> {:ok, retrieved} = PrismaticStorage.Registry.get_adapter(:test)
      iex> retrieved.name
      "test"
      iex> PrismaticStorage.Registry.list_adapters()
      [:test]

  """

  use GenServer

  @type adapter_name :: atom()
  @type adapter :: term()

  @doc """
  Starts the registry.

  ## Examples

      iex> {:ok, _pid} = PrismaticStorage.Registry.start_link([])
      iex> is_pid(Process.whereis(PrismaticStorage.Registry))
      true

  """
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
    GenServer.call(__MODULE__, {:register, name, adapter})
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
    GenServer.call(__MODULE__, {:get_adapter, name})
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
    GenServer.call(__MODULE__, {:unregister, name})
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
    GenServer.call(__MODULE__, :list_adapters)
  end

  @doc """
  Gets the count of registered adapters.

  ## Examples

      iex> PrismaticStorage.Registry.register(:test1, %{})
      iex> PrismaticStorage.Registry.register(:test2, %{})
      iex> PrismaticStorage.Registry.adapter_count()
      2

  """
  @spec adapter_count() :: non_neg_integer()
  def adapter_count do
    GenServer.call(__MODULE__, :adapter_count)
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    {:ok, %{}}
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
