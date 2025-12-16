defmodule PrismaticVisitorIntelligence.Schemas.VisitorInference do
  @moduledoc """
  Ecto schema for visitor inferences - behavioral and intent analysis.

  Stores epistemic inferences about visitor behavior, role, and intent.
  Uses EpistemicGuard for confidence thresholds and abstention states.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticVisitorIntelligence.Schemas.VisitorSession

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "visitor_inferences" do
    field :session_id, :binary_id

    # Core inferences
    field :primary_role, :string  # executive, manager, engineer, researcher, etc.
    field :decision_authority, :string  # decision_maker, influencer, evaluator, end_user
    field :technical_depth, :string  # highly_technical, moderately_technical, business_focused
    field :buying_stage, :string  # awareness, consideration, decision, evaluation
    field :engagement_level, :string  # high, medium, low

    # Confidence and epistemic metadata
    field :confidence, :float
    field :abstention_reason, :string  # insufficient_data, contradictory_signals, low_confidence
    field :reasoning, :map, default: %{}

    # Behavioral signals
    field :behavioral_signals, :map, default: %{}
    field :content_preferences, {:array, :string}, default: []
    field :interaction_patterns, :map, default: %{}

    # Metadata
    field :metadata, :map, default: %{}
    field :model_version, :string, default: "1.0.0"
    field :inference_timestamp, :utc_datetime

    belongs_to :visitor_session, VisitorSession,
               foreign_key: :session_id,
               references: :session_id,
               define_field: false

    timestamps(type: :utc_datetime)
  end

  @required_fields [:session_id, :confidence]
  @optional_fields [
    :primary_role,
    :decision_authority,
    :technical_depth,
    :buying_stage,
    :engagement_level,
    :abstention_reason,
    :reasoning,
    :behavioral_signals,
    :content_preferences,
    :interaction_patterns,
    :metadata,
    :model_version,
    :inference_timestamp
  ]

  @doc """
  Creates a changeset for a new visitor inference.
  """
  def changeset(inference, attrs) do
    inference
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_inclusion(:primary_role, [
      "executive", "manager", "engineer", "researcher",
      "analyst", "consultant", "sales", "marketing", "other", nil
    ])
    |> validate_inclusion(:decision_authority, [
      "decision_maker", "influencer", "evaluator", "end_user",
      "champion", "blocker", "unknown", nil
    ])
    |> validate_inclusion(:technical_depth, [
      "highly_technical", "moderately_technical", "business_focused",
      "mixed", "unknown", nil
    ])
    |> validate_inclusion(:buying_stage, [
      "awareness", "consideration", "decision", "evaluation",
      "post_purchase", "churned", "unknown", nil
    ])
    |> validate_inclusion(:engagement_level, [
      "high", "medium", "low", "minimal", nil
    ])
    |> foreign_key_constraint(:session_id)
    |> put_inference_timestamp()
  end

  @doc """
  Creates an abstention changeset when inference cannot be made.
  """
  def abstention_changeset(inference, attrs) do
    inference
    |> cast(attrs, [:session_id, :confidence, :abstention_reason, :reasoning, :metadata])
    |> validate_required([:session_id, :confidence, :abstention_reason])
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than: 0.5)
    |> validate_inclusion(:abstention_reason, [
      "insufficient_data",
      "contradictory_signals",
      "low_confidence",
      "new_pattern",
      "system_error"
    ])
    |> foreign_key_constraint(:session_id)
    |> put_inference_timestamp()
  end

  # Private helpers

  defp put_inference_timestamp(changeset) do
    put_change(changeset, :inference_timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  # Query helpers

  @doc """
  Returns high-confidence inferences.
  """
  def high_confidence_query(threshold \\ 0.7) do
    import Ecto.Query

    from(i in __MODULE__,
      where: i.confidence >= ^threshold and is_nil(i.abstention_reason),
      order_by: [desc: i.confidence]
    )
  end

  @doc """
  Returns decision makers and influencers.
  """
  def decision_makers_query do
    import Ecto.Query

    from(i in __MODULE__,
      where: i.decision_authority in ["decision_maker", "influencer", "champion"],
      order_by: [desc: i.confidence]
    )
  end

  @doc """
  Returns inferences for a specific session.
  """
  def session_inferences_query(session_id) do
    import Ecto.Query

    from(i in __MODULE__,
      where: i.session_id == ^session_id,
      order_by: [desc: i.inference_timestamp]
    )
  end

  @doc """
  Returns abstentions for analysis.
  """
  def abstentions_query do
    import Ecto.Query

    from(i in __MODULE__,
      where: not is_nil(i.abstention_reason),
      order_by: [desc: i.inserted_at]
    )
  end
end