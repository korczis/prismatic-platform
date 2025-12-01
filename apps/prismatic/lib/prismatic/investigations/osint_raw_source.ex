defmodule Prismatic.Investigations.OsintRawSource do
  @moduledoc """
  Schema for storing raw OSINT data responses.

  Provides audit trail and forensic layer for all external OSINT data fetched
  during investigations. Raw responses are stored exactly as received from
  external APIs for debugging, compliance, and data integrity verification.

  ## Fields

    * `:case_id` - Foreign key to investigation case
    * `:source` - OSINT source identifier (e.g., "ares", "google", "linkedin")
    * `:request_params` - Parameters used for the OSINT request (JSONB)
    * `:raw_payload` - Complete raw response from the source (JSONB)
    * `:fetched_at` - Timestamp when data was fetched
    * `:payload_hash` - SHA256 hash of payload for deduplication (optional)

  ## Examples

      # Create raw source record
      %OsintRawSource{}
      |> OsintRawSource.changeset(%{
        case_id: case.id,
        source: "ares",
        request_params: %{ico: "12345678"},
        raw_payload: ares_response,
        fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })
      |> Repo.insert()
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Investigations.Case

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          case_id: Ecto.UUID.t(),
          source: String.t(),
          request_params: map(),
          raw_payload: map(),
          fetched_at: DateTime.t(),
          payload_hash: String.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "osint_raw_sources" do
    belongs_to :case, Case

    field :source, :string
    field :request_params, :map
    field :raw_payload, :map
    field :fetched_at, :utc_datetime
    field :payload_hash, :string

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating/updating OSINT raw source records.

  ## Required Fields
    * `:case_id` - Investigation case ID
    * `:source` - Source identifier
    * `:raw_payload` - Raw response data
    * `:fetched_at` - Fetch timestamp

  ## Optional Fields
    * `:request_params` - Request parameters (defaults to empty map)
    * `:payload_hash` - Payload hash for deduplication
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(raw_source, attrs) do
    raw_source
    |> cast(attrs, [
      :case_id,
      :source,
      :request_params,
      :raw_payload,
      :fetched_at,
      :payload_hash
    ])
    |> validate_required([:case_id, :source, :raw_payload, :fetched_at])
    |> validate_source_format()
    |> maybe_generate_payload_hash()
    |> foreign_key_constraint(:case_id)
  end

  # Private Functions

  defp validate_source_format(changeset) do
    changeset
    |> validate_length(:source, min: 2, max: 50)
    |> validate_format(:source, ~r/^[a-z0-9_-]+$/,
      message: "must be lowercase alphanumeric with hyphens or underscores"
    )
  end

  defp maybe_generate_payload_hash(changeset) do
    case get_change(changeset, :payload_hash) do
      nil ->
        # Auto-generate hash if not provided
        case get_change(changeset, :raw_payload) do
          nil ->
            changeset

          payload ->
            hash = generate_payload_hash(payload)
            put_change(changeset, :payload_hash, hash)
        end

      _existing_hash ->
        changeset
    end
  end

  defp generate_payload_hash(payload) when is_map(payload) do
    payload
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end
end
