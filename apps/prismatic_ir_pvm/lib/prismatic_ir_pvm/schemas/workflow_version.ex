defmodule PrismaticIrPvm.Schemas.WorkflowVersion do
  @moduledoc """
  Ecto schema for workflow version history.

  Tracks changes to IR cases over time, enabling version control
  and rollback capabilities.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "workflow_versions" do
    field :version, :integer
    field :changes, :map, default: %{}
    field :change_description, :string
    field :created_at, :utc_datetime_usec

    belongs_to :ir_case, PrismaticIrPvm.Schemas.IRCase
    belongs_to :created_by_user, PrismaticIrPvm.Schemas.User, foreign_key: :created_by
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          version: integer(),
          changes: map(),
          change_description: String.t() | nil,
          created_at: DateTime.t(),
          ir_case_id: Ecto.UUID.t(),
          created_by: Ecto.UUID.t(),
          ir_case: PrismaticIrPvm.Schemas.IRCase.t() | Ecto.Association.NotLoaded.t(),
          created_by_user: PrismaticIrPvm.Schemas.User.t() | Ecto.Association.NotLoaded.t()
        }

  @doc """
  Creates a changeset for creating a workflow version.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.WorkflowVersion.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.WorkflowVersion.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.WorkflowVersion.changeset(arg_3, %{})
    result
  """
  def changeset(version, attrs) do
    version
    |> cast(attrs, [:version, :changes, :change_description, :created_at, :ir_case_id, :created_by])
    |> validate_required([:version, :created_at, :ir_case_id, :created_by])
    |> validate_number(:version, greater_than: 0)
    |> unique_constraint([:ir_case_id, :version])
    |> foreign_key_constraint(:ir_case_id)
    |> foreign_key_constraint(:created_by)
  end
end
