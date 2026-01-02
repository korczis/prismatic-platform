defmodule PrismaticIrPvm.Schemas.PVMProgram do
  @moduledoc """
  Ecto schema for PVM programs (compiled bytecode).

  A PVM program is the compiled representation of an IR case,
  containing executable instructions for the PVM runtime.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "pvm_programs" do
    field :program_id, :string
    field :instructions, {:array, :map}
    field :metadata, :map, default: %{}
    field :compiler_version, :string
    field :compiled_at, :utc_datetime_usec

    belongs_to :tenant, PrismaticIrPvm.Schemas.Tenant
    belongs_to :ir_case, PrismaticIrPvm.Schemas.IRCase

    has_many :executions, PrismaticIrPvm.Schemas.Execution, foreign_key: :program_id

    timestamps(type: :utc_datetime_usec)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          program_id: String.t(),
          instructions: [map()],
          metadata: map(),
          compiler_version: String.t(),
          compiled_at: DateTime.t(),
          tenant_id: Ecto.UUID.t(),
          ir_case_id: Ecto.UUID.t(),
          tenant: PrismaticIrPvm.Schemas.Tenant.t() | Ecto.Association.NotLoaded.t(),
          ir_case: PrismaticIrPvm.Schemas.IRCase.t() | Ecto.Association.NotLoaded.t(),
          executions: [PrismaticIrPvm.Schemas.Execution.t()] | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @doc """
  Creates a changeset for creating or updating a PVM program.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.PVMProgram.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.PVMProgram.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.PVMProgram.changeset(arg_3, %{})
    result
  """
  def changeset(program, attrs) do
    program
    |> cast(attrs, [
      :program_id,
      :instructions,
      :metadata,
      :compiler_version,
      :compiled_at,
      :tenant_id,
      :ir_case_id
    ])
    |> validate_required([
      :program_id,
      :instructions,
      :compiler_version,
      :compiled_at,
      :tenant_id,
      :ir_case_id
    ])
    |> validate_length(:program_id, min: 1, max: 255)
    |> validate_length(:compiler_version, min: 1, max: 50)
    |> unique_constraint([:tenant_id, :program_id])
    |> foreign_key_constraint(:tenant_id)
    |> foreign_key_constraint(:ir_case_id)
    |> validate_instructions()
  end

  # Validates program instructions structure.
  @spec validate_instructions(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_instructions(changeset) do
    changeset
    |> validate_change(:instructions, fn :instructions, instructions ->
      case validate_instructions_map(instructions) do
        :ok -> []
        {:error, reason} -> [{:instructions, reason}]
      end
    end)
  end

  @spec validate_instructions_map(any()) :: :ok | {:error, String.t()}
  defp validate_instructions_map(instructions) when is_list(instructions) and instructions != [] do
    :ok
  end

  defp validate_instructions_map(_), do: {:error, "must be a non-empty list"}
end
