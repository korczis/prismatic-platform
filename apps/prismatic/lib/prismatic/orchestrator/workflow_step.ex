defmodule Prismatic.Orchestrator.WorkflowStep do
  @moduledoc """
  Individual workflow step with dynamic agent selection and execution tracking.

  Represents a single unit of work within a workflow that can be executed
  by dynamically selected agents based on patterns and capabilities.

  ## Core Concepts

  **Step**: Unit of work with inputs, outputs, and agent selection criteria
  **Agent Selection**: Dynamic agent selection at runtime (pattern/capability/priority/conditional)
  **Retry Policy**: Configurable retry behavior for failed executions
  **Timeout**: Maximum execution time before timeout

  ## Structure

      %WorkflowStep{
        id: "step1",
        name: "email_analysis",
        description: "Analyze email for OSINT intelligence",
        agent_selector: %{strategy: :pattern, pattern: "email-*"},
        input: %{email: "test@example.com"},
        output: nil,
        status: :pending,
        retry_count: 0,
        max_retries: 3,
        timeout_ms: 30_000,
        metadata: %{priority: :high}
      }

  ## Agent Selection Strategies

  - `:static` - Fixed agent ID
  - `:pattern` - Agent name pattern matching (e.g., "email-*")
  - `:capability` - Select by capability tags
  - `:priority` - Load-balanced by priority
  - `:conditional` - Runtime condition evaluation

  ## Usage

      # Create step from definition
      step = WorkflowStep.from_definition(%{
        id: "step1",
        name: "email_analysis",
        agent_pattern: "email-*"
      })

      # Validate step
      :ok = WorkflowStep.validate(step)

      # Update step status
      {:ok, step} = WorkflowStep.update_status(step, :running)

      # Mark completed with output
      {:ok, step} = WorkflowStep.complete(step, output_data)
  """

  @enforce_keys [:id, :name, :agent_selector, :status]
  defstruct [
    :id,
    :name,
    :description,
    :agent_selector,
    :input,
    :output,
    :status,
    :retry_count,
    :max_retries,
    :timeout_ms,
    :metadata,
    :error,
    :started_at,
    :completed_at
  ]

  @type step_status ::
          :pending | :running | :completed | :failed | :skipped | :cancelled

  @type agent_selector :: %{
          strategy: :static | :pattern | :capability | :priority | :conditional
        }

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          agent_selector: agent_selector(),
          input: map() | nil,
          output: term() | nil,
          status: step_status(),
          retry_count: non_neg_integer(),
          max_retries: non_neg_integer(),
          timeout_ms: pos_integer(),
          metadata: map(),
          error: term() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil
        }

  @default_timeout 30_000
  @default_max_retries 3

  @doc """
  Create workflow step from definition map.

  ## Parameters

  - `definition` - Step definition map with required keys:
    - `:id` - Step ID (string)
    - `:name` - Step name (string)
    - `:agent_pattern` - Agent selection pattern (string), OR
    - `:agent_id` - Fixed agent ID (string), OR
    - `:agent_capabilities` - Required capabilities (list), OR
    - `:agent_selector` - Full selector map

  ## Optional Keys

  - `:description` - Step description
  - `:input` - Input data for step
  - `:max_retries` - Maximum retry attempts (default: 3)
  - `:timeout_ms` - Timeout in milliseconds (default: 30,000)
  - `:metadata` - Additional metadata

  ## Returns

  WorkflowStep struct with parsed agent selector.

  ## Examples

      iex> definition = %{
      ...>   id: "step1",
      ...>   name: "email_analysis",
      ...>   agent_pattern: "email-*"
      ...> }
      iex> step = WorkflowStep.from_definition(definition)
      iex> step.name
      "email_analysis"
      iex> step.agent_selector.strategy
      :pattern
      iex> step.status
      :pending

      iex> definition = %{
      ...>   id: "step2",
      ...>   name: "domain_check",
      ...>   agent_id: "domain-intelligence-specialist"
      ...> }
      iex> step = WorkflowStep.from_definition(definition)
      iex> step.agent_selector.strategy
      :static
      iex> step.agent_selector.agent_id
      "domain-intelligence-specialist"
  """
  @spec from_definition(map()) :: t()
  def from_definition(definition) when is_map(definition) do
    %__MODULE__{
      id: Map.get(definition, :id) || raise(ArgumentError, "Step id is required"),
      name: Map.get(definition, :name) || raise(ArgumentError, "Step name is required"),
      description: Map.get(definition, :description),
      agent_selector: parse_agent_selector(definition),
      input: Map.get(definition, :input),
      output: nil,
      status: :pending,
      retry_count: 0,
      max_retries: Map.get(definition, :max_retries) || @default_max_retries,
      timeout_ms: Map.get(definition, :timeout_ms) || @default_timeout,
      metadata: Map.get(definition, :metadata, %{}),
      error: nil,
      started_at: nil,
      completed_at: nil
    }
  end

  @doc """
  Validate workflow step structure.

  ## Validation Rules

  1. Step ID and name must be non-empty strings
  2. Agent selector must be valid
  3. Timeout must be positive integer
  4. Max retries must be non-negative integer
  5. Status must be valid step_status()

  ## Returns

  - `:ok` - Step is valid
  - `{:error, reason}` - Validation failed

  ## Examples

      iex> definition = %{id: "step1", name: "test", agent_pattern: "test-*"}
      iex> step = WorkflowStep.from_definition(definition)
      iex> WorkflowStep.validate(step)
      :ok

      iex> definition = %{id: "", name: "test", agent_pattern: "test-*"}
      iex> step = WorkflowStep.from_definition(definition)
      iex> WorkflowStep.validate(step)
      {:error, :invalid_id}
  """
  @spec validate(t()) :: :ok | {:error, term()}
  def validate(%__MODULE__{} = step) do
    with :ok <- validate_id(step),
         :ok <- validate_name(step),
         :ok <- validate_agent_selector(step),
         :ok <- validate_timeout(step),
         :ok <- validate_retries(step) do
      :ok
    end
  end

  @doc """
  Update step status with timestamp tracking.

  ## Parameters

  - `step` - Step struct to update
  - `new_status` - New status value

  ## Returns

  `{:ok, updated_step}` with appropriate timestamps.

  ## Examples

      iex> definition = %{id: "step1", name: "test", agent_pattern: "test-*"}
      iex> step = WorkflowStep.from_definition(definition)
      iex> {:ok, updated} = WorkflowStep.update_status(step, :running)
      iex> updated.status
      :running
      iex> is_struct(updated.started_at, DateTime)
      true
  """
  @spec update_status(t(), step_status()) :: {:ok, t()}
  def update_status(%__MODULE__{} = step, new_status) when is_atom(new_status) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_step =
      case new_status do
        :running ->
          %{step | status: new_status, started_at: now}

        status when status in [:completed, :failed, :skipped, :cancelled] ->
          %{step | status: new_status, completed_at: now}

        _ ->
          %{step | status: new_status}
      end

    {:ok, updated_step}
  end

  @doc """
  Complete step with output data.

  ## Parameters

  - `step` - Step struct to complete
  - `output` - Step execution output

  ## Returns

  `{:ok, completed_step}` with output and timestamps.

  ## Examples

      iex> definition = %{id: "step1", name: "test", agent_pattern: "test-*"}
      iex> step = WorkflowStep.from_definition(definition)
      iex> {:ok, running} = WorkflowStep.update_status(step, :running)
      iex> output = %{result: "success", data: [1, 2, 3]}
      iex> {:ok, completed} = WorkflowStep.complete(running, output)
      iex> completed.status
      :completed
      iex> completed.output
      %{result: "success", data: [1, 2, 3]}
  """
  @spec complete(t(), term()) :: {:ok, t()}
  def complete(%__MODULE__{} = step, output) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    completed_step = %{
      step
      | status: :completed,
        output: output,
        completed_at: now,
        error: nil
    }

    {:ok, completed_step}
  end

  @doc """
  Fail step with error information.

  ## Parameters

  - `step` - Step struct to fail
  - `error` - Error information

  ## Returns

  `{:ok, failed_step}` with error and timestamps.

  ## Examples

      iex> definition = %{id: "step1", name: "test", agent_pattern: "test-*"}
      iex> step = WorkflowStep.from_definition(definition)
      iex> {:ok, running} = WorkflowStep.update_status(step, :running)
      iex> error = %{reason: :timeout, message: "Step timed out"}
      iex> {:ok, failed} = WorkflowStep.fail(running, error)
      iex> failed.status
      :failed
      iex> failed.error
      %{reason: :timeout, message: "Step timed out"}
  """
  @spec fail(t(), term()) :: {:ok, t()}
  def fail(%__MODULE__{} = step, error) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    failed_step = %{
      step
      | status: :failed,
        error: error,
        completed_at: now,
        output: nil
    }

    {:ok, failed_step}
  end

  @doc """
  Increment retry count for failed step.

  ## Parameters

  - `step` - Step struct to retry

  ## Returns

  - `{:ok, step}` - Retry count incremented, ready for retry
  - `{:error, :max_retries_exceeded}` - Cannot retry further

  ## Examples

      iex> definition = %{id: "step1", name: "test", agent_pattern: "test-*", max_retries: 2}
      iex> step = WorkflowStep.from_definition(definition)
      iex> {:ok, retry1} = WorkflowStep.increment_retry(step)
      iex> retry1.retry_count
      1
      iex> {:ok, retry2} = WorkflowStep.increment_retry(retry1)
      iex> retry2.retry_count
      2
      iex> WorkflowStep.increment_retry(retry2)
      {:error, :max_retries_exceeded}
  """
  @spec increment_retry(t()) :: {:ok, t()} | {:error, :max_retries_exceeded}
  def increment_retry(%__MODULE__{retry_count: count, max_retries: max} = step)
      when count < max do
    {:ok, %{step | retry_count: count + 1, status: :pending, error: nil}}
  end

  def increment_retry(%__MODULE__{}), do: {:error, :max_retries_exceeded}

  @doc """
  Check if step can be retried.

  ## Returns

  `true` if retry_count < max_retries, `false` otherwise.

  ## Examples

      iex> definition = %{id: "step1", name: "test", agent_pattern: "test-*", max_retries: 2}
      iex> step = WorkflowStep.from_definition(definition)
      iex> WorkflowStep.can_retry?(step)
      true
      iex> step = %{step | retry_count: 2}
      iex> WorkflowStep.can_retry?(step)
      false
  """
  @spec can_retry?(t()) :: boolean()
  def can_retry?(%__MODULE__{retry_count: count, max_retries: max}), do: count < max

  @doc """
  Get step execution summary.

  ## Returns

  Map with step metadata and execution statistics.

  ## Examples

      iex> definition = %{id: "step1", name: "test", agent_pattern: "email-*"}
      iex> step = WorkflowStep.from_definition(definition)
      iex> summary = WorkflowStep.summary(step)
      iex> summary.id
      "step1"
      iex> summary.status
      :pending
      iex> summary.retry_count
      0
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = step) do
    %{
      id: step.id,
      name: step.name,
      description: step.description,
      status: step.status,
      agent_selector: step.agent_selector,
      retry_count: step.retry_count,
      max_retries: step.max_retries,
      timeout_ms: step.timeout_ms,
      has_output: !is_nil(step.output),
      has_error: !is_nil(step.error),
      started_at: step.started_at,
      completed_at: step.completed_at
    }
  end

  # === Private Helpers ===

  @spec parse_agent_selector(map()) :: agent_selector()
  defp parse_agent_selector(%{agent_selector: selector}) when is_map(selector), do: selector

  defp parse_agent_selector(%{agent_pattern: pattern}) when is_binary(pattern) do
    %{strategy: :pattern, pattern: pattern}
  end

  defp parse_agent_selector(%{agent_id: agent_id}) when is_binary(agent_id) do
    %{strategy: :static, agent_id: agent_id}
  end

  defp parse_agent_selector(%{agent_capabilities: capabilities}) when is_list(capabilities) do
    %{strategy: :capability, capabilities: capabilities}
  end

  defp parse_agent_selector(_definition) do
    raise ArgumentError,
          "Step must have agent_selector, agent_pattern, agent_id, or agent_capabilities"
  end

  # === Validation Helpers ===

  @spec validate_id(t()) :: :ok | {:error, :invalid_id}
  defp validate_id(%__MODULE__{id: id}) when is_binary(id) and byte_size(id) > 0, do: :ok
  defp validate_id(_), do: {:error, :invalid_id}

  @spec validate_name(t()) :: :ok | {:error, :invalid_name}
  defp validate_name(%__MODULE__{name: name}) when is_binary(name) and byte_size(name) > 0,
    do: :ok

  defp validate_name(_), do: {:error, :invalid_name}

  @spec validate_agent_selector(t()) :: :ok | {:error, :invalid_agent_selector}
  defp validate_agent_selector(%__MODULE__{agent_selector: %{strategy: strategy}})
       when strategy in [:static, :pattern, :capability, :priority, :conditional],
       do: :ok

  defp validate_agent_selector(_), do: {:error, :invalid_agent_selector}

  @spec validate_timeout(t()) :: :ok | {:error, :invalid_timeout}
  defp validate_timeout(%__MODULE__{timeout_ms: timeout})
       when is_integer(timeout) and timeout > 0,
       do: :ok

  defp validate_timeout(_), do: {:error, :invalid_timeout}

  @spec validate_retries(t()) :: :ok | {:error, :invalid_retries}
  defp validate_retries(%__MODULE__{max_retries: max, retry_count: count})
       when is_integer(max) and max >= 0 and is_integer(count) and count >= 0 and count <= max,
       do: :ok

  defp validate_retries(_), do: {:error, :invalid_retries}
end
