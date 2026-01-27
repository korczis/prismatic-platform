defmodule PrismaticDeduction.Relation do
  @moduledoc """
  Represents a directed relationship between claims in the deduction graph.

  Relations define how claims interact with each other through logical relationships
  like implication, contradiction, requirement, and support. Each relation has
  a type, weight, and optional metadata.

  ## Relation Types

  - `:implies` - If the source claim is true, the target claim should also be true
  - `:contradicts` - The source and target claims cannot both be true
  - `:requires` - The source claim requires the target claim to be true
  - `:supports` - The source claim provides evidence for the target claim

  ## Fields

  - `from_id`: ID of the source claim
  - `to_id`: ID of the target claim
  - `type`: Type of relationship
  - `weight`: Strength of the relationship (0.0 to 1.0)
  - `meta`: Additional metadata about the relationship
  """

  @type relation_type :: :implies | :contradicts | :requires | :supports

  @type t :: %__MODULE__{
          from_id: binary(),
          to_id: binary(),
          type: relation_type(),
          weight: float(),
          meta: map()
        }

  @enforce_keys [:from_id, :to_id, :type]
  defstruct [
    :from_id,
    :to_id,
    :type,
    weight: 1.0,
    meta: %{}
  ]

  @doc """
  Creates a new relation with validation.

  ## Examples

      iex> PrismaticDeduction.Relation.new(%{
      ...>   from_id: "c1",
      ...>   to_id: "c2",
      ...>   type: :implies
      ...> })
      {:ok, %PrismaticDeduction.Relation{from_id: "c1", to_id: "c2", type: :implies, weight: 1.0}}

      iex> PrismaticDeduction.Relation.new(%{from_id: "c1", to_id: "c2", type: :invalid})
      {:error, :invalid_relation_type}
  """
  @spec new(map()) :: {:ok, t()} | {:error, atom() | binary()}
  def new(attrs) when is_map(attrs) do
    with :ok <- validate_required_fields(attrs),
         :ok <- validate_relation_type(attrs),
         :ok <- validate_weight(attrs),
         :ok <- validate_different_claims(attrs) do
      relation = struct(__MODULE__, attrs)
      {:ok, relation}
    end
  end

  def new(_), do: {:error, :invalid_attributes}

  @doc """
  Creates a new relation, raising on validation errors.
  """
  @spec new!(map()) :: t()
  def new!(attrs) do
    case new(attrs) do
      {:ok, relation} -> relation
      {:error, reason} -> raise ArgumentError, "Invalid relation: #{inspect(reason)}"
    end
  end

  # Validates that a relation has all required fields.
  @spec validate_required_fields(map()) :: :ok | {:error, :missing_required_fields}
  defp validate_required_fields(attrs) do
    required = [:from_id, :to_id, :type]
    missing = required -- Map.keys(attrs)

    case missing do
      [] -> :ok
      _ -> {:error, :missing_required_fields}
    end
  end

  # Validates that the relation type is one of the allowed values.
  @spec validate_relation_type(map()) :: :ok | {:error, :invalid_relation_type}
  defp validate_relation_type(%{type: type})
       when type in [:implies, :contradicts, :requires, :supports], do: :ok

  defp validate_relation_type(%{type: _}), do: {:error, :invalid_relation_type}

  # Validates weight is between 0.0 and 1.0.
  @spec validate_weight(map()) :: :ok | {:error, :invalid_weight}
  defp validate_weight(%{weight: weight}) when is_number(weight) do
    if weight >= 0.0 and weight <= 1.0 do
      :ok
    else
      {:error, :invalid_weight}
    end
  end

  defp validate_weight(_), do: :ok

  # Validates that from_id and to_id are different.
  @spec validate_different_claims(map()) :: :ok | {:error, :self_referential}
  defp validate_different_claims(%{from_id: id, to_id: id}), do: {:error, :self_referential}
  defp validate_different_claims(_), do: :ok

  @doc """
  Returns the inverse of a relation if it exists.
  Contradicts is symmetric, others are not.
  """
  @spec inverse(t()) :: t() | nil
  def inverse(%__MODULE__{type: :contradicts} = relation) do
    %{relation | from_id: relation.to_id, to_id: relation.from_id}
  end

  def inverse(_), do: nil

  @doc """
  Checks if a relation type is symmetric.
  """
  @spec symmetric?(relation_type()) :: boolean()
  def symmetric?(:contradicts), do: true
  def symmetric?(_), do: false

  @doc """
  Checks if a relation is strong enough given minimum thresholds.
  """
  @spec strong_enough?(t(), keyword()) :: boolean()
  def strong_enough?(%__MODULE__{weight: weight}, opts) do
    min_weight = Keyword.get(opts, :min_weight, 0.5)
    weight >= min_weight
  end
end
