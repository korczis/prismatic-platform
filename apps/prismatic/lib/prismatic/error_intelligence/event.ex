# KNOW:INTERNAL - Internal infrastructure schema
defmodule Prismatic.ErrorIntelligence.Event do
  @moduledoc """
  Ecto schema for raw frontend/runtime error events.

  Each event represents a single error occurrence captured from the browser,
  service worker, LiveView hook, or network layer. Events are grouped into
  incidents via their fingerprint.

  ## Fields

  - `fingerprint` - SHA-256 hash for deduplication/grouping
  - `source` - Error source classification
  - `message` - Error message (redacted)
  - `stack` - Stack trace (redacted)
  - `file` / `line` / `column` - Source location
  - `route` - Page route where error occurred
  - `url` - Full URL (redacted)
  - `context` - JSONB with all additional metadata (viewport, user agent, etc.)
  - `severity` - Classified severity level
  - `probable_cause` - Classified probable root cause
  - `occurred_at` - When the error occurred
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime]

  # Single source of truth for the canonical Finding source classification
  # (ADR-025 D4a). Reuses the list defined on Incident to avoid drift between
  # the two schemas, which must always agree.
  @source_values Prismatic.ErrorIntelligence.Incident.source_values()

  schema "error_intelligence_events" do
    field :fingerprint, :string
    field :source, Ecto.Enum, values: @source_values
    field :message, :string
    field :stack, :string
    field :file, :string
    field :line, :integer
    field :column, :integer
    field :route, :string
    field :url, :string
    field :severity, Ecto.Enum, values: [:critical, :high, :medium, :low, :noisy]
    field :probable_cause, :string
    field :context, :map, default: %{}
    field :occurred_at, :utc_datetime

    belongs_to :incident, Prismatic.ErrorIntelligence.Incident

    timestamps()
  end

  @required_fields ~w(fingerprint source message severity probable_cause occurred_at)a
  @optional_fields ~w(stack file line column route url context incident_id)a

  @doc false
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:message, max: 4096)
    |> validate_length(:stack, max: 16_384)
    |> validate_length(:fingerprint, is: 64)
    |> foreign_key_constraint(:incident_id)
  end
end
