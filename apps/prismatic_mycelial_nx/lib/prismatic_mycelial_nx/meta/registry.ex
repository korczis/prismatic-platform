defmodule PrismaticMycelialNx.Meta.Registry do
  @moduledoc """
  Component Registry for PrismaticMycelialNx.

  Manages registration and discovery of mycelial components.
  This is a minimal stub for test execution.
  """
  use GenServer

  # Client API

  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  def register(component_id, metadata) do
    GenServer.call(__MODULE__, {:register, component_id, metadata}, 5_000)
  end

  def lookup(component_id) do
    GenServer.call(__MODULE__, {:lookup, component_id}, 5_000)
  end

  def list_all do
    GenServer.call(__MODULE__, :list_all, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    {:ok, %{components: %{}}}
  end

  @impl true
  def handle_call({:register, component_id, metadata}, _from, state) do
    new_components = Map.put(state.components, component_id, metadata)
    {:reply, :ok, %{state | components: new_components}}
  end

  @impl true
  def handle_call({:lookup, component_id}, _from, state) do
    result = Map.get(state.components, component_id)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:list_all, _from, state) do
    {:reply, Map.keys(state.components), state}
  end
end
