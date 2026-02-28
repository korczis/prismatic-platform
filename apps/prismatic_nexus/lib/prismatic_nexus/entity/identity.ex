defmodule PrismaticNexus.Entity.Identity do
  @moduledoc """
  Deterministic entity identity generation.

  Generates reproducible, collision-resistant entity IDs based on entity type
  and key identifiers. The same entity discovered by different adapters will
  always produce the same ID, enabling automatic deduplication.

  ## Algorithm

  The identity is computed as:

      SHA-256(type + sorted_key_pairs)

  Where `sorted_key_pairs` is a deterministic serialization of the identifier map.

  ## ID Format

      nexus:{type}:sha256:{hex_digest_first_16}

  ## Examples

      Identity.generate(:company, %{ico: "21893641", country: "CZ"})
      # => "nexus:company:sha256:a1b2c3d4e5f67890"

      # Same inputs always produce same ID
      id1 = Identity.generate(:person, %{name: "Jan Novak", dob: "1990-01-01"})
      id2 = Identity.generate(:person, %{dob: "1990-01-01", name: "Jan Novak"})
      id1 == id2
      # => true (key order does not matter)
  """

  @algorithm "sha256"
  @prefix "nexus"

  @doc """
  Generates a deterministic entity ID from type and identifiers.

  The ID is reproducible: same inputs always produce the same output,
  regardless of key ordering in the identifiers map.

  ## Parameters

  - `type` - Entity type atom
  - `identifiers` - Map of key identifiers

  ## Returns

  A string in the format `nexus:{type}:sha256:{hex_digest_first_16}`
  """
  @spec generate(atom(), map()) :: String.t()
  def generate(type, identifiers) when is_atom(type) and is_map(identifiers) do
    canonical_input = build_canonical_input(type, identifiers)
    hash = compute_hash(canonical_input)
    "#{@prefix}:#{type}:#{@algorithm}:#{hash}"
  end

  @doc """
  Validates whether a string is a well-formed Nexus entity ID.
  """
  @spec valid_id?(String.t()) :: boolean()
  def valid_id?(id) when is_binary(id) do
    case String.split(id, ":") do
      [@prefix, _type, @algorithm, hash] when byte_size(hash) == 16 -> true
      _ -> false
    end
  end

  def valid_id?(_), do: false

  @doc """
  Extracts the entity type from a Nexus entity ID.
  """
  @spec extract_type(String.t()) :: {:ok, atom()} | {:error, :invalid_id}
  def extract_type(id) when is_binary(id) do
    case String.split(id, ":") do
      [@prefix, type, @algorithm, _hash] ->
        {:ok, String.to_existing_atom(type)}

      _ ->
        {:error, :invalid_id}
    end
  rescue
    ArgumentError -> {:error, :invalid_id}
  end

  @doc """
  Returns the hashing algorithm used for ID generation.
  """
  @spec algorithm() :: String.t()
  def algorithm, do: @algorithm

  @doc """
  Returns the ID prefix.
  """
  @spec prefix() :: String.t()
  def prefix, do: @prefix

  @doc """
  Generates a composite ID for entity relationships.

  Used to create deterministic IDs for edges between entities.
  """
  @spec generate_relationship_id(String.t(), String.t(), String.t()) :: String.t()
  def generate_relationship_id(source_id, target_id, relationship_type)
      when is_binary(source_id) and is_binary(target_id) and is_binary(relationship_type) do
    input = "rel:#{source_id}|#{relationship_type}|#{target_id}"
    hash = compute_hash(input)
    "#{@prefix}:rel:#{@algorithm}:#{hash}"
  end

  # -- Private Functions --

  @spec build_canonical_input(atom(), map()) :: String.t()
  defp build_canonical_input(type, identifiers) do
    sorted_pairs =
      identifiers
      |> Enum.sort_by(fn {k, _v} -> to_string(k) end)
      |> Enum.map_join("|", fn {k, v} -> "#{k}=#{normalize_value(v)}" end)

    "#{type}:#{sorted_pairs}"
  end

  @spec normalize_value(term()) :: String.t()
  defp normalize_value(value) when is_binary(value) do
    value
    |> String.downcase()
    |> String.trim()
  end

  defp normalize_value(value) when is_number(value), do: to_string(value)
  defp normalize_value(value) when is_atom(value), do: Atom.to_string(value)
  defp normalize_value(value), do: inspect(value)

  @spec compute_hash(String.t()) :: String.t()
  defp compute_hash(input) do
    :sha256
    |> :crypto.hash(input)
    |> Base.encode16(case: :lower)
    |> binary_part(0, 16)
  end
end
