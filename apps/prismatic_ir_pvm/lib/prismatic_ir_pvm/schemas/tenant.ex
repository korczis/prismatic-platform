defmodule PrismaticIrPvm.Schemas.Tenant do
  @moduledoc """
  Ecto schema for multi-tenancy support.

  Tenants provide isolation for different organizations using the IR/PVM platform.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "tenants" do
    field :name, :string
    field :settings, :map, default: %{}

    has_many :users, PrismaticIrPvm.Schemas.User
    has_many :ir_cases, PrismaticIrPvm.Schemas.IRCase
    has_many :pvm_programs, PrismaticIrPvm.Schemas.PVMProgram
    has_many :executions, PrismaticIrPvm.Schemas.Execution

    timestamps(type: :utc_datetime_usec)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          name: String.t(),
          settings: map(),
          users: [PrismaticIrPvm.Schemas.User.t()] | Ecto.Association.NotLoaded.t(),
          ir_cases: [PrismaticIrPvm.Schemas.IRCase.t()] | Ecto.Association.NotLoaded.t(),
          pvm_programs: [PrismaticIrPvm.Schemas.PVMProgram.t()] | Ecto.Association.NotLoaded.t(),
          executions: [PrismaticIrPvm.Schemas.Execution.t()] | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @doc """
  Creates a changeset for creating or updating a tenant.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.Tenant.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.Tenant.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.Tenant.changeset(arg_3, %{})
    result
  """
  def changeset(tenant, attrs) do
    tenant
    |> cast(attrs, [:name, :settings])
    |> validate_required([:name])
    |> validate_length(:name, min: 1, max: 255)
    |> unique_constraint(:name)
  end
end
