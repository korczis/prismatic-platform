defmodule PrismaticLabs.Schemas.LabExecution do
  @moduledoc """
  Schema for individual execution records with detailed tracking
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticLabs.Schemas.LabSession

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @execution_types ~w(template_render code_check evaluate lean4_check smalltalk_eval)
  @statuses ~w(pending running completed failed timeout)

  schema "labs_executions" do
    belongs_to(:session, LabSession)

    field(:execution_type, :string)
    field(:input_data, :map)
    field(:output_data, :map)
    field(:status, :string, default: "pending")
    field(:error_message, :string)
    field(:execution_time_ms, :integer)
    field(:resource_usage, :map, default: %{})
    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          session_id: Ecto.UUID.t() | nil,
          session: LabSession.t() | Ecto.Association.NotLoaded.t() | nil,
          execution_type: String.t() | nil,
          input_data: map() | nil,
          output_data: map() | nil,
          status: String.t(),
          error_message: String.t() | nil,
          execution_time_ms: integer() | nil,
          resource_usage: map(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil
        }

  @doc """
  Changeset for creating a new execution
  """
  @spec create_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(execution, attrs) do
    execution
    |> cast(attrs, [:session_id, :execution_type, :input_data, :started_at])
    |> validate_required([:session_id, :execution_type, :input_data])
    |> validate_inclusion(:execution_type, @execution_types)
    |> validate_input_data()
    |> put_change(:started_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  @doc """
  Changeset for updating execution status
  """
  @spec status_changeset(term(), term()) :: term()
  def status_changeset(execution, status) when status in @statuses do
    execution
    |> change(status: status)
    |> maybe_put_completed_at(status)
  end

  @doc """
  Changeset for completing an execution with results
  """
  @spec complete_changeset(term(), term(), term()) :: term()
  def complete_changeset(execution, output_data, execution_time_ms \\ nil) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    execution
    |> cast(%{output_data: output_data}, [:output_data])
    |> put_change(:status, "completed")
    |> put_change(:completed_at, now)
    |> maybe_put_execution_time(execution_time_ms, now)
    |> validate_output_data()
  end

  @doc """
  Changeset for failing an execution with error
  """
  @spec fail_changeset(term(), term(), term()) :: term()
  def fail_changeset(execution, error_message, execution_time_ms \\ nil) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    execution
    |> cast(%{error_message: error_message}, [:error_message])
    |> put_change(:status, "failed")
    |> put_change(:completed_at, now)
    |> maybe_put_execution_time(execution_time_ms, now)
    |> validate_required([:error_message])
  end

  @doc """
  Changeset for timing out an execution
  """
  @spec timeout_changeset(term()) :: term()
  def timeout_changeset(execution) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    execution
    |> change(%{})
    |> put_change(:status, "timeout")
    |> put_change(:completed_at, now)
    |> put_change(:error_message, "Execution timed out")
    |> maybe_put_execution_time(nil, now)
  end

  @doc """
  Changeset for updating resource usage during execution
  """
  @spec resource_usage_changeset(term(), term()) :: term()
  def resource_usage_changeset(execution, resource_usage) do
    execution
    |> cast(%{resource_usage: resource_usage}, [:resource_usage])
    |> validate_resource_usage()
  end

  # Private helper functions

  defp validate_input_data(changeset) do
    case get_field(changeset, :input_data) do
      nil -> add_error(changeset, :input_data, "is required")
      data when is_map(data) -> validate_input_data_structure(changeset, data)
      _ -> add_error(changeset, :input_data, "must be a valid map")
    end
  end

  defp validate_input_data_structure(changeset, data) do
    execution_type = get_field(changeset, :execution_type)

    case execution_type do
      "template_render" ->
        validate_template_input(changeset, data)

      "code_check" ->
        validate_code_check_input(changeset, data)

      "evaluate" ->
        validate_evaluate_input(changeset, data)

      _ ->
        changeset
    end
  end

  defp validate_template_input(changeset, data) do
    required_fields = ["code"]
    validate_required_input_fields(changeset, data, required_fields)
  end

  defp validate_code_check_input(changeset, data) do
    required_fields = ["code", "language"]
    validate_required_input_fields(changeset, data, required_fields)
  end

  defp validate_evaluate_input(changeset, data) do
    required_fields = ["code", "language"]
    validate_required_input_fields(changeset, data, required_fields)
  end

  defp validate_required_input_fields(changeset, data, required_fields) do
    missing_fields = Enum.filter(required_fields, &(!Map.has_key?(data, &1)))

    if Enum.empty?(missing_fields) do
      changeset
    else
      add_error(
        changeset,
        :input_data,
        "missing required fields: #{Enum.join(missing_fields, ", ")}"
      )
    end
  end

  defp validate_output_data(changeset) do
    case get_field(changeset, :output_data) do
      nil -> add_error(changeset, :output_data, "is required for completed executions")
      data when is_map(data) -> changeset
      _ -> add_error(changeset, :output_data, "must be a valid map")
    end
  end

  defp validate_resource_usage(changeset) do
    case get_field(changeset, :resource_usage) do
      nil -> changeset
      data when is_map(data) -> changeset
      _ -> add_error(changeset, :resource_usage, "must be a valid map")
    end
  end

  defp maybe_put_completed_at(changeset, status) when status in ~w(completed failed timeout) do
    put_change(changeset, :completed_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  defp maybe_put_completed_at(changeset, _status), do: changeset

  defp maybe_put_execution_time(changeset, nil, completed_at) do
    case get_field(changeset, :started_at) do
      nil ->
        changeset

      started_at ->
        execution_time = DateTime.diff(completed_at, started_at, :millisecond)
        put_change(changeset, :execution_time_ms, execution_time)
    end
  end

  defp maybe_put_execution_time(changeset, execution_time_ms, _completed_at) do
    put_change(changeset, :execution_time_ms, execution_time_ms)
  end

  @doc """
  Returns the list of valid execution types
  """
  def execution_types, do: @execution_types

  @doc """
  Returns the list of valid statuses
  """
  def statuses, do: @statuses

  @doc """
  Checks if execution is in a terminal state
  """
  def terminal_status?(status) when status in ~w(completed failed timeout), do: true
  def terminal_status?(_status), do: false

  @doc """
  Checks if execution is currently running
  """
  def running?(execution), do: execution.status == "running"

  @doc """
  Checks if execution completed successfully
  """
  def successful?(execution), do: execution.status == "completed"
end
