defmodule PrismaticIrPvm.Schemas.Execution do
  @moduledoc """
  Ecto schema for execution history and audit trails.

  An execution represents a single run of a PVM program,
  tracking runtime state, inputs, outputs, and audit trail.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_statuses ~w(pending running completed failed timeout)

  schema "executions" do
    field :execution_id, :string
    field :status, :string, default: "pending"
    field :runtime_state, :map, default: %{}
    field :audit_trail, {:array, :map}
    field :inputs, :map, default: %{}
    field :outputs, :map, default: %{}
    field :error, :string
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :duration_ms, :integer

    belongs_to :tenant, PrismaticIrPvm.Schemas.Tenant
    belongs_to :program, PrismaticIrPvm.Schemas.PVMProgram, foreign_key: :program_id
    belongs_to :started_by_user, PrismaticIrPvm.Schemas.User, foreign_key: :started_by

    timestamps(type: :utc_datetime_usec)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          execution_id: String.t(),
          status: String.t(),
          runtime_state: map(),
          audit_trail: list(),
          inputs: map(),
          outputs: map(),
          error: String.t() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          duration_ms: integer() | nil,
          tenant_id: Ecto.UUID.t(),
          program_id: Ecto.UUID.t(),
          started_by: Ecto.UUID.t(),
          tenant: PrismaticIrPvm.Schemas.Tenant.t() | Ecto.Association.NotLoaded.t(),
          program: PrismaticIrPvm.Schemas.PVMProgram.t() | Ecto.Association.NotLoaded.t(),
          started_by_user: PrismaticIrPvm.Schemas.User.t() | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @doc """
  Creates a changeset for creating or updating an execution.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.Execution.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.Execution.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.Execution.changeset(arg_3, %{})
    result
  """
  def changeset(execution, attrs) do
    execution
    |> cast(attrs, [
      :execution_id,
      :status,
      :runtime_state,
      :audit_trail,
      :inputs,
      :outputs,
      :error,
      :started_at,
      :completed_at,
      :duration_ms,
      :tenant_id,
      :program_id,
      :started_by
    ])
    |> validate_required([:execution_id, :status, :tenant_id, :program_id, :started_by])
    |> validate_length(:execution_id, min: 1, max: 255)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_number(:duration_ms, greater_than_or_equal_to: 0)
    |> unique_constraint([:tenant_id, :execution_id])
    |> foreign_key_constraint(:tenant_id)
    |> foreign_key_constraint(:program_id)
    |> foreign_key_constraint(:started_by)
    |> validate_completion_state()
  end

  # Validates that completed/failed executions have required fields.
  @spec validate_completion_state(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_completion_state(changeset) do
    status = get_field(changeset, :status)

    case status do
      status when status in ["completed", "failed", "timeout"] ->
        changeset
        |> validate_required([:started_at, :completed_at, :duration_ms])

      _ ->
        changeset
    end
  end

  @doc """
  Returns list of valid statuses.
  """
  @spec valid_statuses() :: [String.t()]
  def valid_statuses, do: @valid_statuses
end
