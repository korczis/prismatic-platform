defmodule NablaScore.V1 do
  @moduledoc """
  Version 1 of the NablaScore data structure for epistemic confidence scoring.

  Provides structured confidence scoring with justification and rubric tracking.
  All instances must be created through the smart constructor `new/1` to ensure
  data integrity and invariant validation.
  """

  import EpRun.Guards

  alias EpRun.Error

  @enforce_keys [:confidence, :rubric, :justification]
  defstruct [:confidence, :rubric, :justification]

  @type t :: %__MODULE__{
          confidence: float(),
          rubric: String.t(),
          justification: String.t()
        }

  @doc """
  Smart constructor for NablaScore.V1.

  Validates all fields and ensures invariants:
  - confidence must be a ratio between 0.0 and 1.0 inclusive
  - rubric must be a non-empty binary string
  - justification must be a non-empty binary string

  ## Examples

      iex> NablaScore.V1.new(%{
      ...>   confidence: 0.85,
      ...>   rubric: "evidence_strength",
      ...>   justification: "Strong corroborating evidence from multiple sources"
      ...> })
      {:ok, %NablaScore.V1{
        confidence: 0.85,
        rubric: "evidence_strength",
        justification: "Strong corroborating evidence from multiple sources"
      }}

      iex> NablaScore.V1.new(%{confidence: 1.5, rubric: "test", justification: "test"})
      {:error, {:invalid, :confidence, :range}}

      iex> NablaScore.V1.new(%{confidence: 0.5, rubric: "", justification: "test"})
      {:error, {:invalid, :rubric, :empty}}
  """
  @spec new(map()) :: {:ok, t()} | {:error, Error.ep_error()}
  def new(attrs) when is_map(attrs) do
    with {:ok, confidence} <- validate_confidence(attrs),
         {:ok, rubric} <- validate_rubric(attrs),
         {:ok, justification} <- validate_justification(attrs) do
      score = %__MODULE__{
        confidence: confidence,
        rubric: rubric,
        justification: justification
      }

      {:ok, score}
    end
  end

  @spec new(term()) :: t()
  def new(_attrs) do
    {:error, Error.invalid(:attrs, :not_map)}
  end

  @doc """
  Creates a new NablaScore with updated confidence while preserving other fields.

  ## Examples

      iex> {:ok, original} = NablaScore.V1.new(%{
      ...>   confidence: 0.5,
      ...>   rubric: "test_rubric",
      ...>   justification: "original justification"
      ...> })
      iex> NablaScore.V1.with_confidence(original, 0.8)
      {:ok, %NablaScore.V1{confidence: 0.8, rubric: "test_rubric", justification: "original justification"}}

      iex> {:ok, original} = NablaScore.V1.new(%{
      ...>   confidence: 0.5,
      ...>   rubric: "test",
      ...>   justification: "test"
      ...> })
      iex> NablaScore.V1.with_confidence(original, 1.5)
      {:error, {:invalid, :confidence, :range}}
  """
  @spec with_confidence(t(), float()) :: {:ok, t()} | {:error, Error.ep_error()}
  def with_confidence(%__MODULE__{} = score, new_confidence) when is_ratio(new_confidence) do
    updated = %{score | confidence: new_confidence}
    {:ok, updated}
  end

  @spec with_confidence(term(), term()) :: term()
  def with_confidence(%__MODULE__{}, _new_confidence) do
    {:error, Error.invalid(:confidence, :range)}
  end

  @doc """
  Validates that a confidence value is within acceptable range.

  ## Examples

      iex> NablaScore.V1.valid_confidence?(0.5)
      true

      iex> NablaScore.V1.valid_confidence?(1.5)
      false

      iex> NablaScore.V1.valid_confidence?(-0.1)
      false
  """
  @spec valid_confidence?(term()) :: boolean()
  def valid_confidence?(confidence) when is_ratio(confidence), do: true
  def valid_confidence?(_), do: false

  # Private validation functions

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

  @spec validate_rubric(map()) :: {:ok, String.t()} | {:error, Error.ep_error()}
  defp validate_rubric(%{rubric: rubric}) when is_nonempty_bin(rubric) do
    {:ok, rubric}
  end

  defp validate_rubric(%{rubric: rubric}) when is_binary(rubric) do
    {:error, Error.invalid(:rubric, :empty)}
  end

  defp validate_rubric(%{rubric: _rubric}) do
    {:error, Error.invalid(:rubric, :not_binary)}
  end

  defp validate_rubric(%{}) do
    {:error, Error.invalid(:rubric, :missing)}
  end

  @spec validate_justification(map()) :: {:ok, String.t()} | {:error, Error.ep_error()}
  defp validate_justification(%{justification: justification}) when is_nonempty_bin(justification) do
    {:ok, justification}
  end

  defp validate_justification(%{justification: justification}) when is_binary(justification) do
    {:error, Error.invalid(:justification, :empty)}
  end

  defp validate_justification(%{justification: _justification}) do
    {:error, Error.invalid(:justification, :not_binary)}
  end

  defp validate_justification(%{}) do
    {:error, Error.invalid(:justification, :missing)}
  end
end
