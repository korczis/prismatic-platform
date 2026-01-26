defprotocol PrismaticMycelialNx.Core.Protocols.Hashable do
  @moduledoc """
  Protocol for content-based hashing.

  Provides deterministic hash generation for arbitrary entities,
  enabling content-based caching and change detection.

  ## Hash Algorithms

  - **SHA-256**: Default, cryptographically secure (32 bytes)
  - **BLAKE2b**: Faster alternative (variable size)
  - **XXHash**: Fastest, good for non-crypto uses

  ## Usage

      defimpl PrismaticMycelialNx.Core.Protocols.Hashable, for: MyApp.Document do
        def content_hash(doc) do
          :crypto.hash(:sha256, doc.content)
        end

        def hash_algorithm(_doc), do: :sha256

        def hash_includes(_doc), do: [:content, :metadata]
      end

  ## Flow Integration

      documents
      |> Flow.from_enumerable()
      |> Flow.map(&{Hashable.content_hash(&1), &1})
      |> Flow.partition(key: fn {hash, _} -> hash end)
  """

  @doc """
  Generates a content-based hash for the entity.

  The hash must be deterministic - identical entities must
  produce identical hashes.

  ## Returns

  Binary hash of the entity content.

  ## Examples

      iex> Hashable.content_hash(%Document{content: "hello"})
      <<...>>  # SHA-256 hash
  """
  @spec content_hash(t()) :: binary()
  def content_hash(entity)

  @doc """
  Returns the hash algorithm to use.

  ## Returns

  Atom representing the hash algorithm.

  ## Examples

      iex> Hashable.hash_algorithm(%Document{})
      :sha256
  """
  @spec hash_algorithm(t()) :: :sha256 | :blake2b | :xxhash | atom()
  def hash_algorithm(entity)

  @doc """
  Returns the list of fields to include in the hash.

  Only these fields will be considered when computing the hash.
  Useful for excluding volatile fields like timestamps.

  ## Returns

  List of field atoms to include, or `:all` for all fields.

  ## Examples

      iex> Hashable.hash_includes(%Document{})
      [:content, :metadata]

      iex> Hashable.hash_includes(%Config{})
      :all
  """
  @spec hash_includes(t()) :: [atom()] | :all
  def hash_includes(entity)
end

# Default implementation for Map
defimpl PrismaticMycelialNx.Core.Protocols.Hashable, for: Map do
  def content_hash(entity) do
    fields = hash_includes(entity)

    data =
      case fields do
        :all ->
          entity

        field_list ->
          Map.take(entity, field_list)
      end

    :crypto.hash(hash_algorithm(entity), :erlang.term_to_binary(data, [:deterministic]))
  end

  def hash_algorithm(entity) do
    Map.get(entity, :hash_algorithm, :sha256)
  end

  def hash_includes(entity) do
    Map.get(entity, :hash_includes, :all)
  end
end

# Implementation for Tuple
defimpl PrismaticMycelialNx.Core.Protocols.Hashable, for: Tuple do
  def content_hash(entity) do
    :crypto.hash(:sha256, :erlang.term_to_binary(entity, [:deterministic]))
  end

  def hash_algorithm(_entity), do: :sha256
  def hash_includes(_entity), do: :all
end

# Implementation for List
defimpl PrismaticMycelialNx.Core.Protocols.Hashable, for: List do
  def content_hash(entity) do
    :crypto.hash(:sha256, :erlang.term_to_binary(entity, [:deterministic]))
  end

  def hash_algorithm(_entity), do: :sha256
  def hash_includes(_entity), do: :all
end

# Implementation for BitString (binary)
defimpl PrismaticMycelialNx.Core.Protocols.Hashable, for: BitString do
  def content_hash(entity) do
    :crypto.hash(:sha256, entity)
  end

  def hash_algorithm(_entity), do: :sha256
  def hash_includes(_entity), do: :all
end
