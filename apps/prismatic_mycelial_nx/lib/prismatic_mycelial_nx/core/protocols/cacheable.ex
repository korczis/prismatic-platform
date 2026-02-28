defprotocol PrismaticMycelialNx.Core.Protocols.Cacheable do
  @moduledoc """
  Protocol for entities that support content-based caching.

  Implements NX-style computational caching where identical inputs
  produce identical cache keys, enabling memoization of expensive
  computations.

  ## Cache Key Generation

  Cache keys are derived from:
  1. Content hash of the entity (deterministic)
  2. Dependencies' cache keys (for invalidation chains)
  3. Version/schema information (for compatibility)

  ## TTL and Invalidation

  Implementations can specify:
  - TTL (time-to-live) for automatic expiration
  - Invalidation triggers from dependencies
  - Cache priority/importance for eviction

  ## Implementation Example

      defimpl PrismaticMycelialNx.Core.Protocols.Cacheable, for: MyApp.Computation do
        def cache_key(comp) do
          :crypto.hash(:sha256, :erlang.term_to_binary({comp.input, comp.params}))
        end

        def ttl(comp), do: comp.cache_ttl || :timer.minutes(30)
        def cacheable?(comp), do: comp.deterministic?
        def invalidation_deps(comp), do: comp.input_ids
      end

  ## Flow/Broadway Integration

  Cacheable entities work with cached Flow operators:

      computations
      |> Flow.from_enumerable()
      |> PrismaticMycelialNx.Flow.Stage.map_with_cache(fn comp ->
           if Cacheable.cacheable?(comp), do: execute(comp), else: comp
         end)

  ## Property Tests

  All implementations should satisfy:
  - `cache_key/1` is deterministic (same input = same key)
  - `ttl/1` returns positive integer or `:infinity`
  - `cacheable?/1` returns boolean consistently
  - `invalidation_deps/1` returns list of valid IDs

  ## Benchmarks

  Target performance:
  - `cache_key/1`: < 100us for typical entities
  - `ttl/1`: < 1us (simple field access)
  - `cacheable?/1`: < 1us
  - `invalidation_deps/1`: < 10us
  """

  @doc """
  Generates the cache key for this entity.

  The cache key must be deterministic - identical entities must
  produce identical keys. Keys should be collision-resistant.

  ## Returns

  Binary cache key. Typically:
  - SHA-256 hash (32 bytes)
  - BLAKE2b hash (variable)
  - XXHash (8 bytes, faster but less collision-resistant)

  ## Examples

      iex> Cacheable.cache_key(%Computation{input: [1, 2, 3]})
      <<123, 45, 67, 89, ...>>  # 32-byte SHA-256 hash

      iex> key1 = Cacheable.cache_key(%Query{sql: "SELECT *"})
      iex> key2 = Cacheable.cache_key(%Query{sql: "SELECT *"})
      iex> key1 == key2
      true

  ## Implementation Guidelines

  Include in hash:
  - All input data affecting output
  - Version/schema for compatibility
  - Any configuration affecting computation

  Exclude from hash:
  - Timestamps (unless semantically relevant)
  - Process IDs, pids
  - Random values

  ## Performance

  - Time complexity: O(n) where n = entity size
  - Use incremental hashing for large entities
  - Consider caching the hash itself
  """
  @spec cache_key(t()) :: binary()
  def cache_key(entity)

  @doc """
  Returns the TTL (time-to-live) for cached entries.

  TTL determines how long the cached value remains valid.
  After TTL expires, the entry may be evicted or recomputed.

  ## Returns

  - Non-negative integer: TTL in milliseconds
  - `:infinity`: Never expires (permanent cache)

  ## Examples

      iex> Cacheable.ttl(%Computation{})
      1800000  # 30 minutes

      iex> Cacheable.ttl(%ImmutableData{})
      :infinity

      iex> Cacheable.ttl(%VolatileData{})
      10000  # 10 seconds

  ## TTL Guidelines

  - Short TTL (< 1 min): Frequently changing data
  - Medium TTL (1-30 min): Computation results
  - Long TTL (> 30 min): Rarely changing data
  - Infinity: Immutable data, pure functions

  ## Performance

  - Time complexity: O(1)
  - Should be simple field access or constant
  """
  @spec ttl(t()) :: non_neg_integer() | :infinity
  def ttl(entity)

  @doc """
  Determines if this entity should be cached.

  Non-deterministic or side-effecting computations should
  return `false` to prevent incorrect caching.

  ## Returns

  Boolean indicating cacheability:
  - `true`: Safe to cache, deterministic
  - `false`: Should not cache

  ## Examples

      iex> Cacheable.cacheable?(%PureComputation{})
      true

      iex> Cacheable.cacheable?(%RandomSampler{})
      false

      iex> Cacheable.cacheable?(%ExternalAPICall{})
      false  # Side effects

  ## When to Return False

  - Random number generation
  - Current time/date
  - External API calls (may change)
  - File system operations
  - Database writes
  - Any non-deterministic operation

  ## Performance

  - Time complexity: O(1)
  - Should be simple boolean check
  """
  @spec cacheable?(t()) :: boolean()
  def cacheable?(entity)

  @doc """
  Returns dependency IDs that trigger cache invalidation.

  When any dependency is invalidated, this entity's cache
  entry should also be invalidated (cascading invalidation).

  ## Returns

  List of dependency identifiers:
  - Empty list: No dependencies (independent)
  - List of IDs: Invalidate when any changes

  ## Examples

      iex> Cacheable.invalidation_deps(%Computation{inputs: ["a", "b"]})
      ["a", "b"]

      iex> Cacheable.invalidation_deps(%Aggregation{sources: sources})
      Enum.map(sources, & &1.id)

      iex> Cacheable.invalidation_deps(%Independent{})
      []

  ## Invalidation Strategy

  - Direct dependencies only (not transitive)
  - Transitive invalidation handled by graph traversal
  - Over-invalidation is safe, under-invalidation is not

  ## Performance

  - Time complexity: O(d) where d = number of deps
  - May be computed or stored
  """
  @spec invalidation_deps(t()) :: [term()]
  def invalidation_deps(entity)
end

# Default implementation for Maps
defimpl PrismaticMycelialNx.Core.Protocols.Cacheable, for: Map do
  @doc """
  Map implementation - hash entire map, default TTL.
  """
  def cache_key(map) do
    :crypto.hash(:sha256, :erlang.term_to_binary(map))
  end

  def ttl(map) do
    Map.get(map, :ttl) || Map.get(map, :cache_ttl) || :timer.minutes(30)
  end

  def cacheable?(map) do
    Map.get(map, :cacheable, true)
  end

  def invalidation_deps(map) do
    Map.get(map, :invalidation_deps) ||
      Map.get(map, :dependencies) ||
      []
  end
end

# Implementation for tuples (common for function inputs)
defimpl PrismaticMycelialNx.Core.Protocols.Cacheable, for: Tuple do
  def cache_key(tuple) do
    :crypto.hash(:sha256, :erlang.term_to_binary(tuple))
  end

  def ttl(_tuple), do: :timer.minutes(30)

  def cacheable?(_tuple), do: true

  def invalidation_deps(_tuple), do: []
end
