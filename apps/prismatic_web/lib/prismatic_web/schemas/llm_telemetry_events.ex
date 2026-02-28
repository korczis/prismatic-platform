defmodule PrismaticWeb.Schemas.LlmTelemetryEvents do
  @moduledoc """
  Schema for LLM Telemetry Events - performance and operational metrics.

  Telemetry events track performance metrics, errors, and operational
  data for LLM operations, enabling comprehensive monitoring and optimization.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmTurns

  @type t :: %__MODULE__{
          id: String.t(),
          turn_id: String.t() | nil,
          name: String.t(),
          dims: map(),
          ms: integer(),
          turn: LlmTurns.t() | nil,
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :turn]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_telemetry_events" do
    field(:name, :string)
    field(:dims, :map, default: %{})
    field(:ms, :integer)

    belongs_to(:turn, LlmTurns)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a telemetry event.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, [:turn_id, :name, :dims, :ms])
    |> validate_required([:name, :ms])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_number(:ms, greater_than_or_equal_to: 0)
    |> validate_event_name()
    |> validate_dims()
    |> foreign_key_constraint(:turn_id)
  end

  defp validate_event_name(changeset) do
    validate_change(changeset, :name, fn :name, name ->
      if name =~ ~r/^[a-z0-9._-]+$/ do
        []
      else
        [name: "must contain only lowercase letters, numbers, dots, underscores, and hyphens"]
      end
    end)
  end

  defp validate_dims(changeset) do
    validate_change(changeset, :dims, fn :dims, dims ->
      case dims do
        %{} -> []
        _ -> [dims: "must be a map"]
      end
    end)
  end
end
