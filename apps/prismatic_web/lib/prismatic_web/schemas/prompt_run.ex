defmodule PrismaticWeb.Schemas.PromptRun do
  @moduledoc """
  Schema for Prompt Runs - execution tracking and analytics.

  PromptRuns track every execution of a prompt template, providing comprehensive
  analytics and audit trails for prompt usage across the system. This enables:

  - Performance monitoring and optimization
  - Cost tracking and budgeting
  - Usage analytics and insights
  - Debugging and troubleshooting
  - Compliance and audit requirements

  ## Execution Context

  Each run captures the complete execution context:
  - Which prompt was executed
  - Who/what executed it (executor_type and executor_ref)
  - What variables were provided
  - The rendered content after variable substitution
  - Execution results and metrics

  ## Executor Types

  - `agent`: Executed by an AI agent (executor_ref = agent_id)
  - `user`: Executed by a user (executor_ref = user_id)
  - `system`: Executed by system process (executor_ref = process_name)
  - `api`: Executed via API (executor_ref = api_key_id)
  - `test`: Executed during testing (executor_ref = test_suite_id)

  ## Status Lifecycle

  1. `pending`: Run created but not started
  2. `running`: Execution in progress
  3. `completed`: Successfully completed
  4. `failed`: Execution failed with error
  5. `cancelled`: Execution was cancelled
  6. `timeout`: Execution timed out

  ## Usage Metrics

  The `usage` field stores execution metrics as a map:

      %{
        "tokens_input" => 150,
        "tokens_output" => 75,
        "tokens_total" => 225,
        "cost_usd" => 0.0045,
        "model" => "claude-sonnet-4",
        "provider" => "anthropic",
        "latency_ms" => 1250
      }
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.Prompt

  @type status :: :pending | :running | :completed | :failed | :cancelled | :timeout
  @type executor_type :: :agent | :user | :system | :api | :test

  @type t :: %__MODULE__{
          id: String.t(),
          prompt_id: String.t() | nil,
          executor_type: String.t(),
          executor_ref: String.t() | nil,
          vars: map(),
          rendered_content: String.t() | nil,
          status: status(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          duration_ms: integer() | nil,
          usage: map(),
          output: String.t() | nil,
          error_message: String.t() | nil,
          metadata: map(),
          prompt: Prompt.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :prompt]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prompt_runs" do
    # Execution context
    field(:executor_type, :string)
    field(:executor_ref, :string)
    field(:vars, :map, default: %{})
    field(:rendered_content, :string)

    # Execution status and timing
    field(:status, Ecto.Enum,
      values: [:pending, :running, :completed, :failed, :cancelled, :timeout],
      default: :pending
    )

    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)
    field(:duration_ms, :integer)

    # Results and metrics
    field(:usage, :map, default: %{})
    field(:output, :string)
    field(:error_message, :string)

    # Additional metadata
    field(:metadata, :map, default: %{})

    # Relationships
    belongs_to(:prompt, Prompt, foreign_key: :prompt_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for creating a new prompt run.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(run, attrs) do
    run
    |> cast(attrs, [
      :prompt_id,
      :executor_type,
      :executor_ref,
      :vars,
      :rendered_content,
      :status,
      :started_at,
      :completed_at,
      :duration_ms,
      :usage,
      :output,
      :error_message,
      :metadata
    ])
    |> validate_required([:executor_type, :status])
    |> validate_length(:executor_ref, max: 255)
    |> validate_length(:rendered_content, max: 200_000)
    |> validate_length(:output, max: 500_000)
    |> validate_length(:error_message, max: 5000)
    |> validate_executor_type()
    |> validate_vars()
    |> validate_usage()
    |> validate_metadata()
    |> validate_timing_consistency()
    |> foreign_key_constraint(:prompt_id)
  end

  @doc """
  Creates a changeset for updating a prompt run.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(run, attrs) do
    run
    |> cast(attrs, [
      :rendered_content,
      :status,
      :started_at,
      :completed_at,
      :duration_ms,
      :usage,
      :output,
      :error_message,
      :metadata
    ])
    |> validate_length(:rendered_content, max: 200_000)
    |> validate_length(:output, max: 500_000)
    |> validate_length(:error_message, max: 5000)
    |> validate_usage()
    |> validate_metadata()
    |> validate_timing_consistency()
    |> maybe_calculate_duration()
  end

  @doc """
  Creates a changeset for starting a prompt run.
  """
  @spec start_changeset(t(), map()) :: Ecto.Changeset.t()
  def start_changeset(run, attrs \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:microsecond)

    run
    |> cast(attrs, [:rendered_content, :metadata])
    |> put_change(:status, :running)
    |> put_change(:started_at, now)
    |> validate_length(:rendered_content, max: 200_000)
    |> validate_metadata()
  end

  @doc """
  Creates a changeset for completing a prompt run successfully.
  """
  @spec complete_changeset(t(), map()) :: Ecto.Changeset.t()
  def complete_changeset(run, attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:microsecond)

    run
    |> cast(attrs, [:output, :usage, :metadata])
    |> put_change(:status, :completed)
    |> put_change(:completed_at, now)
    |> validate_required([:output])
    |> validate_length(:output, max: 500_000)
    |> validate_usage()
    |> validate_metadata()
    |> maybe_calculate_duration()
  end

  @doc """
  Creates a changeset for failing a prompt run.
  """
  @spec fail_changeset(t(), String.t(), map()) :: Ecto.Changeset.t()
  def fail_changeset(run, error_message, attrs \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:microsecond)

    run
    |> cast(attrs, [:usage, :metadata])
    |> put_change(:status, :failed)
    |> put_change(:completed_at, now)
    |> put_change(:error_message, error_message)
    |> validate_required([:error_message])
    |> validate_length(:error_message, max: 5000)
    |> validate_usage()
    |> validate_metadata()
    |> maybe_calculate_duration()
  end

  @doc """
  Creates a changeset for cancelling a prompt run.
  """
  @spec cancel_changeset(t(), map()) :: Ecto.Changeset.t()
  def cancel_changeset(run, attrs \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:microsecond)

    run
    |> cast(attrs, [:metadata])
    |> put_change(:status, :cancelled)
    |> put_change(:completed_at, now)
    |> validate_metadata()
    |> maybe_calculate_duration()
  end

  @doc """
  Calculates the total cost for a prompt run based on usage metrics.

  Returns the cost in USD as a Decimal, or nil if usage data is insufficient.

  ## Examples

      iex> usage = %{"tokens_total" => 1000, "cost_usd" => 0.02}
      iex> PromptRun.calculate_cost(usage)
      #Decimal<0.02>

  """
  @spec calculate_cost(map()) :: Decimal.t() | nil
  def calculate_cost(usage) when is_map(usage) do
    case Map.get(usage, "cost_usd") do
      cost when is_number(cost) ->
        Decimal.new(cost)

      cost when is_binary(cost) ->
        Decimal.new(cost)

      _ ->
        nil
    end
  rescue
    _ -> nil
  end

  def calculate_cost(_), do: nil

  @doc """
  Gets the execution duration in milliseconds.

  Calculates duration from started_at and completed_at timestamps,
  or returns the stored duration_ms value.
  """
  @spec get_duration(t()) :: integer() | nil
  def get_duration(%__MODULE__{duration_ms: duration}) when is_integer(duration), do: duration

  def get_duration(%__MODULE__{started_at: started, completed_at: completed})
      when not is_nil(started) and not is_nil(completed) do
    DateTime.diff(completed, started, :millisecond)
  end

  def get_duration(_), do: nil

  # Private validation functions

  defp validate_executor_type(changeset) do
    valid_types = ["agent", "user", "system", "api", "test"]

    validate_change(changeset, :executor_type, fn :executor_type, type ->
      if type in valid_types do
        []
      else
        [executor_type: "must be one of: #{Enum.join(valid_types, ", ")}"]
      end
    end)
  end

  defp validate_vars(changeset) do
    validate_change(changeset, :vars, fn :vars, vars ->
      case vars do
        nil -> []
        %{} -> []
        _ -> [vars: "must be a map"]
      end
    end)
  end

  defp validate_usage(changeset) do
    validate_change(changeset, :usage, fn :usage, usage ->
      case usage do
        nil ->
          []

        %{} = usage_map ->
          validate_usage_fields(usage_map)

        _ ->
          [usage: "must be a map"]
      end
    end)
  end

  defp validate_usage_fields(usage) do
    _errors = []

    # Validate numeric fields
    numeric_fields = [
      "tokens_input",
      "tokens_output",
      "tokens_total",
      "cost_usd",
      "latency_ms"
    ]

    numeric_errors =
      Enum.reduce(numeric_fields, [], fn field, acc ->
        case Map.get(usage, field) do
          nil -> acc
          value when is_number(value) and value >= 0 -> acc
          _ -> ["#{field} must be a non-negative number" | acc]
        end
      end)

    # Validate string fields
    string_fields = ["model", "provider"]

    string_errors =
      Enum.reduce(string_fields, [], fn field, acc ->
        case Map.get(usage, field) do
          nil -> acc
          value when is_binary(value) and byte_size(value) <= 100 -> acc
          _ -> ["#{field} must be a string with max 100 characters" | acc]
        end
      end)

    case numeric_errors ++ string_errors do
      [] -> []
      errors -> [usage: "contains invalid fields: #{Enum.join(errors, ", ")}"]
    end
  end

  defp validate_metadata(changeset) do
    validate_change(changeset, :metadata, fn :metadata, metadata ->
      case metadata do
        nil -> []
        %{} -> []
        _ -> [metadata: "must be a map"]
      end
    end)
  end

  defp validate_timing_consistency(changeset) do
    started_at = get_field(changeset, :started_at)
    completed_at = get_field(changeset, :completed_at)

    case {started_at, completed_at} do
      {nil, nil} ->
        changeset

      {%DateTime{}, nil} ->
        changeset

      {nil, %DateTime{}} ->
        add_error(changeset, :completed_at, "cannot be set without started_at")

      {%DateTime{} = started, %DateTime{} = completed} ->
        if DateTime.compare(completed, started) in [:gt, :eq] do
          changeset
        else
          add_error(changeset, :completed_at, "must be after or equal to started_at")
        end

      _ ->
        changeset
    end
  end

  defp maybe_calculate_duration(changeset) do
    started_at = get_field(changeset, :started_at)
    completed_at = get_field(changeset, :completed_at)

    case {started_at, completed_at} do
      {%DateTime{} = started, %DateTime{} = completed} ->
        duration = DateTime.diff(completed, started, :millisecond)
        put_change(changeset, :duration_ms, duration)

      _ ->
        changeset
    end
  end
end
