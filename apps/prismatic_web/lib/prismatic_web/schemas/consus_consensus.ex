defmodule PrismaticWeb.Schemas.ConsusConsensus do
  @moduledoc """
  Ecto schema for Consus consensus tracking.

  Stores epistemological consensus results across validation societies
  with unified truth and contradiction resolution.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @consciousness_levels ~w(l1_reaction l2_pattern l3_prediction l4_reflection l5_meta_reflection l6_abstraction l7_transposition l8_epistemic_resonance l9_self_recursive l10_trans_ontological l11_annihilation l12_singularity)a
  @resolution_methods ~w(dialectical_synthesis weighted_average majority_vote expert_override formal_proof)a

  schema "consus_consensus" do
    field(:consensus_domain, :string)
    field(:knowledge_claims, :map)
    field(:unified_truth, :map)
    field(:validation_result, :map)
    field(:confidence, :decimal)
    field(:consciousness_level, Ecto.Enum, values: @consciousness_levels)
    field(:participating_societies, {:array, :string}, default: [])
    field(:contradiction_count, :integer, default: 0)
    field(:resolution_method, Ecto.Enum, values: @resolution_methods)
    field(:consensus_metadata, :map, default: %{})

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(consensus, attrs) do
    consensus
    |> cast(attrs, [
      :consensus_domain,
      :knowledge_claims,
      :unified_truth,
      :validation_result,
      :confidence,
      :consciousness_level,
      :participating_societies,
      :contradiction_count,
      :resolution_method,
      :consensus_metadata
    ])
    |> validate_required([
      :consensus_domain,
      :knowledge_claims,
      :unified_truth,
      :validation_result,
      :confidence,
      :consciousness_level
    ])
    |> validate_inclusion(:consciousness_level, @consciousness_levels)
    |> validate_inclusion(:resolution_method, @resolution_methods)
    |> validate_number(:confidence, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:contradiction_count, greater_than_or_equal_to: 0)
    |> validate_consensus_data_structure()
  end

  @doc """
  Creates a changeset for a new consensus.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new("participating_societies", [])
      |> Map.put_new("contradiction_count", 0)
      |> Map.put_new("consensus_metadata", %{})
      |> Map.put_new("resolution_method", "dialectical_synthesis")

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Creates a consensus for successful unification.
  """
  def success_consensus_changeset(
        domain,
        knowledge_claims,
        unified_truth,
        validation_result,
        confidence,
        consciousness_level,
        societies
      ) do
    attrs = %{
      consensus_domain: domain,
      knowledge_claims: knowledge_claims,
      unified_truth: unified_truth,
      validation_result: validation_result,
      confidence: confidence,
      consciousness_level: consciousness_level,
      participating_societies: societies,
      contradiction_count: 0,
      resolution_method: :dialectical_synthesis,
      consensus_metadata: %{
        unification_timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        unification_method: "consus_synthesis"
      }
    }

    create_changeset(attrs)
  end

  # Private helper functions

  defp validate_consensus_data_structure(changeset) do
    changeset
    |> validate_knowledge_claims_structure()
    |> validate_unified_truth_structure()
    |> validate_societies_list()
  end

  defp validate_knowledge_claims_structure(changeset) do
    case get_field(changeset, :knowledge_claims) do
      nil ->
        changeset

      claims when is_map(claims) ->
        if Map.has_key?(claims, "claims") and is_list(claims["claims"]) do
          changeset
        else
          add_error(changeset, :knowledge_claims, "must contain 'claims' key with list of knowledge claims")
        end

      _ ->
        add_error(changeset, :knowledge_claims, "must be a valid map structure")
    end
  end

  defp validate_unified_truth_structure(changeset) do
    case get_field(changeset, :unified_truth) do
      nil ->
        changeset

      truth when is_map(truth) ->
        required_keys = ["domain", "unified_claims"]
        missing_keys = required_keys -- Map.keys(truth)

        if missing_keys == [] do
          changeset
        else
          add_error(changeset, :unified_truth, "missing required keys: #{Enum.join(missing_keys, ", ")}")
        end

      _ ->
        add_error(changeset, :unified_truth, "must be a valid map structure")
    end
  end

  defp validate_societies_list(changeset) do
    case get_field(changeset, :participating_societies) do
      nil ->
        changeset

      societies when is_list(societies) ->
        if Enum.all?(societies, &is_binary/1) do
          changeset
        else
          add_error(changeset, :participating_societies, "all society IDs must be strings")
        end

      _ ->
        add_error(changeset, :participating_societies, "must be a list of society IDs")
    end
  end
end
