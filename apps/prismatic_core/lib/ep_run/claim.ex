defmodule Claim.V1 do
  @moduledoc """
  Version 1 of the Claim data structure for epistemic reasoning results.

  Represents a claim with confidence scoring and source tracking.
  All instances must be created through the smart constructor `new/1` to ensure
  data integrity and invariant validation.
  """

  import EpRun.Guards

  alias EpRun.Error

  @enforce_keys [:id, :statement, :confidence]
  defstruct [:id, :statement, :confidence, sources: []]

  @type t :: %__MODULE__{
          id: String.t(),
          statement: String.t(),
          confidence: float(),
          sources: [String.t()]
        }

  @doc """
  Smart constructor for Claim.V1.

  Validates all fields and ensures invariants:
  - id must be a non-empty binary string
  - statement must be a non-empty binary string
  - confidence must be a ratio between 0.0 and 1.0 inclusive
  - sources must be a list of binary strings (defaults to empty list)

  ## Examples

      iex> Claim.V1.new(%{
      ...>   id: "claim_001",
      ...>   statement: "Paris is the capital of France",
      ...>   confidence: 0.95,
      ...>   sources: ["encyclopedia.com", "gov.france.fr"]
      ...> })
      {:ok, %Claim.V1{
        id: "claim_001",
        statement: "Paris is the capital of France",
        confidence: 0.95,
        sources: ["encyclopedia.com", "gov.france.fr"]
      }}

      iex> Claim.V1.new(%{id: "", statement: "test", confidence: 0.5})
      {:error, {:invalid, :id, :empty}}

      iex> Claim.V1.new(%{id: "test", statement: "test", confidence: 1.5})
      {:error, {:invalid, :confidence, :range}}
  """
  @spec new(map()) :: {:ok, t()} | {:error, Error.ep_error()}
  def new(attrs) when is_map(attrs) do
    with {:ok, id} <- validate_id(attrs),
         {:ok, statement} <- validate_statement(attrs),
         {:ok, confidence} <- validate_confidence(attrs),
         {:ok, sources} <- validate_sources(attrs) do
      claim = %__MODULE__{
        id: id,
        statement: statement,
        confidence: confidence,
        sources: sources
      }

      {:ok, claim}
    end
  end

  @spec new(term()) :: t()
  def new(_attrs) do
    {:error, Error.invalid(:attrs, :not_map)}
  end

  @doc """
  Creates a new Claim with updated confidence while preserving other fields.

  ## Examples

      iex> {:ok, original} = Claim.V1.new(%{
      ...>   id: "c1",
      ...>   statement: "test statement",
      ...>   confidence: 0.5,
      ...>   sources: ["source1"]
      ...> })
      iex> Claim.V1.with_confidence(original, 0.8)
      {:ok, %Claim.V1{confidence: 0.8, id: "c1", statement: "test statement", sources: ["source1"]}}

      iex> {:ok, original} = Claim.V1.new(%{
      ...>   id: "c1",
      ...>   statement: "test",
      ...>   confidence: 0.5
      ...> })
      iex> Claim.V1.with_confidence(original, 1.5)
      {:error, {:invalid, :confidence, :range}}
  """
  @spec with_confidence(t(), float()) :: {:ok, t()} | {:error, Error.ep_error()}
  def with_confidence(%__MODULE__{} = claim, new_confidence) when is_ratio(new_confidence) do
    updated = %{claim | confidence: new_confidence}
    {:ok, updated}
  end

  @spec with_confidence(term(), term()) :: term()
  def with_confidence(%__MODULE__{}, _new_confidence) do
    {:error, Error.invalid(:confidence, :range)}
  end

  @doc """
  Adds a source to the claim's source list if not already present.

  ## Examples

      iex> {:ok, claim} = Claim.V1.new(%{
      ...>   id: "c1",
      ...>   statement: "test",
      ...>   confidence: 0.5,
      ...>   sources: ["source1"]
      ...> })
      iex> Claim.V1.add_source(claim, "source2")
      {:ok, %Claim.V1{sources: ["source1", "source2"], id: "c1", statement: "test", confidence: 0.5}}

      iex> {:ok, claim} = Claim.V1.new(%{
      ...>   id: "c1",
      ...>   statement: "test",
      ...>   confidence: 0.5,
      ...>   sources: ["source1"]
      ...> })
      iex> Claim.V1.add_source(claim, "source1")
      {:ok, %Claim.V1{sources: ["source1"], id: "c1", statement: "test", confidence: 0.5}}
  """
  @spec add_source(t(), String.t()) :: {:ok, t()} | {:error, Error.ep_error()}
  def add_source(%__MODULE__{} = claim, source) when is_nonempty_bin(source) do
    updated_sources =
      if source in claim.sources do
        claim.sources
      else
        claim.sources ++ [source]
      end

    updated = %{claim | sources: updated_sources}
    {:ok, updated}
  end

  @spec add_source(term(), term()) :: term()
  def add_source(%__MODULE__{}, source) when is_binary(source) do
    {:error, Error.invalid(:source, :empty)}
  end

  @spec add_source(term(), term()) :: term()
  def add_source(%__MODULE__{}, _source) do
    {:error, Error.invalid(:source, :not_binary)}
  end

  @doc """
  Validates that a collection of claims has unique IDs.

  ## Examples

      iex> {:ok, claim1} = Claim.V1.new(%{id: "c1", statement: "s1", confidence: 0.5})
      iex> {:ok, claim2} = Claim.V1.new(%{id: "c2", statement: "s2", confidence: 0.6})
      iex> Claim.V1.unique_ids?([claim1, claim2])
      true

      iex> {:ok, claim1} = Claim.V1.new(%{id: "c1", statement: "s1", confidence: 0.5})
      iex> {:ok, claim2} = Claim.V1.new(%{id: "c1", statement: "s2", confidence: 0.6})
      iex> Claim.V1.unique_ids?([claim1, claim2])
      false
  """
  @spec unique_ids?([t()]) :: boolean()
  def unique_ids?(claims) when is_list(claims) do
    claim_ids = Enum.map(claims, & &1.id)
    unique_ids = Enum.uniq(claim_ids)
    length(claim_ids) == length(unique_ids)
  end

  def unique_ids?(_claims), do: false

  @doc """
  Sorts claims by confidence in descending order.

  ## Examples

      iex> {:ok, claim1} = Claim.V1.new(%{id: "c1", statement: "s1", confidence: 0.3})
      iex> {:ok, claim2} = Claim.V1.new(%{id: "c2", statement: "s2", confidence: 0.8})
      iex> {:ok, claim3} = Claim.V1.new(%{id: "c3", statement: "s3", confidence: 0.6})
      iex> sorted = Claim.V1.sort_by_confidence([claim1, claim2, claim3])
      iex> Enum.map(sorted, & &1.confidence)
      [0.8, 0.6, 0.3]
  """
  @spec sort_by_confidence([t()]) :: [t()]
  def sort_by_confidence(claims) when is_list(claims) do
    Enum.sort_by(claims, & &1.confidence, :desc)
  end

  # Private validation functions

  @spec validate_id(map()) :: {:ok, String.t()} | {:error, Error.ep_error()}
  defp validate_id(%{id: id}) when is_nonempty_bin(id) do
    {:ok, id}
  end

  defp validate_id(%{id: id}) when is_binary(id) do
    {:error, Error.invalid(:id, :empty)}
  end

  defp validate_id(%{id: _id}) do
    {:error, Error.invalid(:id, :not_binary)}
  end

  defp validate_id(%{}) do
    {:error, Error.invalid(:id, :missing)}
  end

  @spec validate_statement(map()) :: {:ok, String.t()} | {:error, Error.ep_error()}
  defp validate_statement(%{statement: statement}) when is_nonempty_bin(statement) do
    {:ok, statement}
  end

  defp validate_statement(%{statement: statement}) when is_binary(statement) do
    {:error, Error.invalid(:statement, :empty)}
  end

  defp validate_statement(%{statement: _statement}) do
    {:error, Error.invalid(:statement, :not_binary)}
  end

  defp validate_statement(%{}) do
    {:error, Error.invalid(:statement, :missing)}
  end

  @spec validate_confidence(map()) :: {:ok, float()} | {:error, Error.ep_error()}
  defp validate_confidence(%{confidence: confidence}) when is_ratio(confidence) do
    {:ok, confidence}
  end

  defp validate_confidence(%{confidence: confidence}) when is_number(confidence) do
    {:error, Error.invalid(:confidence, :range)}
  end

  defp validate_confidence(%{}) do
    {:error, Error.invalid(:confidence, :missing)}
  end

  @spec validate_sources(map()) :: {:ok, [String.t()]} | {:error, Error.ep_error()}
  defp validate_sources(%{sources: sources}) when is_list(sources) do
    if Enum.all?(sources, &is_binary/1) do
      {:ok, sources}
    else
      {:error, Error.invalid(:sources, :not_all_binary)}
    end
  end

  defp validate_sources(%{sources: _sources}) do
    {:error, Error.invalid(:sources, :not_list)}
  end

  defp validate_sources(%{}) do
    {:ok, []}
  end
end
