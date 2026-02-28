defprotocol PrismaticMycelialNx.Core.Protocols.Affectable do
  @moduledoc """
  Protocol for change detection and affected analysis.

  Implements NX-style affected analysis where changes to inputs
  are tracked and downstream computations are invalidated.

  ## Affected Analysis Algorithm

  1. Mark changed node as affected
  2. Traverse dependency graph (reverse edges)
  3. Mark all reachable nodes as potentially affected
  4. Filter by actual change detection
  5. Return set of affected nodes

  ## Usage

      defimpl PrismaticMycelialNx.Core.Protocols.Affectable, for: MyApp.Config do
        def changed?(old, new), do: old.hash != new.hash
        def version(config), do: config.version
        def affects(config), do: config.dependent_services
      end

  ## Flow Integration

      configs
      |> Flow.from_enumerable()
      |> Flow.filter(&Affectable.changed?(&1.old, &1.new))
      |> Flow.flat_map(&Affectable.affects/1)
  """

  @doc """
  Determines if the entity has changed between versions.

  ## Parameters

  - `old` - Previous version of the entity
  - `new` - Current version of the entity

  ## Returns

  `true` if the entity has changed, `false` otherwise.

  ## Examples

      iex> Affectable.changed?(%Config{v: 1}, %Config{v: 2})
      true
  """
  @spec changed?(t(), t()) :: boolean()
  def changed?(old, new)

  @doc """
  Returns the version identifier for change tracking.

  ## Returns

  Version identifier (integer, hash, or timestamp).

  ## Examples

      iex> Affectable.version(%Config{hash: "abc123"})
      "abc123"
  """
  @spec version(t()) :: term()
  def version(entity)

  @doc """
  Returns the list of entities affected by changes to this entity.

  ## Returns

  List of entity identifiers that depend on this entity.

  ## Examples

      iex> Affectable.affects(%Config{dependent_services: ["api", "worker"]})
      ["api", "worker"]
  """
  @spec affects(t()) :: [term()]
  def affects(entity)
end

# Default implementation for Map
defimpl PrismaticMycelialNx.Core.Protocols.Affectable, for: Map do
  def changed?(old, new) do
    old != new
  end

  def version(entity) do
    Map.get(entity, :version) || Map.get(entity, :hash) ||
      :crypto.hash(:sha256, :erlang.term_to_binary(entity))
  end

  def affects(entity) do
    Map.get(entity, :affects, [])
  end
end
