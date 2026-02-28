defmodule PrismaticWeb.LLM.Gateway.Errors do
  @moduledoc """
  Gateway-specific error types with context enrichment.

  Provides granular error categorization for Gateway operations,
  enabling precise error handling and better debugging.

  ## Error Types

  ### Connection Errors
  - `:connection_timeout` - Connection attempt timed out
  - `:connection_refused` - Connection actively refused by runtime
  - `:connection_reset` - Connection reset by runtime

  ### Runtime Errors
  - `:runtime_unavailable` - Runtime not available or not started
  - `:runtime_not_found` - Specified runtime not configured
  - `:no_healthy_runtime` - No healthy runtime available for auto-selection

  ### Model Errors
  - `:invalid_model` - Model not found or invalid model ID
  - `:model_not_loaded` - Model exists but not loaded in runtime
  - `:unsupported_model` - Model not supported by runtime

  ### Request Errors
  - `:invalid_request` - Request parameters invalid or missing
  - `:rate_limit_exceeded` - Rate limit exceeded for runtime
  - `:request_timeout` - Request timed out during processing
  - `:authentication_failed` - Authentication with runtime failed

  ### Streaming Errors
  - `:stream_interrupted` - Active stream was interrupted
  - `:stream_not_found` - Stream reference not found or already stopped
  - `:stream_failed` - Stream failed to start or process

  ## Usage

      iex> error = create_error(:connection_timeout,
      ...>   runtime: :ollama,
      ...>   endpoint: "http://localhost:11434",
      ...>   timeout_ms: 5000
      ...> )
      iex> error.type
      :connection_timeout
      iex> error.message
      "Connection timeout: ollama at http://localhost:11434 (5000ms)"
  """

  @type error_type ::
          :connection_timeout
          | :connection_refused
          | :connection_reset
          | :runtime_unavailable
          | :runtime_not_found
          | :no_healthy_runtime
          | :invalid_model
          | :model_not_loaded
          | :unsupported_model
          | :invalid_request
          | :rate_limit_exceeded
          | :request_timeout
          | :authentication_failed
          | :stream_interrupted
          | :stream_not_found
          | :stream_failed

  @type error_context :: %{
          required(:runtime) => atom(),
          required(:timestamp) => DateTime.t(),
          optional(atom()) => term()
        }

  @type gateway_error :: %{
          type: error_type(),
          message: String.t(),
          context: error_context(),
          recovery_suggestion: String.t() | nil
        }

  @doc """
  Create a structured Gateway error with context enrichment.

  ## Parameters

    * `type` - Error type atom (see module docs for available types)
    * `context` - Map of contextual information about the error

  ## Returns

    Gateway error map with type, message, context, and recovery suggestion

  ## Examples

      iex> create_error(:connection_timeout, runtime: :ollama, timeout_ms: 5000)
      %{
        type: :connection_timeout,
        message: "Connection timeout: ollama (5000ms)",
        context: %{runtime: :ollama, timeout_ms: 5000, timestamp: ~U[...]},
        recovery_suggestion: "Check if Ollama is running and accessible..."
      }
  """
  @spec create_error(error_type(), keyword() | map()) :: gateway_error()
  def create_error(type, context \\ %{}) when is_atom(type) do
    context_map =
      context
      |> Map.new()
      |> Map.put_new(:timestamp, DateTime.truncate(DateTime.utc_now(), :second))

    %{
      type: type,
      message: build_error_message(type, context_map),
      context: context_map,
      recovery_suggestion: suggest_recovery(type, context_map)
    }
  end

  @doc """
  Check if an error is retriable based on error type.

  ## Examples

      iex> retriable?(:connection_timeout)
      true

      iex> retriable?(:invalid_model)
      false
  """
  @spec retriable?(error_type()) :: boolean()
  def retriable?(error_type) do
    error_type in [
      :connection_timeout,
      :connection_reset,
      :runtime_unavailable,
      :rate_limit_exceeded,
      :request_timeout,
      :stream_interrupted
    ]
  end

  @doc """
  Get suggested retry delay in milliseconds for retriable errors.

  ## Examples

      iex> retry_delay(:connection_timeout, attempt: 1)
      1000

      iex> retry_delay(:connection_timeout, attempt: 3)
      4000
  """
  @spec retry_delay(error_type(), keyword()) :: non_neg_integer()
  def retry_delay(error_type, opts \\ []) do
    attempt = Keyword.get(opts, :attempt, 1)
    base_delay = base_delay_for_type(error_type)

    # Exponential backoff: base * 2^(attempt - 1)
    round(base_delay * :math.pow(2, attempt - 1))
  end

  # Private Functions

  defp build_error_message(:connection_timeout, %{runtime: runtime, timeout_ms: timeout}) do
    "Connection timeout: #{runtime} (#{timeout}ms)"
  end

  defp build_error_message(:connection_timeout, %{runtime: runtime}) do
    "Connection timeout: #{runtime}"
  end

  defp build_error_message(:connection_refused, %{runtime: runtime, endpoint: endpoint}) do
    "Connection refused: #{runtime} at #{endpoint}"
  end

  defp build_error_message(:connection_refused, %{runtime: runtime}) do
    "Connection refused: #{runtime}"
  end

  defp build_error_message(:connection_reset, %{runtime: runtime}) do
    "Connection reset by #{runtime}"
  end

  defp build_error_message(:runtime_unavailable, %{runtime: runtime}) do
    "Runtime unavailable: #{runtime} is not running or not accessible"
  end

  defp build_error_message(:runtime_not_found, %{runtime: runtime}) do
    "Runtime not found: #{runtime} is not configured in Gateway"
  end

  defp build_error_message(:no_healthy_runtime, _context) do
    "No healthy runtime available for automatic selection"
  end

  defp build_error_message(:invalid_model, %{model: model, runtime: runtime}) do
    "Invalid model: '#{model}' not found in #{runtime}"
  end

  defp build_error_message(:invalid_model, %{model: model}) do
    "Invalid model: '#{model}'"
  end

  defp build_error_message(:model_not_loaded, %{model: model, runtime: runtime}) do
    "Model not loaded: '#{model}' exists but not loaded in #{runtime}"
  end

  defp build_error_message(:unsupported_model, %{model: model, runtime: runtime}) do
    "Unsupported model: '#{model}' not supported by #{runtime}"
  end

  defp build_error_message(:invalid_request, %{reason: reason}) do
    "Invalid request: #{reason}"
  end

  defp build_error_message(:invalid_request, _context) do
    "Invalid request: missing or invalid parameters"
  end

  defp build_error_message(:rate_limit_exceeded, %{runtime: runtime, retry_after_ms: retry}) do
    "Rate limit exceeded: #{runtime} (retry after #{retry}ms)"
  end

  defp build_error_message(:rate_limit_exceeded, %{runtime: runtime}) do
    "Rate limit exceeded: #{runtime}"
  end

  defp build_error_message(:request_timeout, %{runtime: runtime, timeout_ms: timeout}) do
    "Request timeout: #{runtime} (#{timeout}ms)"
  end

  defp build_error_message(:authentication_failed, %{runtime: runtime}) do
    "Authentication failed: #{runtime} rejected credentials"
  end

  defp build_error_message(:stream_interrupted, %{stream_ref: ref}) do
    "Stream interrupted: #{inspect(ref)}"
  end

  defp build_error_message(:stream_not_found, %{stream_ref: ref}) do
    "Stream not found: #{inspect(ref)} (already stopped or never existed)"
  end

  defp build_error_message(:stream_failed, %{reason: reason, runtime: runtime}) do
    "Stream failed to start: #{runtime} - #{inspect(reason)}"
  end

  defp build_error_message(type, _context) do
    "Gateway error: #{type}"
  end

  defp suggest_recovery(:connection_timeout, %{runtime: runtime}) do
    """
    Check if #{runtime} is running and accessible.
    Verify network connectivity and firewall settings.
    Consider increasing timeout configuration.
    """
  end

  defp suggest_recovery(:connection_refused, %{runtime: runtime, endpoint: endpoint}) do
    """
    Ensure #{runtime} is running and listening on #{endpoint}.
    Check runtime logs for startup errors.
    Verify endpoint configuration in Gateway settings.
    """
  end

  defp suggest_recovery(:runtime_unavailable, %{runtime: runtime}) do
    """
    Start the #{runtime} service.
    Check runtime logs for errors.
    Verify runtime is properly installed and configured.
    """
  end

  defp suggest_recovery(:runtime_not_found, %{runtime: runtime}) do
    """
    Add #{runtime} to Gateway configuration.
    Check available runtimes with get_available_runtimes/0.
    Verify runtime name spelling.
    """
  end

  defp suggest_recovery(:no_healthy_runtime, _context) do
    """
    Check health status of all runtimes with get_all_health_status/0.
    Ensure at least one runtime is running and healthy.
    Review runtime logs for specific issues.
    """
  end

  defp suggest_recovery(:invalid_model, %{model: model, runtime: runtime}) do
    """
    Verify model '#{model}' is available in #{runtime}.
    List available models with get_models/1.
    Check model name spelling and format.
    """
  end

  defp suggest_recovery(:rate_limit_exceeded, %{retry_after_ms: retry}) do
    """
    Wait #{retry}ms before retrying.
    Consider implementing request throttling.
    Review runtime rate limit configuration.
    """
  end

  defp suggest_recovery(:authentication_failed, %{runtime: runtime}) do
    """
    Verify #{runtime} authentication credentials.
    Check API key or token configuration.
    Review runtime security settings.
    """
  end

  defp suggest_recovery(_type, _context), do: nil

  defp base_delay_for_type(:connection_timeout), do: 1000
  defp base_delay_for_type(:connection_reset), do: 500
  defp base_delay_for_type(:runtime_unavailable), do: 2000
  defp base_delay_for_type(:rate_limit_exceeded), do: 5000
  defp base_delay_for_type(:request_timeout), do: 1000
  defp base_delay_for_type(:stream_interrupted), do: 500
  defp base_delay_for_type(_), do: 1000
end
