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

  @doc """
  Registers a batch of tools at once.
  """
  @spec register_tool_batch(t(), [tool()]) :: t()
  def register_tool_batch(registry, tools) do
    Enum.reduce(tools, registry, fn tool, acc -> register_tool(acc, tool) end)
  end

  @doc """
  Returns every tool whose `:taxonomy_category` field matches `category`.
  """
  @spec get_tools_by_category(t(), atom()) :: [tool()]
  def get_tools_by_category(registry, category) do
    registry.tools
    |> Map.values()
    |> Enum.filter(fn tool -> Map.get(tool, :taxonomy_category) == category end)
  end

  @doc """
  Returns a taxonomy summary with per-category counts.
  """
  @spec get_taxonomy_summary(t()) :: map()
  def get_taxonomy_summary(registry) do
    categories = [:observe, :search, :memory, :act, :verify, :operate, :reason]

    category_counts =
      Map.new(categories, fn cat -> {cat, length(get_tools_by_category(registry, cat))} end)

    %{
      total_tools: registry.count,
      taxonomy_categories: category_counts
    }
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
