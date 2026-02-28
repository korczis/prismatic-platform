defmodule PrismaticWeb.Schemas.Deployment do
  @moduledoc false
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "deployments" do
    field(:deployment_id, :string)
    field(:version, :string)
    field(:status, :string, default: "in_progress")
    field(:pipeline_id, :string)
    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)
    field(:duration_seconds, :integer)
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime_usec)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(deployment, attrs) do
    deployment
    |> cast(attrs, [
      :deployment_id,
      :version,
      :status,
      :pipeline_id,
      :started_at,
      :completed_at,
      :duration_seconds,
      :metadata
    ])
    |> validate_required([:deployment_id, :version, :status])
    |> validate_inclusion(:status, ["in_progress", "success", "failed", "rolled_back"])
    |> unique_constraint(:deployment_id)
  end

  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> put_change(:started_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  @spec complete_changeset(term(), term()) :: term()
  def complete_changeset(deployment, attrs) do
    deployment
    |> changeset(attrs)
    |> put_change(:completed_at, DateTime.truncate(DateTime.utc_now(), :second))
  end
end
