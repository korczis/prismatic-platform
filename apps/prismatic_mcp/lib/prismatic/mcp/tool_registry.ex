defmodule Prismatic.MCP.ToolRegistry do
  @moduledoc """
  Registry for MCP tools.

  Manages tool registration, lookup, and metadata.
  """

  use GenServer
  require Logger

  @type tool :: %{
          name: String.t(),
          description: String.t(),
          inputSchema: map(),
          handler: function() | nil
        }

  @type t :: %{
          tools: %{String.t() => tool()},
          count: non_neg_integer()
        }

  # Client API

  @doc """
  Creates a new tool registry.
  """
  @spec new() :: t()
  def new do
    %{tools: %{}, count: 0}
  end

  @doc """
  Starts the tool registry GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers a tool in the registry.
  """
  @spec register_tool(t(), tool()) :: t()
  def register_tool(registry, tool) do
    %{
      registry
      | tools: Map.put(registry.tools, tool.name, tool),
        count: registry.count + 1
    }
  end

  @doc """
  Gets a tool by name.
  """
  @spec get_tool(t(), String.t()) :: {:ok, tool()} | {:error, :not_found}
  def get_tool(registry, name) do
    case Map.fetch(registry.tools, name) do
      {:ok, tool} -> {:ok, tool}
      :error -> {:error, :not_found}
    end
  end

  @doc """
  Lists all registered tools.
  """
  @spec list_tools(t()) :: [tool()]
  def list_tools(registry) do
    Map.values(registry.tools)
  end

  @doc """
  Returns the count of registered tools.
  """
  @spec count(t()) :: non_neg_integer()
  def count(registry) do
    registry.count
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    {:ok, new()}
  end

  @impl true
  def handle_call({:register, tool}, _from, state) do
    new_state = register_tool(state, tool)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:get, name}, _from, state) do
    {:reply, get_tool(state, name), state}
  end

  @impl true
  def handle_call(:list, _from, state) do
    {:reply, list_tools(state), state}
  end

  @impl true
  def handle_call(:count, _from, state) do
    {:reply, count(state), state}
  end
end
