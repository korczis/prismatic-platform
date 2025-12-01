defmodule PrismaticWeb.Prompts.Executor do
  @moduledoc """
  Behaviour for prompt execution adapters in the Prompt Hub system.

  This module defines the uniform interface that all execution adapters must implement
  to provide consistent prompt execution across different systems (LLM providers, agents, societies).

  ## Execution Modes

  Executors support two execution modes:

  - **Streaming Mode**: Returns a stream reference for real-time output
  - **Non-Streaming Mode**: Returns complete output with usage statistics

  ## Return Formats

  ### Streaming Mode
  ```elixir
  {:ok, %{stream_ref: reference(), run_id: String.t()}}
  ```

  ### Non-Streaming Mode
  ```elixir
  {:ok, %{
    output: String.t(),
    usage: %{
      tokens: integer(),
      cost: float(),
      latency_ms: integer()
    },
    run_id: String.t()
  }}
  ```

  ### Error Format
  ```elixir
  {:error, %{
    reason: atom(),
    message: String.t(),
    details: map()
  }}
  ```

  ## PubSub Integration

  All executors must publish events to the topic "prompts:run:RUN_ID":

  - `:start` - Execution started
  - `:chunk` - Streaming chunk received (streaming mode only)
  - `:complete` - Execution completed successfully
  - `:error` - Execution failed
  - `:timeout` - Execution timed out
  - `:stats` - Usage statistics available

  ## Security Requirements

  - Input validation and sanitization
  - Output content filtering
  - Rate limiting and resource management
  - Audit logging for all executions

  ## Examples

      # Non-streaming execution
      {:ok, result} = MyAdapter.execute(rendered_text, %{
        mode: :sync,
        timeout: 30_000,
        model: "gpt-4"
      })

      # Streaming execution
      {:ok, %{stream_ref: ref}} = MyAdapter.execute(rendered_text, %{
        mode: :stream,
        timeout: 60_000,
        model: "gpt-4"
      })

  """

  @type rendered_text :: String.t()
  @type execution_opts :: %{
          mode: :sync | :stream,
          timeout: pos_integer(),
          run_id: String.t(),
          user_id: String.t() | nil,
          context: map()
        }

  @type sync_result :: %{
          output: String.t(),
          usage: %{
            tokens: integer(),
            cost: float(),
            latency_ms: integer()
          },
          run_id: String.t()
        }

  @type stream_result :: %{
          stream_ref: reference(),
          run_id: String.t()
        }

  @type error_result :: %{
          reason: atom(),
          message: String.t(),
          details: map()
        }

  @type execution_result ::
          {:ok, sync_result() | stream_result()}
          | {:error, error_result()}

  @doc """
  Executes a rendered prompt with the specified options.

  ## Parameters

  - `rendered_text` - The fully rendered prompt text (variables already substituted)
  - `opts` - Execution options including mode, timeout, and adapter-specific settings

  ## Required Options

  - `:mode` - Execution mode (`:sync` or `:stream`)
  - `:timeout` - Maximum execution time in milliseconds
  - `:run_id` - Unique identifier for this execution
  - `:user_id` - User identifier for audit logging (optional)

  ## Adapter-Specific Options

  Each adapter may define additional options:

  - **Provider Adapter**: :model, :temperature, :max_tokens, :system_prompt
  - **Agent Adapter**: :agent_id, :capabilities, :context
  - **Society Adapter**: :society_id, :strategy, :coordination_mode

  ## Error Handling

  Adapters must handle and categorize errors appropriately:

  - `:timeout` - Execution exceeded timeout
  - `:rate_limit` - Rate limit exceeded
  - `:invalid_input` - Input validation failed
  - `:service_unavailable` - External service unavailable
  - `:authentication_failed` - Authentication/authorization failed
  - `:quota_exceeded` - Usage quota exceeded
  - `:internal_error` - Unexpected internal error

  """
  @callback execute(rendered_text(), execution_opts()) :: execution_result()

  @doc """
  Returns the capabilities and configuration of this executor.

  This function provides metadata about what the executor can do,
  its current status, and configuration options.

  ## Return Format

  ```elixir
  %{
    name: String.t(),
    type: :provider | :agent | :society,
    status: :available | :unavailable | :degraded,
    capabilities: [atom()],
    config: map(),
    health: %{
      last_check: DateTime.t(),
      response_time_ms: integer(),
      error_rate: float()
    }
  }
  ```

  """
  @callback get_info() :: map()

  @doc """
  Validates that the executor can handle the given execution options.

  This function should perform pre-flight validation without actually
  executing the prompt. It's used for capability matching and error
  prevention.

  ## Examples

      iex> MyAdapter.validate_options(%{mode: :stream, model: "gpt-4"})
      :ok

      iex> MyAdapter.validate_options(%{mode: :stream, model: "unsupported"})
      {:error, "Model 'unsupported' is not available"}

  """
  @callback validate_options(execution_opts()) :: :ok | {:error, String.t()}

  @optional_callbacks [get_info: 0, validate_options: 1]

  @doc """
  Generates a unique run ID for execution tracking.

  Run IDs are used for PubSub topics, audit logging, and result correlation.
  """
  @spec generate_run_id() :: String.t()
  def generate_run_id do
    16
    |> :crypto.strong_rand_bytes()
    |> Base.encode16(case: :lower)
  end

  @doc """
  Validates common execution options.

  This function validates the standard options that all executors should support.
  Individual adapters can extend this validation with their own requirements.
  """
  @spec validate_common_options(execution_opts()) :: :ok | {:error, String.t()}
  def validate_common_options(opts) when is_map(opts) do
    with :ok <- validate_mode(opts),
         :ok <- validate_timeout(opts) do
      validate_run_id(opts)
    end
  end

  def validate_common_options(_), do: {:error, "Options must be a map"}

  @doc """
  Publishes an execution event to PubSub.

  All adapters should use this function to ensure consistent event publishing.
  """
  @spec publish_event(String.t(), atom(), map()) :: :ok
  def publish_event(run_id, event_type, payload \\ %{}) do
    topic = "prompts:run:#{run_id}"

    event = %{
      type: event_type,
      run_id: run_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      payload: payload
    }

    Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {:prompt_execution, event})
  end

  @doc """
  Creates a standardized error result.

  This function ensures consistent error formatting across all adapters.
  """
  @spec error_result(atom(), String.t(), map()) :: {:error, error_result()}
  def error_result(reason, message, details \\ %{}) do
    {:error,
     %{
       reason: reason,
       message: message,
       details: details
     }}
  end

  @doc """
  Creates a standardized success result for sync mode.
  """
  @spec sync_result(String.t(), String.t(), map()) :: {:ok, sync_result()}
  def sync_result(output, run_id, usage) do
    {:ok,
     %{
       output: output,
       usage: usage,
       run_id: run_id
     }}
  end

  @doc """
  Creates a standardized success result for stream mode.
  """
  @spec stream_result(reference(), String.t()) :: {:ok, stream_result()}
  def stream_result(stream_ref, run_id) do
    {:ok,
     %{
       stream_ref: stream_ref,
       run_id: run_id
     }}
  end

  # Private validation functions

  defp validate_mode(%{mode: mode}) when mode in [:sync, :stream], do: :ok
  defp validate_mode(%{mode: mode}), do: {:error, "Invalid mode: #{inspect(mode)}. Must be :sync or :stream"}
  defp validate_mode(_), do: {:error, "Missing required option: mode"}

  defp validate_timeout(%{timeout: timeout}) when is_integer(timeout) and timeout > 0, do: :ok

  defp validate_timeout(%{timeout: timeout}),
    do: {:error, "Invalid timeout: #{inspect(timeout)}. Must be a positive integer"}

  defp validate_timeout(_), do: {:error, "Missing required option: timeout"}

  defp validate_run_id(%{run_id: run_id}) when is_binary(run_id) and byte_size(run_id) > 0, do: :ok

  defp validate_run_id(%{run_id: run_id}),
    do: {:error, "Invalid run_id: #{inspect(run_id)}. Must be a non-empty string"}

  defp validate_run_id(_), do: {:error, "Missing required option: run_id"}

  # INTEGRATION_SEAM: External systems can implement this behaviour to create custom
  # execution adapters for specialized prompt execution environments.
end
