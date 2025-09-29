defmodule Prismatic.LLM.Provider do
  @moduledoc """
  Provider behaviour for LLM adapters.

  Defines the contract for implementing LLM providers with streaming support,
  retry/backoff, timeout, and cancellation capabilities.

  ## Provider Implementation

  Each provider must implement:
  - `chat/3` - Send messages and receive responses
  - `stream_chat/3` - Stream responses in real-time
  - `cancel_stream/1` - Cancel active streaming requests
  - `model_info/1` - Get model capabilities and pricing
  - `health_check/1` - Verify provider availability

  ## Configuration

  Providers expect configuration maps with:
  - `:api_key` - Authentication credentials
  - `:base_url` - Provider API endpoint
  - `:timeout` - Request timeout in milliseconds
  - `:retry_attempts` - Number of retry attempts
  - `:backoff_strategy` - Retry backoff configuration

  ## Example Implementation

      defmodule MyProvider do
        @behaviour Prismatic.LLM.Provider

        @impl true
        def chat(messages, config, opts \\ []) do
          # Implementation
        end

        @impl true
        def stream_chat(messages, config, opts \\ []) do
          # Stream implementation
        end
      end

  ## Error Handling

  All callbacks should return standardized error tuples:
  - `{:error, :provider_unavailable}` - Service unavailable
  - `{:error, :timeout}` - Request timeout
  - `{:error, :rate_limited}` - Rate limit exceeded
  - `{:error, :invalid_request}` - Invalid request format
  - `{:error, :internal}` - Internal provider error
  """

  alias Prismatic.LLM.Contracts.{Message, ProviderResponse, StreamChunk}

  @type config :: map()
  @type message :: Message.t()
  @type messages :: [message()]
  @type opts :: keyword()
  @type stream_ref :: reference()

  @type error_reason ::
          :provider_unavailable
          | :timeout
          | :rate_limited
          | :invalid_request
          | :internal
          | :model_not_found
          | :insufficient_quota

  @type chat_result :: {:ok, ProviderResponse.t()} | {:error, error_reason()}
  @type stream_result :: {:ok, stream_ref()} | {:error, error_reason()}
  @type health_result :: {:ok, map()} | {:error, error_reason()}

  @doc """
  Send messages to the provider and receive a complete response.

  ## Parameters
  - `messages` - List of conversation messages
  - `config` - Provider configuration (API keys, endpoints, etc.)
  - `opts` - Request options (model, temperature, max_tokens, etc.)

  ## Returns
  - `{:ok, response}` - Successful response with content and metadata
  - `{:error, reason}` - Error with standardized reason

  ## Options
  - `:model` - Model identifier (e.g., "gpt-4", "claude-3-sonnet")
  - `:temperature` - Response randomness (0.0-2.0)
  - `:max_tokens` - Maximum response tokens
  - `:stream` - Enable streaming (handled by stream_chat/3)
  - `:timeout` - Request timeout override
  - `:tools` - Available tool definitions
  """
  @callback chat(messages(), config(), opts()) :: chat_result()

  @doc """
  Stream chat responses in real-time chunks.

  ## Parameters
  - `messages` - List of conversation messages
  - `config` - Provider configuration
  - `opts` - Request options

  ## Returns
  - `{:ok, stream_ref}` - Stream reference for monitoring
  - `{:error, reason}` - Error starting stream

  ## Stream Events
  Streams emit events to the calling process:
  - `{:stream_chunk, stream_ref, chunk}` - New content chunk
  - `{:stream_done, stream_ref, final_response}` - Stream completed
  - `{:stream_error, stream_ref, error}` - Stream error

  The stream automatically handles:
  - Connection management and keep-alive
  - Retry logic with exponential backoff
  - Rate limiting and throttling
  - Partial response buffering
  """
  @callback stream_chat(messages(), config(), opts()) :: stream_result()

  @doc """
  Cancel an active streaming request.

  ## Parameters
  - `stream_ref` - Reference returned from stream_chat/3

  ## Returns
  - `:ok` - Stream cancelled successfully
  - `{:error, :not_found}` - Stream not found or already completed
  """
  @callback cancel_stream(stream_ref()) :: :ok | {:error, :not_found}

  @doc """
  Get model information including capabilities and pricing.

  ## Parameters
  - `config` - Provider configuration

  ## Returns
  - `{:ok, model_info}` - Model capabilities and pricing
  - `{:error, reason}` - Error fetching model info

  ## Model Info Structure
      %{
        models: [
          %{
            id: "gpt-4",
            name: "GPT-4",
            context_length: 8192,
            pricing: %{
              input_tokens: 0.03,  # per 1K tokens
              output_tokens: 0.06
            },
            capabilities: [:chat, :tools, :vision]
          }
        ]
      }
  """
  @callback model_info(config()) :: {:ok, map()} | {:error, error_reason()}

  @doc """
  Check provider health and availability.

  ## Parameters
  - `config` - Provider configuration

  ## Returns
  - `{:ok, health_status}` - Provider is healthy
  - `{:error, reason}` - Provider is unhealthy

  ## Health Status Structure
      %{
        status: :healthy | :degraded | :down,
        latency_ms: 150,
        rate_limit: %{
          remaining: 4500,
          reset_at: ~U[2024-01-01 12:00:00Z]
        },
        capabilities: [:chat, :streaming, :tools]
      }
  """
  @callback health_check(config()) :: health_result()

  @doc """
  Calculate cost for a request based on token usage.

  ## Parameters
  - `model` - Model identifier
  - `input_tokens` - Number of input tokens
  - `output_tokens` - Number of output tokens
  - `config` - Provider configuration

  ## Returns
  - `{:ok, cost_info}` - Cost calculation
  - `{:error, reason}` - Error calculating cost

  ## Cost Info Structure
      %{
        input_cost: 0.045,      # USD
        output_cost: 0.090,     # USD
        total_cost: 0.135,      # USD
        currency: "USD",
        model: "gpt-4",
        input_tokens: 1500,
        output_tokens: 1500
      }
  """
  @callback calculate_cost(String.t(), non_neg_integer(), non_neg_integer(), config()) ::
              {:ok, map()} | {:error, error_reason()}

  @optional_callbacks [calculate_cost: 4]

  # Helper functions for common provider operations

  @doc """
  Create a standardized provider configuration.
  """
  @spec create_config(map()) :: config()
  def create_config(params) do
    %{
      api_key: Map.fetch!(params, :api_key),
      base_url: Map.get(params, :base_url),
      timeout: Map.get(params, :timeout, 30_000),
      retry_attempts: Map.get(params, :retry_attempts, 3),
      backoff_strategy: Map.get(params, :backoff_strategy, :exponential),
      backoff_base: Map.get(params, :backoff_base, 1000),
      backoff_max: Map.get(params, :backoff_max, 30_000)
    }
  end

  @doc """
  Validate required configuration keys.
  """
  @spec validate_config(config(), [atom()]) :: :ok | {:error, {:missing_keys, [atom()]}}
  def validate_config(config, required_keys) do
    missing = Enum.filter(required_keys, &(!Map.has_key?(config, &1)))

    case missing do
      [] -> :ok
      keys -> {:error, {:missing_keys, keys}}
    end
  end

  @doc """
  Calculate exponential backoff delay.
  """
  @spec backoff_delay(non_neg_integer(), config()) :: non_neg_integer()
  def backoff_delay(attempt, config) do
    base = Map.get(config, :backoff_base, 1000)
    max_delay = Map.get(config, :backoff_max, 30_000)

    delay = base * :math.pow(2, attempt - 1)
    min(trunc(delay), max_delay)
  end

  @doc """
  Create a stream reference for tracking.
  """
  @spec create_stream_ref() :: stream_ref()
  def create_stream_ref do
    make_ref()
  end

  @doc """
  Convert provider-specific errors to standardized error reasons.
  """
  @spec normalize_error(any()) :: error_reason()
  def normalize_error(%{status: 401}), do: :invalid_request
  def normalize_error(%{status: 403}), do: :invalid_request
  def normalize_error(%{status: 404}), do: :model_not_found
  def normalize_error(%{status: 429}), do: :rate_limited
  def normalize_error(%{status: status}) when status >= 500, do: :provider_unavailable
  def normalize_error(%HTTPoison.Error{reason: :timeout}), do: :timeout
  def normalize_error(%HTTPoison.Error{reason: :econnrefused}), do: :provider_unavailable
  def normalize_error(_), do: :internal
end