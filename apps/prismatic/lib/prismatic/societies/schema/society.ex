defmodule Prismatic.Societies.Schema.Society do
  @moduledoc """
  Schema for societies - autonomous agent groups working together.

  A society is a coordinated group of agents that work together to accomplish
  complex goals through collaboration, delegation, and shared knowledge.

  ## Society Types

  - `:tech_team` - Development society (backlog analysis, planning, implementation)
  - `:research_team` - Research and analysis society
  - `:operations_team` - Operations and maintenance society
  - `:security_team` - Security analysis and response society
  - `:custom` - Custom society type

  ## Lifecycle

  1. **Created** - Society initialized with members and goals
  2. **Active** - Society actively processing tasks
  3. **Idle** - Society waiting for work
  4. **Paused** - Society temporarily paused
  5. **Archived** - Society no longer active
  """

  use Ecto.Schema
  import Ecto.Changeset

  @derive {Jason.Encoder, except: [:__meta__, :members, :tasks, :runs]}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          name: String.t(),
          type: atom(),
          status: atom(),
          description: String.t() | nil,
          goals: [String.t()],
          capabilities: [String.t()],
          configuration: map(),
          metadata: map(),
          total_tasks: integer(),
          completed_tasks: integer(),
          failed_tasks: integer(),
          avg_completion_time_ms: float() | nil,
          last_active_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "societies" do
    field :name, :string

    field :type, Ecto.Enum,
      values: [:tech_team, :research_team, :operations_team, :security_team, :custom],
      default: :custom

    field :status, Ecto.Enum,
      values: [:created, :active, :idle, :paused, :archived],
      default: :created

    field :description, :string
    field :goals, {:array, :string}, default: []
    field :capabilities, {:array, :string}, default: []
    field :configuration, :map, default: %{}
    field :metadata, :map, default: %{}

    # Performance metrics
    field :total_tasks, :integer, default: 0
    field :completed_tasks, :integer, default: 0
    field :failed_tasks, :integer, default: 0
    field :avg_completion_time_ms, :float

    field :last_active_at, :utc_datetime_usec

    # Associations
    has_many :members, Prismatic.Societies.Schema.SocietyMember, foreign_key: :society_id
    has_many :tasks, Prismatic.Societies.Schema.SocietyTask, foreign_key: :society_id
    has_many :runs, Prismatic.Societies.Schema.SocietyRun, foreign_key: :society_id

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating a society.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(society, attrs) do
    society
    |> cast(attrs, [
      :name,
      :type,
      :status,
      :description,
      :goals,
      :capabilities,
      :configuration,
      :metadata,
      :total_tasks,
      :completed_tasks,
      :failed_tasks,
      :avg_completion_time_ms,
      :last_active_at
    ])
    |> validate_required([:name, :type])
    |> validate_length(:name, min: 3, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_number(:total_tasks, greater_than_or_equal_to: 0)
    |> validate_number(:completed_tasks, greater_than_or_equal_to: 0)
    |> validate_number(:failed_tasks, greater_than_or_equal_to: 0)
    |> unique_constraint(:name)
  end

  @doc """
  Changeset for updating society status.
  """
  @spec status_changeset(t(), atom()) :: Ecto.Changeset.t()
  def status_changeset(society, status) do
    society
    |> change(status: status, last_active_at: DateTime.utc_now() |> DateTime.truncate(:second))
    |> validate_required([:status])
  end

  @doc """
  Changeset for updating performance metrics.
  """
  @spec metrics_changeset(t(), map()) :: Ecto.Changeset.t()
  def metrics_changeset(society, attrs) do
    society
    |> cast(attrs, [
      :total_tasks,
      :completed_tasks,
      :failed_tasks,
      :avg_completion_time_ms,
      :last_active_at
    ])
    |> validate_number(:total_tasks, greater_than_or_equal_to: 0)
    |> validate_number(:completed_tasks, greater_than_or_equal_to: 0)
    |> validate_number(:failed_tasks, greater_than_or_equal_to: 0)
  end
end
