defmodule Prismatic.Societies.Schema.SocietyTask do
  @moduledoc """
  Schema for society tasks - work assigned to a society.

  Tasks represent work that requires coordination across multiple
  agents within a society.

  ## Task Lifecycle

  1. **Pending** - Task created, awaiting planning
  2. **Planning** - Society analyzing and planning execution
  3. **In Progress** - Society actively executing task
  4. **Review** - Task completed, under review
  5. **Completed** - Task successfully finished
  6. **Failed** - Task failed to complete
  7. **Cancelled** - Task cancelled before completion
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          society_id: binary(),
          title: String.t(),
          description: String.t() | nil,
          status: atom(),
          priority: atom(),
          requirements: map(),
          plan: map() | nil,
          result: map() | nil,
          assigned_members: [String.t()],
          dependencies: [binary()],
          progress_percentage: integer(),
          estimated_duration_ms: integer() | nil,
          actual_duration_ms: integer() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "society_tasks" do
    belongs_to :society, Prismatic.Societies.Schema.Society

    field :title, :string
    field :description, :string

    field :status, Ecto.Enum,
      values: [:pending, :planning, :in_progress, :review, :completed, :failed, :cancelled],
      default: :pending

    field :priority, Ecto.Enum,
      values: [:critical, :high, :normal, :low],
      default: :normal

    field :requirements, :map, default: %{}
    field :plan, :map
    field :result, :map

    field :assigned_members, {:array, :string}, default: []
    field :dependencies, {:array, :binary_id}, default: []

    field :progress_percentage, :integer, default: 0
    field :estimated_duration_ms, :integer
    field :actual_duration_ms, :integer

    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec

    # Associations
    has_many :runs, Prismatic.Societies.Schema.SocietyRun, foreign_key: :task_id

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating a society task.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(task, attrs) do
    task
    |> cast(attrs, [
      :society_id,
      :title,
      :description,
      :status,
      :priority,
      :requirements,
      :plan,
      :result,
      :assigned_members,
      :dependencies,
      :progress_percentage,
      :estimated_duration_ms,
      :actual_duration_ms,
      :started_at,
      :completed_at
    ])
    |> validate_required([:society_id, :title])
    |> validate_length(:title, min: 3, max: 255)
    |> validate_length(:description, max: 5000)
    |> validate_number(:progress_percentage,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> foreign_key_constraint(:society_id)
  end

  @doc """
  Changeset for updating task status.
  """
  @spec status_changeset(t(), atom()) :: Ecto.Changeset.t()
  def status_changeset(task, status) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    changes =
      case status do
        :in_progress -> %{status: status, started_at: now}
        s when s in [:completed, :failed, :cancelled] -> %{status: status, completed_at: now}
        _ -> %{status: status}
      end

    task
    |> change(changes)
    |> validate_required([:status])
  end

  @doc """
  Changeset for updating task progress.
  """
  @spec progress_changeset(t(), integer()) :: Ecto.Changeset.t()
  def progress_changeset(task, percentage) do
    task
    |> change(progress_percentage: percentage)
    |> validate_number(:progress_percentage,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
  end
end
