defprotocol PrismaticMycelialNx.Core.Protocols.Graphable do
  @moduledoc """
  Protocol for entities that can be represented as graph nodes.

  Enables any data structure to participate in the dependency graph system
  by providing node identity, dependency declarations, and metadata.

  ## Implementation Requirements

  Implementations must provide:
  - Unique node identity via `id/1`
  - Dependency list via `dependencies/1`
  - Metadata via `metadata/1`

  ## Examples

      defimpl PrismaticMycelialNx.Core.Protocols.Graphable, for: MyApp.Task do
        def id(task), do: task.id
        def dependencies(task), do: task.depends_on || []
        def metadata(task), do: %{priority: task.priority, domain: task.domain}
      end

  ## Flow/Broadway Integration

  Graphable entities can be processed in pipelines:

      tasks
      |> Flow.from_enumerable()
      |> Flow.map(&Graphable.id/1)
      |> Flow.partition(key: fn t -> length(Graphable.dependencies(t)) end)

  ## Property Tests

  All implementations should satisfy:
  - `id/1` returns a unique, deterministic value
  - `dependencies/1` returns a list (may be empty)
  - `metadata/1` returns a map

  ## Benchmarks

  Target performance:
  - `id/1`: < 1us
  - `dependencies/1`: < 10us for up to 100 deps
  - `metadata/1`: < 5us
  """

  @doc """
  Returns the unique identifier for this graph node.

  The identifier must be unique within the graph and deterministic -
  the same entity must always return the same ID.

  ## Returns

  A term that uniquely identifies this node. Typically:
  - String: `"task-123"`
  - Atom: `:my_node`
  - UUID: `"550e8400-e29b-41d4-a716-446655440000"`

  ## Examples

      iex> Graphable.id(%Task{id: "task-123"})
      "task-123"

      iex> Graphable.id(%Computation{uuid: uuid})
      "550e8400-e29b-41d4-a716-446655440000"

  ## Performance

  - Time complexity: O(1)
  - Should be a simple field access or constant-time computation
  """
  @spec id(t()) :: term()
  def id(entity)

  @doc """
  Returns the list of dependency identifiers.

  Dependencies are other nodes that must be processed before this node.
  The order of dependencies is not significant.

  ## Returns

  List of node identifiers this entity depends on.
  Returns empty list `[]` for nodes with no dependencies.

  ## Examples

      iex> Graphable.dependencies(%Task{depends_on: ["task-1", "task-2"]})
      ["task-1", "task-2"]

      iex> Graphable.dependencies(%RootNode{})
      []

  ## Constraints

  - All dependency IDs must reference valid nodes
  - Circular dependencies will cause graph validation to fail
  - Duplicate dependencies are allowed but deduplicated

  ## Performance

  - Time complexity: O(d) where d = number of dependencies
  - Should be a simple field access
  """
  @spec dependencies(t()) :: [term()]
  def dependencies(entity)

  @doc """
  Returns metadata associated with this graph node.

  Metadata can include any additional information needed for
  processing, scheduling, or analysis.

  ## Returns

  Map of metadata key-value pairs. Common keys:
  - `:priority` - Processing priority (`:low`, `:normal`, `:high`, `:critical`)
  - `:domain` - Domain classification (`:osint`, `:nabla`, etc.)
  - `:created_at` - Creation timestamp
  - `:tags` - List of string tags
  - `:compute_fn` - Optional computation function

  ## Examples

      iex> Graphable.metadata(%Task{priority: :high, domain: :osint})
      %{priority: :high, domain: :osint, created_at: ~U[2026-01-26 10:00:00Z]}

      iex> Graphable.metadata(%SimpleNode{})
      %{}

  ## Performance

  - Time complexity: O(m) where m = number of metadata fields
  - May involve computation for derived metadata
  """
  @spec metadata(t()) :: map()
  def metadata(entity)
end

# Default implementations for common types
defimpl PrismaticMycelialNx.Core.Protocols.Graphable, for: Map do
  @doc """
  Map implementation - uses `:id`, `:dependencies`, `:metadata` keys.
  """
  def id(map), do: Map.get(map, :id) || Map.get(map, "id")

  def dependencies(map) do
    Map.get(map, :dependencies) || Map.get(map, "dependencies") || []
  end

  def metadata(map) do
    Map.get(map, :metadata) || Map.get(map, "metadata") || %{}
  end
end
