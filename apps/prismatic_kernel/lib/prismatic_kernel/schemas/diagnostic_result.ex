defmodule PrismaticKernel.Schemas.DiagnosticResult do
  @moduledoc """
  Schema for diagnostic results.

  Represents the results of individual diagnostic checks performed during
  kernel operations. Each diagnostic result is associated with a specific
  kernel operation and provides detailed information about system health.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticKernel.Schemas.KernelOperation

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          operation_id: Ecto.UUID.t(),
          diagnostic_type: String.t(),
          component: String.t(),
          status: String.t(),
          score: Decimal.t() | nil,
          details: map(),
          recommendations: map(),
          executed_at: DateTime.t(),
          duration_ms: integer() | nil,
          kernel_operation: KernelOperation.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @diagnostic_types ~w(build test dependency performance quality security)
  @statuses ~w(healthy warning critical error)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "diagnostic_results" do
    field :diagnostic_type, :string
    field :component, :string
    field :status, :string
    field :score, :decimal
    field :details, :map, default: %{}
    field :recommendations, :map, default: %{}
    field :executed_at, :utc_datetime_usec
    field :duration_ms, :integer

    belongs_to :kernel_operation, KernelOperation, foreign_key: :operation_id

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a new diagnostic result.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(diagnostic_result, attrs) do
    diagnostic_result
    |> cast(attrs, [
      :operation_id,
      :diagnostic_type,
      :component,
      :status,
      :score,
      :details,
      :recommendations,
      :executed_at,
      :duration_ms
    ])
    |> validate_required([:operation_id, :diagnostic_type, :component, :status, :executed_at])
    |> validate_inclusion(:diagnostic_type, @diagnostic_types)
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:duration_ms, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:operation_id)
  end
end
