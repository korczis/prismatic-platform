defmodule PrismaticWeb.Ops.Execution do
  @moduledoc """
  Ecto schema for Ops Executions - represents execution instances of operations with audit trail.

  Executions track the actual running of operations, providing comprehensive audit logging,
  performance metrics, and integration with agent societies and playbooks.

  ## Fields

  - `execution_id` - Unique execution identifier
  - `operation_id` - Reference to the operation being executed
  - `playbook_id` - Optional reference to the playbook used
  - `status` - Current execution status
  - `priority` - Execution priority level
  - `executed_by` - User who initiated the execution
  - `agent_id` - Agent responsible for execution
  - `society_id` - Society coordinating the execution
  - `started_at` - Execution start timestamp
  - `completed_at` - Execution completion timestamp
  - `duration_ms` - Execution duration in milliseconds
  - `result_data` - Structured execution results
  - `error_message` - Error details if execution failed
  - `logs` - Execution logs
  - `metadata` - Additional execution metadata
  - `classification_level` - Security classification
  - `audit_trail` - Array of audit events

  ## Associations

  - `belongs_to :operation` - The operation being executed
  - `belongs_to :playbook` - Optional playbook used
  - `belongs_to :executor` - User who initiated execution
  - `has_many :metrics` - Performance metrics for this execution
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Ops.Metric
  alias PrismaticWeb.Ops.Operation
  alias PrismaticWeb.Ops.Playbook

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{}

  @status_values ~w(pending running completed failed cancelled timeout)a
  @priority_values ~w(low medium high critical emergency)a
  @classification_levels ~w(public internal confidential secret top_secret)a

  schema "ops_executions" do
    field(:execution_id, :string)
    field(:status, Ecto.Enum, values: @status_values, default: :pending)
    field(:priority, Ecto.Enum, values: @priority_values, default: :medium)
    field(:agent_id, :string)
    field(:society_id, :string)
    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)
    field(:duration_ms, :integer)
    field(:result_data, :map, default: %{})
    field(:error_message, :string)
    field(:logs, :string)
    field(:metadata, :map, default: %{})
    field(:classification_level, Ecto.Enum, values: @classification_levels)
    field(:audit_trail, {:array, :map}, default: [])

    belongs_to(:operation, Operation)
    belongs_to(:playbook, Playbook)
    belongs_to(:executor, User, foreign_key: :executed_by)

    has_many(:metrics, Metric, foreign_key: :execution_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for execution creation.
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
  def create_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [
      :execution_id,
      :operation_id,
      :playbook_id,
      :status,
      :priority,
      :executed_by,
      :agent_id,
      :society_id,
      :classification_level,
      :metadata
    ])
    |> validate_required([:execution_id, :operation_id, :classification_level])
    |> validate_length(:execution_id, min: 1, max: 255)
    |> validate_inclusion(:status, @status_values)
    |> validate_inclusion(:priority, @priority_values)
    |> validate_inclusion(:classification_level, @classification_levels)
    |> unique_constraint(:execution_id)
    |> foreign_key_constraint(:operation_id)
    |> foreign_key_constraint(:playbook_id)
    |> foreign_key_constraint(:executed_by)
    |> add_audit_event("execution_created")
  end

  @doc """
  Creates a changeset for execution updates.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(execution, attrs) do
    execution
    |> cast(attrs, [
      :status,
      :priority,
      :started_at,
      :completed_at,
      :duration_ms,
      :result_data,
      :error_message,
      :logs,
      :metadata
    ])
    |> validate_inclusion(:status, @status_values)
    |> validate_inclusion(:priority, @priority_values)
    |> validate_number(:duration_ms, greater_than: 0)
    |> validate_status_transitions()
    |> maybe_set_start_time()
    |> maybe_set_completion_time()
    |> maybe_calculate_duration()
    |> add_audit_event_for_status_change()
  end

  @doc """
  Creates a changeset for status updates only.
  """
  @spec status_changeset(t(), atom()) :: Ecto.Changeset.t()
  def status_changeset(execution, new_status) when new_status in @status_values do
    execution
    |> change(status: new_status)
    |> validate_status_transitions()
    |> maybe_set_start_time()
    |> maybe_set_completion_time()
    |> maybe_calculate_duration()
    |> add_audit_event("status_changed", %{new_status: new_status})
  end

  @doc """
  Creates a changeset for adding logs.
  """
  @spec log_changeset(t(), String.t()) :: Ecto.Changeset.t()
  def log_changeset(execution, new_log) do
    existing_logs = execution.logs || ""
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    updated_logs = "#{existing_logs}\n[#{timestamp}] #{new_log}"

    execution
    |> change(logs: updated_logs)
    |> add_audit_event("log_added", %{log_entry: new_log})
  end

  @doc """
  Creates a changeset for adding result data.
  """
  @spec result_changeset(t(), map()) :: Ecto.Changeset.t()
  def result_changeset(execution, result_data) when is_map(result_data) do
    execution
    |> change(result_data: result_data)
    |> add_audit_event("result_recorded", %{result_keys: Map.keys(result_data)})
  end

  @doc """
  Creates a changeset for adding error information.
  """
  @spec error_changeset(t(), String.t()) :: Ecto.Changeset.t()
  def error_changeset(execution, error_message) do
    execution
    |> change(error_message: error_message, status: :failed)
    |> maybe_set_completion_time()
    |> maybe_calculate_duration()
    |> add_audit_event("execution_failed", %{error: error_message})
  end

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
  Returns all valid classification levels.
  """
  @spec classification_levels() :: [atom()]
  def classification_levels, do: @classification_levels

  @doc """
  Checks if an execution is active (running).
  """
  @spec active?(t()) :: boolean()
  def active?(%__MODULE__{status: :running}), do: true
  def active?(_), do: false

  @doc """
  Checks if an execution is completed.
  """
  @spec completed?(t()) :: boolean()
  def completed?(%__MODULE__{status: status}) when status in [:completed, :failed, :cancelled, :timeout], do: true
  def completed?(_), do: false

  @doc """
  Checks if an execution was successful.
  """
  @spec successful?(t()) :: boolean()
  def successful?(%__MODULE__{status: :completed}), do: true
  def successful?(_), do: false

  @doc """
  Calculates execution duration in milliseconds.
  """
  @spec duration_ms(t()) :: integer() | nil
  def duration_ms(%__MODULE__{started_at: nil}), do: nil

  def duration_ms(%__MODULE__{started_at: started_at, completed_at: nil}) do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(started_at, :millisecond)
  end

  def duration_ms(%__MODULE__{started_at: started_at, completed_at: completed_at}) do
    DateTime.diff(completed_at, started_at, :millisecond)
  end

  @doc """
  Gets the latest audit event.
  """
  @spec latest_audit_event(t()) :: map() | nil
  def latest_audit_event(%__MODULE__{audit_trail: []}), do: nil

  @spec latest_audit_event(term()) :: term()
  def latest_audit_event(%__MODULE__{audit_trail: audit_trail}) do
    List.last(audit_trail)
  end

  # Private validation functions

  defp validate_status_transitions(changeset) do
    old_status = changeset.data.status
    new_status = get_change(changeset, :status)

    case {old_status, new_status} do
      {_, nil} ->
        changeset

      {:completed, _} ->
        add_error(changeset, :status, "Cannot change status of completed execution")

      {:failed, _} ->
        add_error(changeset, :status, "Cannot change status of failed execution")

      {:cancelled, _} ->
        add_error(changeset, :status, "Cannot change status of cancelled execution")

      {:timeout, _} ->
        add_error(changeset, :status, "Cannot change status of timed out execution")

      {:pending, status} when status not in [:running, :cancelled] ->
        add_error(changeset, :status, "Pending executions can only move to running or cancelled")

      _ ->
        changeset
    end
  end

  defp maybe_set_start_time(changeset) do
    case get_change(changeset, :status) do
      :running ->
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
      status when status in [:completed, :failed, :cancelled, :timeout] ->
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

  defp maybe_calculate_duration(changeset) do
    started_at = get_field(changeset, :started_at)
    completed_at = get_field(changeset, :completed_at)

    if started_at && completed_at && is_nil(get_field(changeset, :duration_ms)) do
      duration = DateTime.diff(completed_at, started_at, :millisecond)
      put_change(changeset, :duration_ms, duration)
    else
      changeset
    end
  end

  defp add_audit_event(changeset, event_type, metadata \\ %{}) do
    audit_event = %{
      event_type: event_type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      metadata: metadata
    }

    existing_trail = get_field(changeset, :audit_trail) || []
    updated_trail = existing_trail ++ [audit_event]

    put_change(changeset, :audit_trail, updated_trail)
  end

  defp add_audit_event_for_status_change(changeset) do
    case get_change(changeset, :status) do
      nil ->
        changeset

      new_status ->
        old_status = changeset.data.status

        add_audit_event(changeset, "status_changed", %{
          from: old_status,
          to: new_status
        })
    end
  end
end
