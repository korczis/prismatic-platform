defmodule PrismaticWeb.Ops.Operation do
  @moduledoc """
  Ecto schema for Ops Operations - represents operational tasks within the Ops Suite taxonomy.

  Operations are classified according to the comprehensive taxonomy:
  - White: Public/open operations
  - Gray: Internal operations with limited visibility
  - Tactical: Short-term operational tasks
  - Strategic: Long-term planning and coordination
  - Psychological: Operations involving cognitive/behavioral aspects
  - Cognitive: Advanced reasoning and decision-making operations
  - Black: Highly classified operations with restricted access

  ## Fields

  - `name` - Unique operation name
  - `description` - Detailed operation description
  - `taxonomy` - Operation classification (white/gray/tactical/strategic/psychological/cognitive/black)
  - `classification_level` - Security classification (public/internal/confidential/secret/top_secret)
  - `status` - Current operation status
  - `priority` - Operation priority level
  - `tags` - Array of tags for categorization
  - `metadata` - Additional operation metadata
  - `created_by` - User who created the operation
  - `assigned_to` - User assigned to execute the operation
  - `started_at` - Operation start timestamp
  - `completed_at` - Operation completion timestamp
  - `estimated_duration_minutes` - Estimated duration in minutes
  - `actual_duration_minutes` - Actual duration in minutes

  ## Associations

  - `has_many :executions` - Operation execution records
  - `has_many :metrics` - Performance metrics
  - `belongs_to :creator` - User who created the operation
  - `belongs_to :assignee` - User assigned to the operation
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Ops.Execution
  alias PrismaticWeb.Ops.Metric

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{}

  @taxonomy_values ~w(white gray tactical strategic psychological cognitive black)a
  @classification_levels ~w(public internal confidential secret top_secret)a
  @status_values ~w(pending in_progress completed failed cancelled on_hold)a
  @priority_values ~w(low medium high critical emergency)a

  schema "ops_operations" do
    field(:name, :string)
    field(:description, :string)
    field(:taxonomy, Ecto.Enum, values: @taxonomy_values)
    field(:classification_level, Ecto.Enum, values: @classification_levels)
    field(:status, Ecto.Enum, values: @status_values, default: :pending)
    field(:priority, Ecto.Enum, values: @priority_values, default: :medium)
    field(:tags, {:array, :string}, default: [])
    field(:metadata, :map, default: %{})
    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)
    field(:estimated_duration_minutes, :integer)
    field(:actual_duration_minutes, :integer)

    # Enhanced fields for 90 operations system
    field(:operation_type, :string)
    field(:execution_context, :map, default: %{})
    field(:dependency_graph, :map, default: %{})
    field(:success_criteria, :map, default: %{})
    field(:approval_required, :boolean, default: false)
    field(:multi_signature_required, :boolean, default: false)
    field(:legal_review_required, :boolean, default: false)
    field(:oversight_board_approval, :map, default: %{})

    belongs_to(:creator, User, foreign_key: :created_by)
    belongs_to(:assignee, User, foreign_key: :assigned_to)

    has_many(:executions, Execution, foreign_key: :operation_id)
    has_many(:metrics, Metric, foreign_key: :operation_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for operation creation.
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
  def create_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [
      :name,
      :description,
      :taxonomy,
      :classification_level,
      :status,
      :priority,
      :tags,
      :metadata,
      :created_by,
      :assigned_to,
      :estimated_duration_minutes,
      :operation_type,
      :execution_context,
      :dependency_graph,
      :success_criteria,
      :approval_required,
      :multi_signature_required,
      :legal_review_required,
      :oversight_board_approval
    ])
    |> validate_required([:name, :taxonomy, :classification_level])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 5000)
    |> validate_inclusion(:taxonomy, @taxonomy_values)
    |> validate_inclusion(:classification_level, @classification_levels)
    |> validate_inclusion(:status, @status_values)
    |> validate_inclusion(:priority, @priority_values)
    |> validate_number(:estimated_duration_minutes, greater_than: 0)
    |> unique_constraint(:name)
    |> foreign_key_constraint(:created_by)
    |> foreign_key_constraint(:assigned_to)
    |> validate_classification_taxonomy_compatibility()
  end

  @doc """
  Creates a changeset for operation updates.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(operation, attrs) do
    operation
    |> cast(attrs, [
      :name,
      :description,
      :status,
      :priority,
      :tags,
      :metadata,
      :assigned_to,
      :started_at,
      :completed_at,
      :estimated_duration_minutes,
      :actual_duration_minutes
    ])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 5000)
    |> validate_inclusion(:status, @status_values)
    |> validate_inclusion(:priority, @priority_values)
    |> validate_number(:estimated_duration_minutes, greater_than: 0)
    |> validate_number(:actual_duration_minutes, greater_than: 0)
    |> unique_constraint(:name)
    |> foreign_key_constraint(:assigned_to)
    |> validate_status_transitions()
    |> maybe_set_completion_time()
    |> maybe_calculate_actual_duration()
  end

  @doc """
  Creates a changeset for status updates only.
  """
  @spec status_changeset(t(), atom()) :: Ecto.Changeset.t()
  def status_changeset(operation, new_status) when new_status in @status_values do
    operation
    |> change(status: new_status)
    |> validate_status_transitions()
    |> maybe_set_start_time()
    |> maybe_set_completion_time()
    |> maybe_calculate_actual_duration()
  end

  @doc """
  Returns all valid taxonomy values.
  """
  @spec taxonomy_values() :: [atom()]
  def taxonomy_values, do: @taxonomy_values

  @doc """
  Returns all valid classification levels.
  """
  @spec classification_levels() :: [atom()]
  def classification_levels, do: @classification_levels

  @doc """
  Returns all valid status values.
  """
  @spec status_values() :: [atom()]
  def status_values, do: @status_values

  @doc """
  Returns all valid priority values.
  """
  @spec priority_values() :: [atom()]
  def priority_values, do: @priority_values

  @doc """
  Checks if an operation is active (in progress).
  """
  @spec active?(t()) :: boolean()
  def active?(%__MODULE__{status: :in_progress}), do: true
  def active?(_), do: false

  @doc """
  Checks if an operation is completed.
  """
  @spec completed?(t()) :: boolean()
  def completed?(%__MODULE__{status: status}) when status in [:completed, :failed, :cancelled], do: true
  def completed?(_), do: false

  @doc """
  Calculates operation duration in minutes.
  """
  @spec duration_minutes(t()) :: integer() | nil
  def duration_minutes(%__MODULE__{started_at: nil}), do: nil

  def duration_minutes(%__MODULE__{started_at: started_at, completed_at: nil}) do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(started_at, :second) |> div(60)
  end

  def duration_minutes(%__MODULE__{started_at: started_at, completed_at: completed_at}) do
    completed_at |> DateTime.diff(started_at, :second) |> div(60)
  end

  # Private validation functions

  defp validate_classification_taxonomy_compatibility(changeset) do
    taxonomy = get_field(changeset, :taxonomy)
    classification = get_field(changeset, :classification_level)

    case {taxonomy, classification} do
      {:white, level} when level not in [:public, :internal] ->
        add_error(changeset, :classification_level, "White operations must be public or internal")

      {:black, level} when level not in [:secret, :top_secret] ->
        add_error(changeset, :classification_level, "Black operations must be secret or top secret")

      _ ->
        changeset
    end
  end

  defp validate_status_transitions(changeset) do
    old_status = changeset.data.status
    new_status = get_change(changeset, :status)

    case {old_status, new_status} do
      {_, nil} -> changeset
      {:completed, _} -> add_error(changeset, :status, "Cannot change status of completed operation")
      {:failed, _} -> add_error(changeset, :status, "Cannot change status of failed operation")
      {:cancelled, _} -> add_error(changeset, :status, "Cannot change status of cancelled operation")
      _ -> changeset
    end
  end

  defp maybe_set_start_time(changeset) do
    case get_change(changeset, :status) do
      :in_progress ->
        if is_nil(get_field(changeset, :started_at)) do
          put_change(
            changeset,
            :started_at,
            DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          )
        else
          changeset
        end

      _ ->
        changeset
    end
  end

  defp maybe_set_completion_time(changeset) do
    case get_change(changeset, :status) do
      status when status in [:completed, :failed, :cancelled] ->
        if is_nil(get_field(changeset, :completed_at)) do
          put_change(
            changeset,
            :completed_at,
            DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          )
        else
          changeset
        end

      _ ->
        changeset
    end
  end

  defp maybe_calculate_actual_duration(changeset) do
    started_at = get_field(changeset, :started_at)
    completed_at = get_field(changeset, :completed_at)

    if started_at && completed_at && is_nil(get_field(changeset, :actual_duration_minutes)) do
      duration = completed_at |> DateTime.diff(started_at, :second) |> div(60)
      put_change(changeset, :actual_duration_minutes, duration)
    else
      changeset
    end
  end
end
