defmodule PrismaticDd.Schemas.EvidenceItem do
  @moduledoc """
  Ecto schema for structured evidence items in the decision engine.

  Each evidence item is a discrete piece of information with explicit
  provenance, reliability assessment, and directional impact on hypotheses.

  ## Categories

  Evidence is classified into categories matching the scoring dimensions:
  - `legal` - Legal/compliance findings
  - `financial` - Financial/operational data
  - `integrity` - Integrity/transparency signals
  - `reputation` - Reputational information
  - `technical` - Technical/infrastructure data
  - `relationships` - Relationship/network data
  - `general` - General intelligence

  ## Direction

  Each evidence item has a direction indicating its impact:
  - `positive` - Supports a favorable assessment
  - `negative` - Indicates risk or concern
  - `neutral` - Informational, no directional bias
  - `contradictory` - Conflicts with other evidence
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @categories ~w(legal financial integrity reputation technical relationships general)
  @source_types ~w(manual osint_finding investigation document public_record stakeholder_input system)
  @directions ~w(positive negative neutral contradictory)

  schema "dd_evidence_items" do
    field :title, :string
    field :content, :string
    field :category, :string
    field :source_type, :string, default: "manual"
    field :source_ref, :string
    field :reliability, :float, default: 0.5
    field :direction, :string, default: "neutral"
    field :finding_id, Ecto.UUID
    field :metadata, :map, default: %{}

    belongs_to :decision_case, PrismaticDd.Schemas.DecisionCase

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(title category decision_case_id)a
  @optional_fields ~w(content source_type source_ref reliability direction finding_id metadata)a

  @doc """
  Changeset for creating or updating an evidence item.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(evidence, attrs) do
    evidence
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:category, @categories)
    |> validate_inclusion(:source_type, @source_types)
    |> validate_inclusion(:direction, @directions)
    |> validate_number(:reliability, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_length(:title, min: 1, max: 500)
    |> foreign_key_constraint(:decision_case_id)
  end

  @doc """
  Creates an evidence item from an existing DD FindingRecord.
  """
  @spec from_finding(map(), Ecto.UUID.t()) :: Ecto.Changeset.t()
  def from_finding(finding, decision_case_id) do
    direction =
      case Map.get(finding, :risk_level) || Map.get(finding, "risk_level") do
        level when level in ["high", "critical", :high, :critical] -> "negative"
        level when level in ["medium", :medium] -> "neutral"
        _ -> "positive"
      end

    category = normalize_category(Map.get(finding, :category) || Map.get(finding, "category"))

    attrs = %{
      decision_case_id: decision_case_id,
      title: Map.get(finding, :title) || Map.get(finding, "title") || "Untitled finding",
      content: Map.get(finding, :snippet) || Map.get(finding, "snippet"),
      category: category,
      source_type: "osint_finding",
      source_ref: Map.get(finding, :source_ref) || Map.get(finding, "source_ref"),
      reliability: normalize_confidence(Map.get(finding, :confidence) || Map.get(finding, "confidence")),
      direction: direction,
      finding_id: Map.get(finding, :id) || Map.get(finding, "id"),
      metadata: %{
        "original_category" => to_string(Map.get(finding, :category) || ""),
        "original_risk_level" => to_string(Map.get(finding, :risk_level) || ""),
        "source_module" => to_string(Map.get(finding, :source_module) || "")
      }
    }

    changeset(%__MODULE__{}, attrs)
  end

  @doc """
  Returns valid categories.
  """
  @spec categories() :: [String.t()]
  def categories, do: @categories

  @doc """
  Returns valid directions.
  """
  @spec directions() :: [String.t()]
  def directions, do: @directions

  defp normalize_category(cat) when is_atom(cat), do: normalize_category(to_string(cat))
  defp normalize_category(cat) when cat in @categories, do: cat

  defp normalize_category(cat) when is_binary(cat) do
    mapping = %{
      "identity" => "general",
      "activity" => "general",
      "reputation" => "reputation"
    }

    Map.get(mapping, cat, "general")
  end

  defp normalize_category(_), do: "general"

  defp normalize_confidence(nil), do: 0.5
  defp normalize_confidence(c) when is_float(c) and c >= 0.0 and c <= 1.0, do: c
  defp normalize_confidence(c) when is_integer(c), do: min(max(c / 100.0, 0.0), 1.0)
  defp normalize_confidence(_), do: 0.5
end
