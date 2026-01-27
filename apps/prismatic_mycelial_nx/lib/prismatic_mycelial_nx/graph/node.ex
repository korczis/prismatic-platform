defmodule PrismaticMycelialNx.Graph.Node do
  @moduledoc """
  Graph node structure for the DAG.

  Represents a computation unit with dependencies, metadata,
  and optional computation function.

  ## Fields

  - `:id` - Unique identifier (required)
  - `:dependencies` - List of dependency node IDs
  - `:metadata` - Arbitrary metadata map
  - `:compute_fn` - Optional computation function
  - `:status` - Node status (`:pending`, `:running`, `:completed`, `:failed`)

  ## Protocol Implementations

  Implements:
  - `PrismaticMycelialNx.Core.Protocols.Graphable`
  - `PrismaticMycelialNx.Core.Protocols.Cacheable`

  ## Examples

      node = %Node{
        id: "task-123",
        dependencies: ["task-100", "task-101"],
        metadata: %{priority: :high, domain: :osint},
        compute_fn: &MyModule.process/1
      }

  ## Flow Integration

      nodes
      |> Flow.from_enumerable()
      |> Flow.partition(key: fn n -> n.id end)
      |> Flow.map(&Node.execute/1)
  """

  @enforce_keys [:id]
  defstruct [
    :id,
    :compute_fn,
    dependencies: [],
    metadata: %{},
    status: :pending,
    result: nil,
    error: nil,
    started_at: nil,
    completed_at: nil
  ]

  @type node_id :: term()
  @type status :: :pending | :running | :completed | :failed | :skipped

  @type t :: %__MODULE__{
          id: node_id(),
          dependencies: [node_id()],
          metadata: map(),
          compute_fn: (map() -> term()) | nil,
          status: status(),
          result: term() | nil,
          error: term() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil
        }

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Creates a new node.

  ## Parameters

  - `id` - Unique node identifier
  - `opts` - Options:
    - `:deps` or `:dependencies` - Dependency node IDs
    - `:metadata` - Node metadata
    - `:compute_fn` - Computation function

  ## Examples

      iex> Node.new("task-1")
      %Node{id: "task-1", dependencies: []}

      iex> Node.new("task-2", deps: ["task-1"], metadata: %{priority: :high})
      %Node{id: "task-2", dependencies: ["task-1"], metadata: %{priority: :high}}
  """
  @spec new(node_id(), keyword()) :: t()
  def new(id, opts \\ []) do
    %__MODULE__{
      id: id,
      dependencies: Keyword.get(opts, :deps) || Keyword.get(opts, :dependencies, []),
      metadata: Keyword.get(opts, :metadata, %{}),
      compute_fn: Keyword.get(opts, :compute_fn)
    }
  end

  # ============================================================================
  # Node Operations
  # ============================================================================

  @doc """
  Executes the node's computation.

  ## Parameters

  - `node` - The node to execute
  - `inputs` - Map of dependency_id => result

  ## Returns

  - `{:ok, updated_node}` - With result populated
  - `{:error, updated_node}` - With error populated

  ## Examples

      iex> node = Node.new("calc", compute_fn: fn inputs -> inputs.a + inputs.b end)
      iex> {:ok, result_node} = Node.execute(node, %{a: 1, b: 2})
      iex> result_node.result
      3
  """
  @spec execute(t(), map()) :: {:ok, t()} | {:error, t()}
  def execute(%__MODULE__{compute_fn: nil} = node, _inputs) do
    # No computation function - mark as completed with nil result
    updated = %{node |
      status: :completed,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, updated}
  end

  def execute(%__MODULE__{compute_fn: func} = node, inputs) when is_function(func) do
    started_node = %{node |
      status: :running,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    try do
      result = func.(inputs)

      completed_node = %{started_node |
        status: :completed,
        result: result,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, completed_node}
    rescue
      e ->
        failed_node = %{started_node |
          status: :failed,
          error: Exception.message(e),
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:error, failed_node}
    end
  end

  @doc """
  Marks node as skipped (dependency failed).
  """
  @spec skip(t(), term()) :: t()
  def skip(node, reason \\ :dependency_failed) do
    %{node |
      status: :skipped,
      error: reason,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Resets node to pending state.
  """
  @spec reset(t()) :: t()
  def reset(node) do
    %{node |
      status: :pending,
      result: nil,
      error: nil,
      started_at: nil,
      completed_at: nil
    }
  end

  @doc """
  Checks if node is ready to execute (all deps satisfied).
  """
  @spec ready?(t(), MapSet.t()) :: boolean()
  def ready?(node, completed_nodes) do
    node.status == :pending &&
      Enum.all?(node.dependencies, &MapSet.member?(completed_nodes, &1))
  end

  @doc """
  Returns execution duration in milliseconds.
  """
  @spec duration_ms(t()) :: non_neg_integer() | nil
  def duration_ms(%__MODULE__{started_at: nil}), do: nil
  def duration_ms(%__MODULE__{completed_at: nil}), do: nil

  def duration_ms(%__MODULE__{started_at: started, completed_at: completed}) do
    DateTime.diff(completed, started, :millisecond)
  end

  @doc """
  Updates node metadata.
  """
  @spec put_metadata(t(), atom(), term()) :: t()
  def put_metadata(node, key, value) do
    %{node | metadata: Map.put(node.metadata, key, value)}
  end

  @doc """
  Gets node metadata value.
  """
  @spec get_metadata(t(), atom(), term()) :: term()
  def get_metadata(node, key, default \\ nil) do
    Map.get(node.metadata, key, default)
  end
end

# Protocol implementations
defimpl PrismaticMycelialNx.Core.Protocols.Graphable, for: PrismaticMycelialNx.Graph.Node do
  alias PrismaticMycelialNx.Graph.Node

  def id(%Node{id: id}), do: id
  def dependencies(%Node{dependencies: deps}), do: deps
  def metadata(%Node{metadata: meta}), do: meta
end

defimpl PrismaticMycelialNx.Core.Protocols.Cacheable, for: PrismaticMycelialNx.Graph.Node do
  alias PrismaticMycelialNx.Graph.Node

  def cache_key(%Node{id: id, dependencies: deps, metadata: meta}) do
    data = {id, Enum.sort(deps), meta}
    :crypto.hash(:sha256, :erlang.term_to_binary(data))
  end

  def ttl(%Node{metadata: meta}) do
    Map.get(meta, :cache_ttl) || :timer.minutes(30)
  end

  def cacheable?(%Node{compute_fn: nil}), do: false
  def cacheable?(%Node{metadata: meta}) do
    Map.get(meta, :cacheable, true)
  end

  def invalidation_deps(%Node{dependencies: deps}), do: deps
end

defimpl Inspect, for: PrismaticMycelialNx.Graph.Node do
  import Inspect.Algebra

  def inspect(node, opts) do
    deps_count = length(node.dependencies)

    concat([
      "#Node<",
      to_doc(node.id, opts),
      ", deps: #{deps_count}",
      ", status: #{node.status}",
      ">"
    ])
  end
end
