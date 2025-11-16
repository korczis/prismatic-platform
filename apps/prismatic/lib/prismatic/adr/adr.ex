defmodule Prismatic.ADR.ADR do
  @moduledoc """
  Ecto schema for Architecture Decision Records (ADRs).

  Tracks ADR metadata, status, and decision impact.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type status :: :proposed | :accepted | :deprecated | :superseded | :rejected | :draft
  @type category ::
          :security
          | :performance
          | :architecture
          | :infrastructure
          | :quality
          | :observability
          | :deployment
          | :development
          | :ai_ml
          | :integration
          | :other

  @type impact :: :critical | :high | :medium | :low

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          number: integer(),
          title: String.t(),
          status: status(),
          category: category(),
          impact: impact(),
          file_path: String.t() | nil,
          authors: [String.t()],
          reviewers: [String.t()] | nil,
          summary: String.t() | nil,
          content: String.t() | nil,
          tags: [String.t()],
          decision_date: Date.t() | nil,
          implementation_date: Date.t() | nil,
          review_date: Date.t() | nil,
          supersedes_id: binary() | nil,
          superseded_by_id: binary() | nil,
          code_impact_score: float() | nil,
          implementation_cost: integer() | nil,
          roi_estimate: float() | nil,
          related_agent_ids: [String.t()],
          related_command_ids: [String.t()],
          affected_modules: [String.t()],
          metadata: map(),
          decision_impacts: [Prismatic.ADR.DecisionImpact.t()] | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "adrs" do
    has_many :decision_impacts, Prismatic.ADR.DecisionImpact
    field :number, :integer
    field :title, :string

    field :status, Ecto.Enum,
      values: [:proposed, :accepted, :deprecated, :superseded, :rejected, :draft]

    field :category, Ecto.Enum,
      values: [
        :security,
        :performance,
        :architecture,
        :infrastructure,
        :quality,
        :observability,
        :deployment,
        :development,
        :ai_ml,
        :integration,
        :other
      ]

    field :impact, Ecto.Enum, values: [:critical, :high, :medium, :low]
    field :file_path, :string
    field :authors, {:array, :string}
    field :reviewers, {:array, :string}
    field :summary, :string
    field :content, :string
    field :tags, {:array, :string}, default: []

    # Decision tracking
    field :decision_date, :date
    field :implementation_date, :date
    field :review_date, :date

    # Relationships
    field :supersedes_id, :binary_id
    field :superseded_by_id, :binary_id

    # Metrics
    field :code_impact_score, :float
    field :implementation_cost, :integer
    field :roi_estimate, :float

    # Cross-references
    field :related_agent_ids, {:array, :string}, default: []
    field :related_command_ids, {:array, :string}, default: []
    field :affected_modules, {:array, :string}, default: []

    # Metadata
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating a new ADR.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(adr, attrs) do
    adr
    |> cast(attrs, [
      :number,
      :title,
      :status,
      :category,
      :impact,
      :file_path,
      :authors,
      :reviewers,
      :summary,
      :content,
      :tags,
      :decision_date,
      :implementation_date,
      :review_date,
      :supersedes_id,
      :superseded_by_id,
      :code_impact_score,
      :implementation_cost,
      :roi_estimate,
      :related_agent_ids,
      :related_command_ids,
      :affected_modules,
      :metadata
    ])
    |> validate_required([:number, :title, :status, :category, :impact, :file_path])
    |> validate_number(:number, greater_than: 0)
    |> validate_length(:title, min: 10, max: 200)
    |> validate_number(:code_impact_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_number(:roi_estimate, greater_than_or_equal_to: 0.0)
    |> unique_constraint(:number)
    |> unique_constraint(:file_path)
  end

  @doc """
  Update changeset for editing existing ADR.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(adr, attrs) do
    adr
    |> cast(attrs, [
      :status,
      :reviewers,
      :summary,
      :content,
      :tags,
      :review_date,
      :superseded_by_id,
      :code_impact_score,
      :implementation_cost,
      :roi_estimate,
      :related_agent_ids,
      :related_command_ids,
      :affected_modules,
      :metadata
    ])
    |> validate_required([:status])
  end

  @doc """
  Status transition validation.
  """
  @spec can_transition?(status(), status()) :: boolean()
  def can_transition?(from, to) do
    case {from, to} do
      # Draft can go anywhere
      {:draft, _} -> true
      # Proposed can be accepted, rejected, or back to draft
      {:proposed, :accepted} -> true
      {:proposed, :rejected} -> true
      {:proposed, :draft} -> true
      # Accepted can be deprecated or superseded
      {:accepted, :deprecated} -> true
      {:accepted, :superseded} -> true
      # Deprecated can be superseded
      {:deprecated, :superseded} -> true
      # No other transitions allowed
      _ -> false
    end
  end

  @doc """
  Calculate overall completeness score (0-100).
  """
  @spec completeness_score(t()) :: integer()
  def completeness_score(adr) do
    _total_weight = 100
    score = 0

    score = score + if adr.title && String.length(adr.title) >= 10, do: 10, else: 0
    score = score + if adr.summary && String.length(adr.summary) >= 50, do: 15, else: 0
    score = score + if adr.content && String.length(adr.content) >= 500, do: 20, else: 0
    score = score + if adr.authors && length(adr.authors) > 0, do: 5, else: 0
    score = score + if adr.reviewers && length(adr.reviewers) > 0, do: 5, else: 0
    score = score + if adr.decision_date, do: 10, else: 0
    score = score + if adr.affected_modules && length(adr.affected_modules) > 0, do: 10, else: 0
    score = score + if adr.code_impact_score, do: 10, else: 0
    score = score + if adr.tags && length(adr.tags) > 0, do: 5, else: 0
    score = score + if adr.metadata && map_size(adr.metadata) > 0, do: 10, else: 0

    score
  end

  @doc """
  Get emoji for status.
  """
  @spec status_emoji(status()) :: String.t()
  def status_emoji(:proposed), do: "📝"
  def status_emoji(:accepted), do: "✅"
  def status_emoji(:deprecated), do: "⚠️"
  def status_emoji(:superseded), do: "🔄"
  def status_emoji(:rejected), do: "❌"
  def status_emoji(:draft), do: "📄"

  @doc """
  Get emoji for impact.
  """
  @spec impact_emoji(impact()) :: String.t()
  def impact_emoji(:critical), do: "🔴"
  def impact_emoji(:high), do: "🟡"
  def impact_emoji(:medium), do: "🟢"
  def impact_emoji(:low), do: "⚪"
end
