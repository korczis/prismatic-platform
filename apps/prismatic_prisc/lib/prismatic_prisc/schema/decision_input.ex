defmodule PrismaticPrisc.Schema.DecisionInput do
  @moduledoc """
  Ecto schema for decision input persistence.

  Stores all signals contributing to life/death determination
  with weights and evidence chains.

  ## Input Types and Weights

  | Type | Weight | Description |
  |------|--------|-------------|
  | `:official_record` | 1.0 | Death certificate, hospital records |
  | `:obituary_detection` | 0.9 | Automated news/obituary scan |
  | `:family_contact` | 0.85 | Pre-registered family report |
  | `:guardian_report` | 0.8 | Guardian-provided information |
  | `:employer_notification` | 0.7 | Workplace report |
  | `:social_silence` | 0.3 | No social media activity |
  | `:email_bounce` | 0.2 | Known addresses bouncing |

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @input_types [
    :official_record,
    :obituary_detection,
    :family_contact,
    :guardian_report,
    :employer_notification,
    :social_silence,
    :email_bounce
  ]

  schema "prisc_decision_inputs" do
    field(:type, Ecto.Enum, values: @input_types)
    field(:death_probability, :float)
    field(:weight, :float)
    field(:source, :string)
    field(:evidence, :map, default: %{})
    field(:received_at, :utc_datetime_usec)

    # Verification
    field(:verified, :boolean, default: false)
    field(:verified_by, {:array, Ecto.Enum}, values: [:linh, :klob, :zadr], default: [])
    field(:verified_at, :utc_datetime_usec)

    # Processing
    field(:processed, :boolean, default: false)
    field(:contributed_to_score, :float)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:type, :death_probability, :received_at]
  @optional_fields [
    :weight,
    :source,
    :evidence,
    :verified,
    :verified_by,
    :verified_at,
    :processed,
    :contributed_to_score
  ]

  @doc """
  Creates a changeset for a new decision input.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(input, attrs) do
    input
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:type, @input_types)
    |> validate_number(:death_probability,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> set_weight_from_type()
  end

  @doc """
  Creates a changeset from a DecisionInput struct.
  """
  @spec from_decision_input_struct(PrismaticPrisc.DecisionInput.t()) :: Ecto.Changeset.t()
  def from_decision_input_struct(input) do
    changeset(%__MODULE__{}, %{
      type: input.type,
      death_probability: input.death_probability,
      weight: input.weight,
      source: input.source,
      evidence: input.evidence,
      verified_by: input.verified_by,
      received_at: input.received_at
    })
  end

  @doc """
  Marks input as verified by guardian.
  """
  @spec verify_changeset(t(), atom()) :: Ecto.Changeset.t()
  def verify_changeset(input, guardian) do
    current_verifiers = input.verified_by || []

    if guardian in current_verifiers do
      changeset(input, %{})
    else
      changeset(input, %{
        verified: true,
        verified_at: DateTime.utc_now(),
        verified_by: [guardian | current_verifiers]
      })
    end
  end

  @doc """
  Marks input as processed with contribution score.
  """
  @spec process_changeset(t(), float()) :: Ecto.Changeset.t()
  def process_changeset(input, contribution) do
    changeset(input, %{
      processed: true,
      contributed_to_score: contribution
    })
  end

  # Private functions

  defp set_weight_from_type(changeset) do
    case get_field(changeset, :type) do
      nil ->
        changeset

      type ->
        weight = weight_for_type(type)
        put_change(changeset, :weight, weight)
    end
  end

  defp weight_for_type(:official_record), do: 1.0
  defp weight_for_type(:obituary_detection), do: 0.9
  defp weight_for_type(:family_contact), do: 0.85
  defp weight_for_type(:guardian_report), do: 0.8
  defp weight_for_type(:employer_notification), do: 0.7
  defp weight_for_type(:social_silence), do: 0.3
  defp weight_for_type(:email_bounce), do: 0.2
  defp weight_for_type(_), do: 0.5
end
