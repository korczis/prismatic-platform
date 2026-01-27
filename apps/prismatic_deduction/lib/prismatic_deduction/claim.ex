defmodule PrismaticDeduction.Claim do
  @moduledoc """
  Represents an atomic assertion or claim in the deduction system.

  A claim is an immutable structure representing a statement about the world.
  Claims can be positive or negative, have different modalities, confidence levels,
  and exist within specific scopes and time contexts.

  ## Fields

  - `id`: Unique identifier for the claim
  - `subject`: The subject of the claim (what the claim is about)
  - `predicate`: The relationship or property being asserted
  - `object`: The object or value of the predicate
  - `polarity`: Whether the claim is positive (:pos) or negative (:neg)
  - `modality`: How the claim is being made (:asserted, :assumed, :hypothetical, :counterfactual)
  - `confidence`: Confidence level from 0.0 to 1.0
  - `scope`: Context scope (:global, {:scenario, id}, {:branch, id}, etc.)
  - `time`: Temporal context (timestamp, time range, etc.)
  - `meta`: Additional metadata
  """

  @type polarity :: :pos | :neg
  @type modality :: :asserted | :assumed | :hypothetical | :counterfactual
  @type scope :: :global | {:scenario, term()} | {:branch, term()} | term()

  @type t :: %__MODULE__{
          id: binary(),
          subject: term(),
          predicate: atom() | binary(),
          object: term(),
          polarity: polarity(),
          modality: modality(),
          confidence: float(),
          scope: scope(),
          time: term(),
          meta: map()
        }

  @enforce_keys [:id, :subject, :predicate, :object]
  defstruct [
    :id,
    :subject,
    :predicate,
    :object,
    polarity: :pos,
    modality: :asserted,
    confidence: 1.0,
    scope: :global,
    time: nil,
    meta: %{}
  ]

  @doc """
  Creates a new claim with validation.

  ## Examples

      iex> PrismaticDeduction.Claim.new(%{
      ...>   id: "c1",
      ...>   subject: :alice,
      ...>   predicate: :age,
      ...>   object: 25
      ...> })
      {:ok, %PrismaticDeduction.Claim{id: "c1", subject: :alice, predicate: :age, object: 25}}

      iex> PrismaticDeduction.Claim.new(%{subject: :alice})
      {:error, :missing_required_fields}
  """
  @spec new(map()) :: {:ok, t()} | {:error, atom() | binary()}
  def new(attrs) when is_map(attrs) do
    with :ok <- validate_required_fields(attrs),
         :ok <- validate_confidence(attrs),
         :ok <- validate_polarity(attrs),
         :ok <- validate_modality(attrs) do
      claim = struct(__MODULE__, attrs)
      {:ok, claim}
    end
  end

  def new(_), do: {:error, :invalid_attributes}

  @doc """
  Creates a new claim, raising on validation errors.
  """
  @spec new!(map()) :: t()
  def new!(attrs) do
    case new(attrs) do
      {:ok, claim} -> claim
      {:error, reason} -> raise ArgumentError, "Invalid claim: #{inspect(reason)}"
    end
  end

  # Validates that a claim has all required fields.
  @spec validate_required_fields(map()) :: :ok | {:error, :missing_required_fields}
  defp validate_required_fields(attrs) do
    required = [:id, :subject, :predicate, :object]
    missing = required -- Map.keys(attrs)

    case missing do
      [] -> :ok
      _ -> {:error, :missing_required_fields}
    end
  end

  # Validates confidence is between 0.0 and 1.0.
  @spec validate_confidence(map()) :: :ok | {:error, :invalid_confidence}
  defp validate_confidence(%{confidence: conf}) when is_number(conf) do
    if conf >= 0.0 and conf <= 1.0 do
      :ok
    else
      {:error, :invalid_confidence}
    end
  end

  defp validate_confidence(_), do: :ok

  # Validates polarity is :pos or :neg.
  @spec validate_polarity(map()) :: :ok | {:error, :invalid_polarity}
  defp validate_polarity(%{polarity: pol}) when pol in [:pos, :neg], do: :ok
  defp validate_polarity(%{polarity: _}), do: {:error, :invalid_polarity}
  defp validate_polarity(_), do: :ok

  # Validates modality is one of the allowed values.
  @spec validate_modality(map()) :: :ok | {:error, :invalid_modality}
  defp validate_modality(%{modality: mod})
       when mod in [:asserted, :assumed, :hypothetical, :counterfactual], do: :ok

  defp validate_modality(%{modality: _}), do: {:error, :invalid_modality}
  defp validate_modality(_), do: :ok

  @doc """
  Returns the negation of a claim by flipping its polarity.
  """
  @spec negate(t()) :: t()
  def negate(%__MODULE__{polarity: :pos} = claim), do: %{claim | polarity: :neg}
  def negate(%__MODULE__{polarity: :neg} = claim), do: %{claim | polarity: :pos}

  @doc """
  Checks if two claims have compatible scopes for rule evaluation.
  """
  @spec compatible_scope?(t(), t()) :: boolean()
  def compatible_scope?(%__MODULE__{scope: :global}, %__MODULE__{}), do: true
  def compatible_scope?(%__MODULE__{}, %__MODULE__{scope: :global}), do: true
  def compatible_scope?(%__MODULE__{scope: scope}, %__MODULE__{scope: scope}), do: true
  def compatible_scope?(_, _), do: false
end
