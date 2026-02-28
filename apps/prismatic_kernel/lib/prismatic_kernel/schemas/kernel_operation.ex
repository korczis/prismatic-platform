defmodule PrismaticKernel.Schemas.KernelOperation do
  @moduledoc """
  Schema for kernel operations tracking.

  Represents a single kernel operation including diagnostics, fixes, and results.
  Each operation has a unique operation_id and tracks the complete lifecycle
  from detection through resolution or failure.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticKernel.Schemas.{DiagnosticResult, RollbackPoint}

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          operation_id: String.t(),
          operation_type: String.t(),
          mode: String.t(),
          status: String.t(),
          issue_type: String.t() | nil,
          issue_description: String.t() | nil,
          proposed_solution: map(),
          implementation_steps: map(),
          verification_steps: map(),
          rollback_plan: map(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          success: boolean() | nil,
          results: map(),
          requires_approval: boolean(),
          approved_by: String.t() | nil,
          approved_at: DateTime.t() | nil,
          diagnostic_results: [DiagnosticResult.t()],
          rollback_points: [RollbackPoint.t()],
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @operation_types ~w(health_check build_fix test_fix dependency_fix performance_fix quality_fix)
  @modes ~w(auto assist drive)
  @statuses ~w(pending running completed failed cancelled waiting_approval)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "kernel_operations" do
    field :operation_id, :string
    field :operation_type, :string
    field :mode, :string
    field :status, :string, default: "pending"
    field :issue_type, :string
    field :issue_description, :string
    field :proposed_solution, :map, default: %{}
    field :implementation_steps, :map, default: %{}
    field :verification_steps, :map, default: %{}
    field :rollback_plan, :map, default: %{}
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :success, :boolean
    field :results, :map, default: %{}
    field :requires_approval, :boolean, default: false
    field :approved_by, :string
    field :approved_at, :utc_datetime_usec

    has_many :diagnostic_results, DiagnosticResult, foreign_key: :operation_id
    has_many :rollback_points, RollbackPoint, foreign_key: :operation_id

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a new kernel operation.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(operation, attrs) do
    operation
    |> cast(attrs, [
      :operation_id,
      :operation_type,
      :mode,
      :status,
      :issue_type,
      :issue_description,
      :proposed_solution,
      :implementation_steps,
      :verification_steps,
      :rollback_plan,
      :started_at,
      :completed_at,
      :success,
      :results,
      :requires_approval,
      :approved_by,
      :approved_at
    ])
    |> validate_required([:operation_id, :operation_type, :mode, :started_at])
    |> validate_inclusion(:operation_type, @operation_types)
    |> validate_inclusion(:mode, @modes)
    |> validate_inclusion(:status, @statuses)
    |> unique_constraint(:operation_id)
    |> validate_approval_fields()
  end

  @doc """
  Creates a changeset for updating operation status.
  """
  @spec status_changeset(t(), String.t()) :: Ecto.Changeset.t()
  def status_changeset(operation, status) do
    operation
    |> cast(%{status: status}, [:status])
    |> validate_inclusion(:status, @statuses)
    |> maybe_set_completed_at()
  end

  @doc """
  Creates a changeset for operation completion.
  """
  @spec completion_changeset(t(), map()) :: Ecto.Changeset.t()
  def completion_changeset(operation, attrs) do
    operation
    |> cast(attrs, [:status, :success, :results, :completed_at])
    |> validate_required([:status, :success, :completed_at])
    |> validate_inclusion(:status, ["completed", "failed"])
  end

  @doc """
  Creates a changeset for operation approval.
  """
  @spec approval_changeset(t(), String.t()) :: Ecto.Changeset.t()
  def approval_changeset(operation, approved_by) do
    operation
    |> cast(%{approved_by: approved_by, approved_at: DateTime.utc_now() |> DateTime.truncate(:second)}, [
      :approved_by,
      :approved_at
    ])
    |> validate_required([:approved_by, :approved_at])
  end

  defp validate_approval_fields(changeset) do
    requires_approval = get_field(changeset, :requires_approval)

    if requires_approval do
      changeset
    else
      changeset
      |> put_change(:approved_by, nil)
      |> put_change(:approved_at, nil)
    end
  end

  defp maybe_set_completed_at(changeset) do
    status = get_change(changeset, :status)

    if status in ["completed", "failed", "cancelled"] do
      put_change(changeset, :completed_at, DateTime.utc_now() |> DateTime.truncate(:second))
    else
      changeset
    end
  end
end
