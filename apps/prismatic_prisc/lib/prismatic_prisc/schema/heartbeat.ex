defmodule PrismaticPrisc.Schema.Heartbeat do
  @moduledoc """
  Ecto schema for heartbeat persistence.

  Stores all received heartbeats with cryptographic signatures
  for audit and verification purposes.

  ## Heartbeat Types

  | Type | Weight | Description |
  |------|--------|-------------|
  | `:git_commit` | 1.0 | GPG-signed git commit |
  | `:pgp_email` | 0.9 | PGP-signed email |
  | `:mobile_ping` | 0.7 | Mobile device attestation |
  | `:physical_presence` | 1.0 | Guardian-witnessed presence |
  | `:video_proof` | 0.95 | Video with temporal markers |

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @heartbeat_types [:git_commit, :pgp_email, :mobile_ping, :physical_presence, :video_proof]

  schema "prisc_heartbeats" do
    field(:type, Ecto.Enum, values: @heartbeat_types)
    field(:timestamp, :utc_datetime_usec)
    field(:signature, :binary)
    field(:payload, :map, default: %{})
    field(:weight, :float)

    # Verification
    field(:verified, :boolean, default: false)
    field(:verified_at, :utc_datetime_usec)
    field(:verified_by, {:array, Ecto.Enum}, values: [:linh, :klob, :zadr], default: [])

    # Integrity
    field(:signature_valid, :boolean)
    field(:validation_errors, {:array, :string}, default: [])

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:type, :timestamp, :signature]
  @optional_fields [
    :payload,
    :weight,
    :verified,
    :verified_at,
    :verified_by,
    :signature_valid,
    :validation_errors
  ]

  @doc """
  Creates a changeset for a new heartbeat record.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(heartbeat, attrs) do
    heartbeat
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:type, @heartbeat_types)
    |> set_weight_from_type()
    |> validate_timestamp_freshness()
  end

  @doc """
  Creates a changeset from a Heartbeat struct.
  """
  @spec from_heartbeat_struct(PrismaticPrisc.Heartbeat.t()) :: Ecto.Changeset.t()
  def from_heartbeat_struct(heartbeat) do
    changeset(%__MODULE__{}, %{
      type: heartbeat.type,
      timestamp: heartbeat.timestamp,
      signature: heartbeat.signature,
      payload: heartbeat.payload,
      weight: heartbeat.weight,
      verified_by: heartbeat.verified_by
    })
  end

  @doc """
  Marks heartbeat as verified by a guardian.
  """
  @spec verify_changeset(t(), atom()) :: Ecto.Changeset.t()
  def verify_changeset(heartbeat, guardian) do
    current_verifiers = heartbeat.verified_by || []

    if guardian in current_verifiers do
      changeset(heartbeat, %{})
    else
      changeset(heartbeat, %{
        verified: true,
        verified_at: DateTime.utc_now(),
        verified_by: [guardian | current_verifiers]
      })
    end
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

  defp weight_for_type(:git_commit), do: 1.0
  defp weight_for_type(:physical_presence), do: 1.0
  defp weight_for_type(:video_proof), do: 0.95
  defp weight_for_type(:pgp_email), do: 0.9
  defp weight_for_type(:mobile_ping), do: 0.7
  defp weight_for_type(_), do: 0.5

  defp validate_timestamp_freshness(changeset) do
    timestamp = get_field(changeset, :timestamp)

    if timestamp do
      now = DateTime.utc_now()
      diff = DateTime.diff(now, timestamp, :second)

      cond do
        diff < 0 ->
          add_error(changeset, :timestamp, "cannot be in the future")

        diff > 3600 ->
          add_error(changeset, :timestamp, "heartbeat is too old (> 1 hour)")

        true ->
          changeset
      end
    else
      changeset
    end
  end
end
