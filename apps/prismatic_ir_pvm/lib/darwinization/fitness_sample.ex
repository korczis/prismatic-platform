defmodule Darwinization.FitnessSample do
  @moduledoc """
  Individual outcome record for lineage fitness tracking.

  Represents a single execution outcome with metrics that contribute
  to aggregated fitness statistics.

  ## Fields

  ### Required
  - `lineage_id` - ID of lineage that handled the request
  - `task_type` - Type of task executed
  - `success?` - Whether execution succeeded
  - `timestamp` - When the execution completed

  ### Performance
  - `latency_ms` - Execution duration in milliseconds
  - `cost_units` - Resource consumption (tokens, API calls, etc.)

  ### Quality
  - `ir_lint_errors` - Number of IR linting errors (if applicable)
  - `ir_lint_warnings` - Number of IR linting warnings (if applicable)

  ### Context
  - `session_id` - Session identifier for tracing
  - `metadata` - Additional context and debug info

  ## Examples

      sample = %FitnessSample{
        lineage_id: "lin_abc123",
        task_type: "email_investigation",
        success?: true,
        latency_ms: 1250.5,
        cost_units: 850,
        ir_lint_errors: 0,
        ir_lint_warnings: 1,
        session_id: "session_xyz789",
        timestamp: DateTime.utc_now(),
        metadata: %{
          provider: :anthropic,
          model: "claude-3-5-sonnet",
          complexity: :medium
        }
      }
  """

  @enforce_keys [:lineage_id, :task_type, :success?, :timestamp]
  defstruct [
    # Required identification
    :lineage_id,
    :task_type,
    :success?,
    :timestamp,

    # Performance metrics
    latency_ms: nil,
    cost_units: nil,

    # Quality metrics
    ir_lint_errors: 0,
    ir_lint_warnings: 0,

    # Context
    session_id: nil,
    metadata: %{}
  ]

  @type lineage_id :: String.t()
  @type task_type :: String.t()

  @type t :: %__MODULE__{
    lineage_id: lineage_id(),
    task_type: task_type(),
    success?: boolean(),
    timestamp: DateTime.t(),
    latency_ms: float() | nil,
    cost_units: non_neg_integer() | nil,
    ir_lint_errors: non_neg_integer(),
    ir_lint_warnings: non_neg_integer(),
    session_id: String.t() | nil,
    metadata: map()
  }

  @doc """
  Creates a new fitness sample with validation.

  ## Parameters

  - `attrs` - Map of sample attributes

  ## Returns

  - `{:ok, sample}` - Valid sample
  - `{:error, reason}` - Validation error

  ## Examples

      {:ok, sample} = FitnessSample.new(%{
        lineage_id: "lin_123",
        task_type: "email_investigation",
        success?: true,
        latency_ms: 1200.0,
        cost_units: 850
      })
  """
  @spec new(map()) :: {:ok, t()} | {:error, term()}
  @doc """
  Executes new.

    iex> Darwinization.FitnessSample.new(%{})
    result

    iex> Darwinization.FitnessSample.new(%{})
    result

    iex> Darwinization.FitnessSample.new(%{})
    result
  """
  def new(attrs) do
    sample = attrs
    |> put_timestamp()
    |> then(&struct(__MODULE__, &1))

    case validate(sample) do
      :ok -> {:ok, sample}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Creates a success sample.

  ## Parameters

  - `lineage_id` - Lineage that handled the request
  - `task_type` - Type of task
  - `latency_ms` - Execution time
  - `opts` - Additional options

  ## Examples

      sample = FitnessSample.success("lin_123", "email_investigation", 1200.0,
        cost_units: 850,
        session_id: "session_abc"
      )
  """
  @spec success(lineage_id(), task_type(), float(), keyword()) :: {:ok, t()} | {:error, term()}
  @doc """
  Executes success.

    iex> Darwinization.FitnessSample.success("id_1", arg_1, arg_1, arg_1)
    result

    iex> Darwinization.FitnessSample.success("id_2", arg_2, arg_2, arg_2)
    result

    iex> Darwinization.FitnessSample.success("id_3", arg_3, arg_3, arg_3)
    result
  """
  def success(lineage_id, task_type, latency_ms, opts \\ []) do
    attrs = opts
    |> Keyword.put(:lineage_id, lineage_id)
    |> Keyword.put(:task_type, task_type)
    |> Keyword.put(:success?, true)
    |> Keyword.put(:latency_ms, latency_ms)
    |> Map.new()

    new(attrs)
  end

  @doc """
  Creates a failure sample.

  ## Parameters

  - `lineage_id` - Lineage that handled the request
  - `task_type` - Type of task
  - `latency_ms` - Execution time (may be partial)
  - `opts` - Additional options

  ## Examples

      sample = FitnessSample.failure("lin_123", "email_investigation", 500.0,
        session_id: "session_abc",
        metadata: %{error: "timeout"}
      )
  """
  @spec failure(lineage_id(), task_type(), float(), keyword()) :: {:ok, t()} | {:error, term()}
  @doc """
  Executes failure.

    iex> Darwinization.FitnessSample.failure("id_1", arg_1, arg_1, arg_1)
    result

    iex> Darwinization.FitnessSample.failure("id_2", arg_2, arg_2, arg_2)
    result

    iex> Darwinization.FitnessSample.failure("id_3", arg_3, arg_3, arg_3)
    result
  """
  def failure(lineage_id, task_type, latency_ms, opts \\ []) do
    attrs = opts
    |> Keyword.put(:lineage_id, lineage_id)
    |> Keyword.put(:task_type, task_type)
    |> Keyword.put(:success?, false)
    |> Keyword.put(:latency_ms, latency_ms)
    |> Map.new()

    new(attrs)
  end

  @doc """
  Validates a fitness sample.

  Checks:
  - Required fields present and valid types
  - Lineage ID format
  - Task type format
  - Numeric fields are positive
  - Timestamp is valid

  ## Examples

      :ok = FitnessSample.validate(sample)
      {:error, :invalid_lineage_id} = FitnessSample.validate(bad_sample)
  """
  @spec validate(t()) :: :ok | {:error, term()}
  @doc """
  Executes validate.

    iex> Darwinization.FitnessSample.validate(match_1)
    result

    iex> Darwinization.FitnessSample.validate(match_2)
    result

    iex> Darwinization.FitnessSample.validate(match_3)
    result
  """
  def validate(%__MODULE__{} = sample) do
    with :ok <- validate_required_fields(sample),
         :ok <- validate_lineage_id(sample.lineage_id),
         :ok <- validate_task_type(sample.task_type),
         :ok <- validate_numeric_fields(sample),
         :ok <- validate_timestamp(sample.timestamp) do
      :ok
    end
  end

  @doc """
  Converts sample to map for serialization.

  ## Examples

      map = FitnessSample.to_map(sample)
      # => %{lineage_id: "lin_123", ...}
  """
  @spec to_map(t()) :: map()
  @doc """
  Converts to map.

    iex> Darwinization.FitnessSample.to_map(match_1)
    converted_value

    iex> Darwinization.FitnessSample.to_map(match_2)
    converted_value

    iex> Darwinization.FitnessSample.to_map(match_3)
    converted_value
  """
  def to_map(%__MODULE__{} = sample) do
    Map.from_struct(sample)
  end

  @doc """
  Creates sample from map (for deserialization).

  ## Examples

      {:ok, sample} = FitnessSample.from_map(map)
  """
  @spec from_map(map()) :: {:ok, t()} | {:error, term()}
  @doc """
  Creates from map given map.

    iex> Darwinization.FitnessSample.from_map(%{})
    created_value

    iex> Darwinization.FitnessSample.from_map(%{})
    created_value

    iex> Darwinization.FitnessSample.from_map(%{})
    created_value
  """
  def from_map(map) when is_map(map) do
    # Convert string keys to atom keys if needed
    attrs = map
    |> Enum.map(fn
      {key, value} when is_binary(key) -> {String.to_existing_atom(key), value}
      {key, value} when is_atom(key) -> {key, value}
    end)
    |> Map.new()

    new(attrs)
  end

  # Private helper functions

  defp put_timestamp(attrs) when is_map(attrs) do
    Map.put_new(attrs, :timestamp, DateTime.utc_now())
  end

  defp put_timestamp(attrs) when is_list(attrs) do
    Keyword.put_new(attrs, :timestamp, DateTime.utc_now())
  end

  defp validate_required_fields(%__MODULE__{} = sample) do
    required = [:lineage_id, :task_type, :success?, :timestamp]

    missing = Enum.filter(required, fn field ->
      Map.get(sample, field) |> is_nil()
    end)

    case missing do
      [] -> :ok
      fields -> {:error, {:missing_required_fields, fields}}
    end
  end

  defp validate_lineage_id(lineage_id) when is_binary(lineage_id) do
    if lineage_id != "" do
      :ok
    else
      {:error, :invalid_lineage_id}
    end
  end
  defp validate_lineage_id(_), do: {:error, :invalid_lineage_id}

  defp validate_task_type(task_type) when is_binary(task_type) do
    if task_type != "" and Regex.match?(~r/^[a-z_]+$/, task_type) do
      :ok
    else
      {:error, :invalid_task_type}
    end
  end
  defp validate_task_type(_), do: {:error, :invalid_task_type}

  defp validate_numeric_fields(%__MODULE__{} = sample) do
    with :ok <- validate_positive_number(sample.latency_ms, :latency_ms),
         :ok <- validate_non_negative_integer(sample.cost_units, :cost_units),
         :ok <- validate_non_negative_integer(sample.ir_lint_errors, :ir_lint_errors),
         :ok <- validate_non_negative_integer(sample.ir_lint_warnings, :ir_lint_warnings) do
      :ok
    end
  end

  defp validate_positive_number(nil, _field), do: :ok
  defp validate_positive_number(value, _field) when is_number(value) and value > 0, do: :ok
  defp validate_positive_number(_, field), do: {:error, {:invalid_positive_number, field}}

  defp validate_non_negative_integer(nil, _field), do: :ok
  defp validate_non_negative_integer(value, _field) when is_integer(value) and value >= 0, do: :ok
  defp validate_non_negative_integer(_, field), do: {:error, {:invalid_non_negative_integer, field}}

  defp validate_timestamp(%DateTime{}), do: :ok
  defp validate_timestamp(_), do: {:error, :invalid_timestamp}
end
