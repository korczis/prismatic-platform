defmodule PrismaticClaude.SessionContext.Metadata do
  @moduledoc """
  Session-context metadata schema — placeholder, not yet persisted.

  Defines the queryable shape of a session-context record used by
  `PrismaticClaude.SessionContext.QueryEngine` and its fluent `Query` builder.
  An `Ecto.Schema` is declared so that `Ecto.Query` expressions (`from(s in Metadata)`,
  `field(s, ...)`) compile against a real `__schema__/1` surface.

  This uses `embedded_schema` rather than a table-backed `schema` because the
  backing store (`PrismaticClaude.Repo`) is itself a placeholder that never
  executes queries — there is no migration, table, or adapter behind it yet.
  When real persistence is implemented, replace `embedded_schema` with a
  table-backed `schema "session_context_metadata"` and wire up a configured repo.
  """

  use Ecto.Schema

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: false}
  embedded_schema do
    field :agent, :string
    field :mission, :string
    field :status, :string
    field :tags, {:array, :string}, default: []
    field :files_modified, {:array, :string}, default: []
    field :files_created, {:array, :string}, default: []
    field :quality_metrics, :map
    field :created_at, :utc_datetime
    field :updated_at, :utc_datetime
  end
end
