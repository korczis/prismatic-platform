defmodule Prismatic.OSINT.DDFinding do
  @moduledoc """
  Ecto schema for Due Diligence investigation findings.

  Stores individual findings from OSINT providers with full metadata.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.OSINT.{DDFinding, DDInvestigation}
  alias Prismatic.Repo

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "dd_findings" do
    field :investigation_id, :string
    field :finding_id, :string
    field :title, :string
    field :category, :string
    field :risk_level, :string
    field :confidence, :float
    field :snippet, :string
    field :source_ref, :string
    field :metadata, :map, default: %{}

    belongs_to :investigation, DDInvestigation,
      foreign_key: :investigation_id,
      references: :investigation_id,
      type: :string,
      define_field: false

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a finding in the database.

  ## Examples

      iex> create_finding("inv123", finding)
      {:ok, %DDFinding{}}
  """
  @spec create_finding(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_finding(investigation_id, %{} = finding) do
    %DDFinding{}
    |> changeset(%{
      investigation_id: investigation_id,
      finding_id: finding.id,
      title: finding.title,
      category: to_string(finding.category),
      risk_level: to_string(finding.risk_level),
      confidence: finding.confidence,
      snippet: finding.snippet,
      source_ref: finding.source_ref,
      metadata: finding.metadata || %{}
    })
    |> Repo.insert()
  end

  @doc """
  Batch inserts multiple findings for an investigation.
  """
  @spec create_findings(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_findings(investigation_id, findings) when is_list(findings) do
    Enum.each(findings, fn finding ->
      create_finding(investigation_id, finding)
    end)

    {:ok, length(findings)}
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(finding, attrs) do
    finding
    |> cast(attrs, [
      :investigation_id,
      :finding_id,
      :title,
      :category,
      :risk_level,
      :confidence,
      :snippet,
      :source_ref,
      :metadata
    ])
    |> validate_required([
      :investigation_id,
      :finding_id,
      :title,
      :category,
      :risk_level,
      :confidence
    ])
    |> validate_inclusion(:category, [
      "identity",
      "legal",
      "financial",
      "reputation",
      "technical",
      "relationships",
      "activity"
    ])
    |> validate_inclusion(:risk_level, ["low", "medium", "high", "critical"])
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> unique_constraint(:finding_id)
  end
end
