defmodule PrismaticWeb.Accounts.AuditEvent do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  schema "audit_events" do
    field(:action, :string)
    field(:subject_type, :string)
    field(:subject_id, :integer)
    field(:meta, :map, default: %{})

    belongs_to(:actor, PrismaticWeb.Accounts.User)

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(audit_event, attrs) do
    audit_event
    |> cast(attrs, [:action, :subject_type, :subject_id, :meta, :actor_id])
    |> validate_required([:action])
  end
end
