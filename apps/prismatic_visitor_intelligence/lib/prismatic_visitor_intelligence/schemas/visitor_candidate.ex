defmodule PrismaticVisitorIntelligence.Schemas.VisitorCandidate do
  @moduledoc """
  Ecto schema for visitor candidates - potential identities inferred from enrichment.

  Stores identified individuals (SafeCandidate) with epistemic confidence scoring.
  Supports multiple candidates per session with varying confidence levels.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticVisitorIntelligence.Schemas.VisitorSession

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "visitor_candidates" do
    field :session_id, :binary_id
    field :email, :string
    field :name, :string
    field :title, :string
    field :confidence, :float
    field :source_provider, :string
    field :match_score, :decimal  # NEW: Score from CandidateScorer

    # Epistemic metadata
    field :epistemic_state, :string, default: "candidate"  # candidate, verified, rejected
    field :reasoning, :map, default: %{}
    field :metadata, :map, default: %{}

    belongs_to :visitor_session, VisitorSession,
               foreign_key: :session_id,
               references: :session_id,
               define_field: false

    timestamps(type: :utc_datetime)
  end

  @required_fields [:session_id, :email, :confidence, :source_provider]
  @optional_fields [:name, :title, :match_score, :epistemic_state, :reasoning, :metadata]

  @doc """
  Creates a changeset for a new visitor candidate.
  """
  def changeset(candidate, attrs) do
    candidate
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must have the @ sign and no spaces")
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_inclusion(:epistemic_state, ["candidate", "verified", "rejected"])
    |> foreign_key_constraint(:session_id)
    |> unique_constraint([:session_id, :email], name: :visitor_candidates_session_email_index)
  end

  @doc """
  Updates the epistemic state of a candidate.
  """
  def update_epistemic_changeset(candidate, attrs) do
    candidate
    |> cast(attrs, [:epistemic_state, :confidence, :reasoning])
    |> validate_inclusion(:epistemic_state, ["candidate", "verified", "rejected"])
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  end

  # Query helpers

  @doc """
  Returns high-confidence candidates.
  """
  def high_confidence_query(threshold \\ 0.8) do
    import Ecto.Query

    from(c in __MODULE__,
      where: c.confidence >= ^threshold and c.epistemic_state != "rejected",
      order_by: [desc: c.confidence]
    )
  end

  @doc """
  Returns verified candidates only.
  """
  def verified_query do
    import Ecto.Query

    from(c in __MODULE__,
      where: c.epistemic_state == "verified",
      order_by: [desc: c.confidence]
    )
  end

  @doc """
  Returns candidates for a specific session.
  """
  def session_candidates_query(session_id) do
    import Ecto.Query

    from(c in __MODULE__,
      where: c.session_id == ^session_id,
      order_by: [desc: c.confidence]
    )
  end

  @doc """
  Returns top scored candidates for a session.
  Orders by match_score first, then confidence.
  """
  def top_scored_candidates_query(session_id, limit \\ 10) do
    import Ecto.Query

    from(c in __MODULE__,
      where: c.session_id == ^session_id,
      where: not is_nil(c.match_score),
      order_by: [desc: c.match_score, desc: c.confidence],
      limit: ^limit
    )
  end
end