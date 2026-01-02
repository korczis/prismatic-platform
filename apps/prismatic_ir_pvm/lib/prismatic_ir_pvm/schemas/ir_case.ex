defmodule PrismaticIrPvm.Schemas.IRCase do
  @moduledoc """
  Ecto schema for IR cases (workflow definitions).

  An IR case represents a complete workflow definition with nodes, edges,
  outputs, and constraints. It is the persistent representation of an IR.Case struct.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_statuses ~w(draft active deprecated archived)

  schema "ir_cases" do
    field :case_id, :string
    field :description, :string
    field :nodes, {:array, :map}
    field :edges, {:array, :map}
    field :outputs, {:array, :string}
    field :constraints, :map, default: %{}
    field :metadata, :map, default: %{}
    field :version, :integer, default: 1
    field :status, :string, default: "draft"

    belongs_to :tenant, PrismaticIrPvm.Schemas.Tenant
    belongs_to :created_by_user, PrismaticIrPvm.Schemas.User, foreign_key: :created_by

    has_many :pvm_programs, PrismaticIrPvm.Schemas.PVMProgram
    has_many :workflow_versions, PrismaticIrPvm.Schemas.WorkflowVersion

    timestamps(type: :utc_datetime_usec)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          case_id: String.t(),
          description: String.t() | nil,
          nodes: map(),
          edges: map(),
          outputs: map(),
          constraints: map(),
          metadata: map(),
          version: integer(),
          status: String.t(),
          tenant_id: Ecto.UUID.t(),
          created_by: Ecto.UUID.t(),
          tenant: PrismaticIrPvm.Schemas.Tenant.t() | Ecto.Association.NotLoaded.t(),
          created_by_user: PrismaticIrPvm.Schemas.User.t() | Ecto.Association.NotLoaded.t(),
          pvm_programs: [PrismaticIrPvm.Schemas.PVMProgram.t()] | Ecto.Association.NotLoaded.t(),
          workflow_versions:
            [PrismaticIrPvm.Schemas.WorkflowVersion.t()] | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @doc """
  Creates a changeset for creating or updating an IR case.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.IRCase.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.IRCase.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.IRCase.changeset(arg_3, %{})
    result
  """
  def changeset(ir_case, attrs) do
    ir_case
    |> cast(attrs, [
      :case_id,
      :description,
      :nodes,
      :edges,
      :outputs,
      :constraints,
      :metadata,
      :version,
      :status,
      :tenant_id,
      :created_by
    ])
    |> validate_required([:case_id, :nodes, :edges, :outputs, :tenant_id, :created_by])
    |> validate_length(:case_id, min: 1, max: 255)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_number(:version, greater_than: 0)
    |> unique_constraint([:tenant_id, :case_id])
    |> foreign_key_constraint(:tenant_id)
    |> foreign_key_constraint(:created_by)
    |> validate_ir_structure()
  end

  # Validates IR case structure (nodes, edges, outputs).
  @spec validate_ir_structure(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_ir_structure(changeset) do
    changeset
    |> validate_change(:nodes, fn :nodes, nodes ->
      case validate_nodes(nodes) do
        :ok -> []
        {:error, reason} -> [{:nodes, reason}]
      end
    end)
    |> validate_change(:edges, fn :edges, edges ->
      case validate_edges(edges) do
        :ok -> []
        {:error, reason} -> [{:edges, reason}]
      end
    end)
    |> validate_change(:outputs, fn :outputs, outputs ->
      case validate_outputs(outputs) do
        :ok -> []
        {:error, reason} -> [{:outputs, reason}]
      end
    end)
  end

  @spec validate_nodes(any()) :: :ok | {:error, String.t()}
  defp validate_nodes(nodes) when is_list(nodes) and nodes != [], do: :ok
  defp validate_nodes(_), do: {:error, "must be a non-empty list"}

  @spec validate_edges(any()) :: :ok | {:error, String.t()}
  defp validate_edges(edges) when is_list(edges), do: :ok
  defp validate_edges(_), do: {:error, "must be a list"}

  @spec validate_outputs(any()) :: :ok | {:error, String.t()}
  defp validate_outputs(outputs) when is_list(outputs), do: :ok
  defp validate_outputs(_), do: {:error, "must be a list"}

  @doc """
  Returns list of valid statuses.
  """
  @spec valid_statuses() :: [String.t()]
  def valid_statuses, do: @valid_statuses
end
