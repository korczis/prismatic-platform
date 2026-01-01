defmodule PrismaticTraits.Protocols do
  @moduledoc """
  Protocol definitions for PrismaticTraits.

  These protocols enable polymorphic behavior across trait modules,
  collections, and related data structures.

  ## Available Protocols

  - `Expressible` - For entities that can express themselves as text
  - `Composable` - For entities that can be combined with others
  - `Weighted` - For entities with context-sensitive weights

  ## Usage

      iex> trait = PrismaticTraits.Cognitive.Analytical.new_state()
      iex> PrismaticTraits.Protocols.Expressible.to_prompt(trait)
      "Analytical thinking with systematic approach..."
  """
end

defprotocol PrismaticTraits.Protocols.Expressible do
  @moduledoc """
  Protocol for entities that can express themselves as LLM prompts.

  Any struct or data that implements this protocol can be converted
  into text suitable for LLM system messages.

  ## Examples

      iex> state = %{logical_thinking: 0.8, detail_focus: 0.7}
      iex> PrismaticTraits.Protocols.Expressible.to_prompt(state)
      "logical thinking: 80%, detail focus: 70%"

      iex> collection = %{trait_a: state_a, trait_b: state_b}
      iex> PrismaticTraits.Protocols.Expressible.to_prompt(collection)
      "Combined traits: ..."
  """

  @doc """
  Converts the entity to a prompt string for LLM consumption.

  ## Examples

      iex> PrismaticTraits.Protocols.Expressible.to_prompt(%{joy: 0.9})
      "joy: 90%"
  """
  @spec to_prompt(t) :: String.t()
  def to_prompt(entity)

  @doc """
  Converts the entity to a detailed description.
  """
  @spec to_description(t) :: String.t()
  def to_description(entity)

  @doc """
  Returns a minimal representation suitable for logging.
  """
  @spec to_minimal(t) :: String.t()
  def to_minimal(entity)
end

defprotocol PrismaticTraits.Protocols.Composable do
  @moduledoc """
  Protocol for entities that can be combined with others.

  Enables trait/modality composition with conflict resolution
  and synergy detection.

  ## Examples

      iex> trait_a = AnalyticalTrait.new_state()
      iex> trait_b = LogicalTrait.new_state()
      iex> PrismaticTraits.Protocols.Composable.combine(trait_a, trait_b)
      %CombinedTrait{...}
  """

  @doc """
  Combines this entity with another of the same or compatible type.

  Returns a new entity representing the combination.
  """
  @spec combine(t, t) :: t
  def combine(entity_a, entity_b)

  @doc """
  Checks if this entity is compatible with another for combination.

  ## Examples

      iex> PrismaticTraits.Protocols.Composable.compatible?(analytical, logical)
      true

      iex> PrismaticTraits.Protocols.Composable.compatible?(calm, impulsive)
      false
  """
  @spec compatible?(t, t) :: boolean()
  def compatible?(entity_a, entity_b)

  @doc """
  Calculates the synergy score when combining with another entity.

  Returns a float between -1.0 (conflict) and 1.0 (synergy).
  """
  @spec synergy_score(t, t) :: float()
  def synergy_score(entity_a, entity_b)
end

defprotocol PrismaticTraits.Protocols.Weighted do
  @moduledoc """
  Protocol for entities with context-sensitive weights.

  Used for calculating influence in different contexts.

  ## Examples

      iex> trait_state = AnalyticalTrait.new_state()
      iex> context = %{topic: :technical, complexity: :high}
      iex> PrismaticTraits.Protocols.Weighted.weight(trait_state, context)
      0.85
  """

  @doc """
  Calculates the weight of this entity in the given context.

  Returns a float between 0.0 and 1.0.

  ## Examples

      iex> PrismaticTraits.Protocols.Weighted.weight(state, %{formal: true})
      0.75
  """
  @spec weight(t, map()) :: float()
  def weight(entity, context)

  @doc """
  Returns the base weight without context modifiers.
  """
  @spec base_weight(t) :: float()
  def base_weight(entity)

  @doc """
  Returns a list of context keys that affect this entity's weight.
  """
  @spec weight_modifiers(t) :: [atom()]
  def weight_modifiers(entity)
