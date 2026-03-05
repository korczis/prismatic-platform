defmodule PrismaticCrisis.Schemas.Negotiation do
  @moduledoc """
  Schema for negotiation simulation sessions stored in PostgreSQL.

  Tracks the lifecycle of a negotiation training exercise including opponent
  profiling, available techniques, cultural factors, round progression, and
  the full history of negotiation exchanges. Negotiations can be standalone
  or linked to a crisis exercise.

  ## Fields

  - `id` - UUID primary key
  - `exercise_id` - Optional foreign key to a parent Exercise
  - `user_id` - Identifier of the user running the negotiation
  - `negotiation_type` - Type of negotiation (business_contract, hostage_situation, etc.)
  - `status` - Session lifecycle status
  - `total_rounds` - Maximum number of negotiation rounds
  - `current_round` - Current round number
  - `time_limit_seconds` - Time limit for the entire negotiation
  - `opponent_profile` - AI opponent configuration and personality traits
  - `available_techniques` - List of negotiation techniques available to the user
  - `cultural_factors` - Cultural context factors influencing negotiation dynamics
  - `relationship_score` - Current relationship/rapport score with opponent
  - `outcome` - Final negotiation outcome when concluded
  - `negotiation_history` - Array of round-by-round exchange records
  - `metadata` - Additional negotiation metadata
  - `started_at` - When the negotiation session started
  - `concluded_at` - When the negotiation was concluded

  ## Associations

  - `belongs_to :exercise` - Optional parent exercise
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type status :: :pending | :active | :paused | :concluded | :abandoned
  @type outcome :: :success | :partial_success | :failure | :deadlock | :walkaway

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          exercise_id: Ecto.UUID.t() | nil,
          user_id: String.t(),
          negotiation_type: String.t(),
          status: String.t(),
          total_rounds: pos_integer(),
          current_round: non_neg_integer(),
          time_limit_seconds: non_neg_integer() | nil,
          opponent_profile: map(),
          available_techniques: [String.t()],
          cultural_factors: [String.t()],
          relationship_score: number(),
          outcome: String.t() | nil,
          negotiation_history: [map()],
          metadata: map(),
          started_at: DateTime.t() | nil,
          concluded_at: DateTime.t() | nil,
          exercise: PrismaticCrisis.Schemas.Exercise.t() | nil | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_statuses ~w(pending active paused concluded abandoned)
  @valid_outcomes ~w(success partial_success failure deadlock walkaway)

  schema "crisis_negotiations" do
    field :user_id, :string
    field :negotiation_type, :string
    field :status, :string, default: "active"
    field :total_rounds, :integer
    field :current_round, :integer, default: 0
    field :time_limit_seconds, :integer
    field :opponent_profile, :map, default: %{}
    field :available_techniques, {:array, :string}, default: []
    field :cultural_factors, {:array, :string}, default: []
    field :relationship_score, :float, default: 50.0
    field :outcome, :string
    field :negotiation_history, {:array, :map}, default: []
    field :metadata, :map, default: %{}
    field :started_at, :utc_datetime
    field :concluded_at, :utc_datetime

    belongs_to :exercise, PrismaticCrisis.Schemas.Exercise

    timestamps(type: :utc_datetime)
  end

  @required_fields [:user_id, :negotiation_type, :total_rounds]
  @optional_fields [
    :exercise_id,
    :status,
    :current_round,
    :time_limit_seconds,
    :opponent_profile,
    :available_techniques,
    :cultural_factors,
    :relationship_score,
    :outcome,
    :negotiation_history,
    :metadata,
    :started_at,
    :concluded_at
  ]

  @doc """
  Creates a changeset for a Negotiation session.

  ## Validations

  - `user_id` - Required
  - `negotiation_type` - Required
  - `total_rounds` - Required, must be > 0
  - `status` - Must be one of: #{Enum.join(@valid_statuses, ", ")}
  - `outcome` - Must be one of: #{Enum.join(@valid_outcomes, ", ")}
  - `relationship_score` - Between 0 and 100
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(negotiation, attrs) do
    negotiation
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_inclusion(:outcome, @valid_outcomes)
    |> validate_number(:total_rounds, greater_than: 0)
    |> validate_number(:current_round, greater_than_or_equal_to: 0)
    |> validate_number(:relationship_score,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> foreign_key_constraint(:exercise_id)
  end

  @doc """
  Creates an update changeset for mutable negotiation state fields.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(negotiation, attrs) do
    negotiation
    |> cast(attrs, [
      :status,
      :current_round,
      :relationship_score,
      :outcome,
      :negotiation_history,
      :metadata,
      :concluded_at
    ])
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_inclusion(:outcome, @valid_outcomes)
    |> validate_number(:current_round, greater_than_or_equal_to: 0)
    |> validate_number(:relationship_score,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
  end
end
