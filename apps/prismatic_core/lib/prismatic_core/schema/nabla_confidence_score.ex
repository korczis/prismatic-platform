defmodule PrismaticCore.Schema.NablaConfidenceScore do
  @moduledoc """
  Ecto schema for Nabla Infinity epistemic confidence scores.

  Stores detailed epistemic analysis results including confidence distributions,
  uncertainty measures, and belief coherence analysis.
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticCore.Schema.ValidationResult

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "nabla_confidence_scores" do
    field(:evidence_processed, :map)
    field(:beliefs_analyzed, :map)
    field(:overall_confidence, :decimal)
    field(:confidence_distribution, :map)
    field(:uncertainty_measures, :map)
    field(:epistemic_entropy, :decimal)
    field(:belief_coherence, :decimal)
    field(:evidence_strength, :decimal)
    field(:confidence_intervals, :map)
    field(:belief_revision_count, :integer, default: 0)
    field(:evidence_integration_time_ms, :integer, default: 0)
    field(:uncertainty_computation_time_ms, :integer, default: 0)

    belongs_to(:result, ValidationResult)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.NablaConfidenceScore.changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.NablaConfidenceScore.changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.NablaConfidenceScore.changeset(arg_3, %{})
    result
  """
  def changeset(nabla_score, attrs) do
    nabla_score
    |> cast(attrs, [
      :result_id,
      :evidence_processed,
      :beliefs_analyzed,
      :overall_confidence,
      :confidence_distribution,
      :uncertainty_measures,
      :epistemic_entropy,
      :belief_coherence,
      :evidence_strength,
      :confidence_intervals,
      :belief_revision_count,
      :evidence_integration_time_ms,
      :uncertainty_computation_time_ms
    ])
    |> validate_required([:evidence_processed, :beliefs_analyzed, :overall_confidence])
    |> validate_number(:overall_confidence, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:epistemic_entropy, greater_than_or_equal_to: 0)
    |> validate_number(:belief_coherence, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:evidence_strength, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:belief_revision_count, greater_than_or_equal_to: 0)
    |> validate_number(:evidence_integration_time_ms, greater_than_or_equal_to: 0)
    |> validate_number(:uncertainty_computation_time_ms, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:result_id)
    |> validate_nabla_data_structure()
  end

  @doc """
  Creates a changeset for a new Nabla confidence score.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Creates changeset given attrs.

    iex> PrismaticCore.Schema.NablaConfidenceScore.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.NablaConfidenceScore.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.NablaConfidenceScore.create_changeset(%{})
    {:ok, struct}
  """
  def create_changeset(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new("belief_revision_count", 0)
      |> Map.put_new("evidence_integration_time_ms", 0)
      |> Map.put_new("uncertainty_computation_time_ms", 0)

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Creates a changeset for successful Nabla analysis.
  """
  @spec success_changeset(term(), term(), term(), term(), term()) :: term()
  @doc """
  Executes success changeset.

    iex> PrismaticCore.Schema.NablaConfidenceScore.success_changeset("id_1", "id_1", arg_1, "id_1", arg_1)
    result

    iex> PrismaticCore.Schema.NablaConfidenceScore.success_changeset("id_2", "id_2", arg_2, "id_2", arg_2)
    result

    iex> PrismaticCore.Schema.NablaConfidenceScore.success_changeset("id_3", "id_3", arg_3, "id_3", arg_3)
    result
  """
  def success_changeset(result_id, evidence, beliefs, overall_confidence, opts \\ []) do
    attrs = %{
      result_id: result_id,
      evidence_processed: evidence,
      beliefs_analyzed: beliefs,
      overall_confidence: overall_confidence,
      confidence_distribution: Keyword.get(opts, :confidence_distribution),
      uncertainty_measures: Keyword.get(opts, :uncertainty_measures),
      epistemic_entropy: Keyword.get(opts, :epistemic_entropy),
      belief_coherence: Keyword.get(opts, :belief_coherence),
      evidence_strength: Keyword.get(opts, :evidence_strength),
      confidence_intervals: Keyword.get(opts, :confidence_intervals),
      belief_revision_count: Keyword.get(opts, :belief_revision_count, 0),
      evidence_integration_time_ms: Keyword.get(opts, :evidence_integration_time_ms, 0),
      uncertainty_computation_time_ms: Keyword.get(opts, :uncertainty_computation_time_ms, 0)
    }

    create_changeset(attrs)
  end

  # Private helper functions

  defp validate_nabla_data_structure(changeset) do
    changeset
    |> validate_evidence_structure()
    |> validate_beliefs_structure()
    |> validate_confidence_consistency()
  end

  defp validate_evidence_structure(changeset) do
    case get_field(changeset, :evidence_processed) do
      nil ->
        changeset

      evidence when is_map(evidence) ->
        if Map.has_key?(evidence, "evidence") and is_list(evidence["evidence"]) do
          changeset
        else
          add_error(changeset, :evidence_processed, "must contain 'evidence' key with list of evidence statements")
        end

      _ ->
        add_error(changeset, :evidence_processed, "must be a valid map structure")
    end
  end

  defp validate_beliefs_structure(changeset) do
    case get_field(changeset, :beliefs_analyzed) do
      nil ->
        changeset

      beliefs when is_map(beliefs) ->
        if Map.has_key?(beliefs, "beliefs") and is_list(beliefs["beliefs"]) do
          changeset
        else
          add_error(changeset, :beliefs_analyzed, "must contain 'beliefs' key with list of belief statements")
        end

      _ ->
        add_error(changeset, :beliefs_analyzed, "must be a valid map structure")
    end
  end

  defp validate_confidence_consistency(changeset) do
    overall = get_field(changeset, :overall_confidence)
    coherence = get_field(changeset, :belief_coherence)
    strength = get_field(changeset, :evidence_strength)

    # Validate that confidence metrics are consistent
    if overall && coherence && strength do
      # Overall confidence should not exceed the minimum of coherence and strength
      max_expected = min(coherence, strength)

      # Allow small tolerance
      if overall > max_expected + 0.1 do
        add_error(
          changeset,
          :overall_confidence,
          "overall confidence cannot significantly exceed belief coherence or evidence strength"
        )
      else
        changeset
      end
    else
      changeset
    end
  end
end
