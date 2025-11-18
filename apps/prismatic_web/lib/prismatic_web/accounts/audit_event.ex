defmodule PrismaticWeb.Accounts.AuditEvent do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "audit_events" do
    field(:action, :string)
    field(:subject_type, :string)
    field(:subject_id, :string)
    field(:meta, :map, default: %{})

    belongs_to(:actor, PrismaticWeb.Accounts.User, type: :binary_id)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(audit_event, attrs) do
    audit_event
    |> cast(attrs, [:action, :subject_type, :subject_id, :meta, :actor_id])
    |> validate_required([:action])
  end
end
