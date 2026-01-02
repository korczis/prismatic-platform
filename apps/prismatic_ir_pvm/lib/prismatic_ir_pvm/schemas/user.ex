defmodule PrismaticIrPvm.Schemas.User do
  @moduledoc """
  Ecto schema for user management.

  Users belong to tenants and have roles (admin, editor, viewer).
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_roles ~w(admin editor viewer)

  schema "users" do
    field :email, :string
    field :role, :string, default: "viewer"

    belongs_to :tenant, PrismaticIrPvm.Schemas.Tenant

    has_many :created_ir_cases, PrismaticIrPvm.Schemas.IRCase, foreign_key: :created_by
    has_many :started_executions, PrismaticIrPvm.Schemas.Execution, foreign_key: :started_by
    has_many :created_versions, PrismaticIrPvm.Schemas.WorkflowVersion, foreign_key: :created_by

    timestamps(type: :utc_datetime_usec)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          email: String.t(),
          role: String.t(),
          tenant_id: Ecto.UUID.t(),
          tenant: PrismaticIrPvm.Schemas.Tenant.t() | Ecto.Association.NotLoaded.t(),
          created_ir_cases: [PrismaticIrPvm.Schemas.IRCase.t()] | Ecto.Association.NotLoaded.t(),
          started_executions:
            [PrismaticIrPvm.Schemas.Execution.t()] | Ecto.Association.NotLoaded.t(),
          created_versions:
            [PrismaticIrPvm.Schemas.WorkflowVersion.t()] | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @doc """
  Creates a changeset for creating or updating a user.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.User.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.User.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.User.changeset(arg_3, %{})
    result
  """
  def changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :role, :tenant_id])
    |> validate_required([:email, :role, :tenant_id])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+\.[^\s]+$/)
    |> validate_inclusion(:role, @valid_roles)
    |> unique_constraint(:email)
    |> foreign_key_constraint(:tenant_id)
  end

  @doc """
  Returns list of valid roles.
  """
  @spec valid_roles() :: [String.t()]
  def valid_roles, do: @valid_roles
end