end

defprotocol PrismaticTraits.Protocols.Introspectable do
  @moduledoc """
  Protocol for entities that can introspect their own structure.

  Enables dynamic discovery of capabilities and metadata.

  ## Examples

      iex> PrismaticTraits.Protocols.Introspectable.metadata(trait)
      %{type: :cognitive, category: :analytical, callbacks: [...]}
  """

  @doc """
  Returns metadata about this entity.
  """
  @spec metadata(t) :: map()
  def metadata(entity)

  @doc """
  Returns the category or type of this entity.
  """
  @spec category(t) :: atom()
  def category(entity)

  @doc """
  Lists available operations for this entity.
  """
  @spec capabilities(t) :: [atom()]
  def capabilities(entity)
end

# Default implementations for Map
defimpl PrismaticTraits.Protocols.Expressible, for: Map do
  @doc """
  Converts a map to a prompt string.

  ## Examples

      iex> PrismaticTraits.Protocols.Expressible.to_prompt(%{joy: 0.9, calm: 0.8})
      "joy: 90%, calm: 80%"
  """
  def to_prompt(map) when map == %{}, do: "(empty)"

  def to_prompt(map) do
    map
    |> Enum.map(fn {k, v} -> format_kv(k, v) end)
    |> Enum.join(", ")
  end

  def to_description(map) when map == %{}, do: "Empty state"

  def to_description(map) do
    map
    |> Enum.map(fn {k, v} ->
      "- #{format_key(k)}: #{format_value(v)}"
    end)
    |> Enum.join("\n")
  end

  def to_minimal(map) when map == %{}, do: "{}"

  def to_minimal(map) do
    "{#{Enum.count(map)} items}"
  end

  defp format_kv(key, value) when is_float(value) do
    "#{format_key(key)}: #{round(value * 100)}%"
  end

  defp format_kv(key, value), do: "#{format_key(key)}: #{inspect(value)}"

  defp format_key(key) when is_atom(key) do
    key |> Atom.to_string() |> String.replace("_", " ")
  end

  defp format_key(key), do: to_string(key)

  defp format_value(v) when is_float(v), do: "#{round(v * 100)}%"
  defp format_value(v), do: inspect(v)
end

defimpl PrismaticTraits.Protocols.Composable, for: Map do
  @doc """
  Combines two maps by merging their values.

  For numeric values, takes the average. For other values, prefers entity_b.
  """
  def combine(map_a, map_b) do
    Map.merge(map_a, map_b, fn _k, v1, v2 ->
      cond do
        is_number(v1) and is_number(v2) -> (v1 + v2) / 2
        true -> v2
      end
    end)
  end

  def compatible?(_map_a, _map_b), do: true

  def synergy_score(_map_a, _map_b), do: 0.0
end

defimpl PrismaticTraits.Protocols.Weighted, for: Map do
  def weight(map, _context) do
    values = map |> Map.values() |> Enum.filter(&is_number/1)

    if Enum.empty?(values) do
      0.5
    else
      Enum.sum(values) / length(values)
    end
  end

  def base_weight(map) do
    values = map |> Map.values() |> Enum.filter(&is_number/1)

    if Enum.empty?(values) do
      0.5
    else
      Enum.sum(values) / length(values)
    end
  end

  def weight_modifiers(_map), do: []
end

defimpl PrismaticTraits.Protocols.Introspectable, for: Map do
  def metadata(map) do
    %{
      type: :map,
      size: map_size(map),
      keys: Map.keys(map)
    }
  end

  def category(_map), do: :generic

  def capabilities(_map), do: [:merge, :update, :filter]
end
