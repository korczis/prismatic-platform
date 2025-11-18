defmodule PrismaticWeb.Schemas.ErrorTrackerError do
  @moduledoc """
  Ecto schema for error_tracker_errors table.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @derive {Phoenix.Param, key: :id}
  schema "error_tracker_errors" do
    field(:message, :string)
    field(:stacktrace, :string)
    field(:source, :string)
    field(:context, :map)
    field(:occurred_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)

    @doc false
    @spec changeset(term(), term()) :: term()
    def changeset(error_tracker_error, attrs) do
      error_tracker_error
      |> cast(attrs, [:message, :stacktrace, :source, :context, :occurred_at])
      |> validate_required([:message, :occurred_at])
    end
  end
end
