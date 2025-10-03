defmodule Prismatic.LLM.Client.Behaviour do
  @moduledoc """
  Low-level behaviour for direct LLM provider API interactions.

  This behaviour defines the interface that all LLM client adapters must implement.
  It provides direct, provider-specific access while maintaining a consistent API
  across different LLM providers (OpenAI, Anthropic, Ollama, LM Studio).

  ## Architecture

  The client layer sits between the high-level `Prismatic.LLM.Behaviour` and the
  actual provider APIs, providing:

  - **Provider abstraction** - Unified interface across all providers
  - **Request/response normalization** - Consistent data structures
  - **Error handling** - Standardized error responses
  - **Connection management** - HTTP client handling
  - **Rate limiting** - Provider-specific rate limit handling

  ## Responsibilities

  Client implementations are responsible for:

  - Making HTTP/API calls to provider endpoints
  - Translating requests to provider-specific formats
  - Normalizing responses to common structures
  - Handling provider-specific authentication
  - Managing streaming connections
  - Implementing retry logic for transient failures

  ## Implementation Guide

  To implement a new LLM client:

  ```elixir
  defmodule Prismatic.LLM.Client.MyProvider do
    @behaviour Prismatic.LLM.Client.Behaviour

    @impl true
    def chat(messages, opts) do
      # 1. Transform messages to provider format
      # 2. Make API request
      # 3. Normalize response
      # 4. Return {:ok, response} or {:error, reason}
    end

    @impl true
    def stream_chat(messages, opts) do
      # Return stream of chunks as they arrive
    end

    # ... implement other callbacks
  end
  ```

  ## Error Handling

  All callbacks should return standardized errors:

  - `{:error, :rate_limited}` - Rate limit exceeded
  - `{:error, :unauthorized}` - Invalid API key
  - `{:error, :model_not_found}` - Requested model doesn't exist
  - `{:error, :timeout}` - Request timeout
  - `{:error, :network_error}` - Network connectivity issues
  - `{:error, {:api_error, status, message}}` - Provider API errors

  ## Example Usage

  ```elixir
  # Through the main LLM module (recommended)
  {:ok, response} = Prismatic.LLM.chat("Hello", %{}, provider: :openai)

  # Direct client usage (for advanced scenarios)
  messages = [%{role: "user", content: "Hello"}]
  {:ok, response} = Prismatic.LLM.Client.OpenAI.chat(messages, model: "gpt-4")
  ```

  ## See Also

  - `Prismatic.LLM.Behaviour` - High-level LLM interface
  - `Prismatic.LLM.Agent.Behaviour` - Agent capabilities interface
  - `Prismatic.LLM.CircuitBreaker` - Fault isolation
  - `Prismatic.LLM.Retry` - Retry logic
  """

  @typedoc """
  Chat message structure normalized across all providers.

  Each message must have:
  - `role` - Message role (`:system`, `:user`, `:assistant`, `:function`)
  - `content` - Message text content
  - `name` (optional) - Function/tool name for function messages
  - `function_call` (optional) - Function call details
  """
  @type message :: %{
          role: :system | :user | :assistant | :function,
          content: String.t(),
          name: String.t() | nil,
          function_call: map() | nil
        }

  @typedoc """
  Chat completion response structure.

  Normalized response containing:
  - `content` - Generated text response
  - `model` - Model used for generation
  - `finish_reason` - Why generation stopped (`:stop`, `:length`, `:function_call`)
  - `usage` - Token usage statistics
  - `metadata` - Provider-specific metadata
  """
  @type completion_response :: %{
          content: String.t(),
          model: String.t(),
          finish_reason: :stop | :length | :function_call | :content_filter,
          usage: %{
            prompt_tokens: non_neg_integer(),
            completion_tokens: non_neg_integer(),
            total_tokens: non_neg_integer()
          },
          metadata: map()
        }

  @typedoc """
  Streaming chunk structure.

  Each chunk contains:
  - `content` - Text chunk (may be empty for metadata chunks)
  - `finish_reason` - Present only in final chunk
  - `metadata` - Provider-specific chunk metadata
  """
  @type stream_chunk :: %{
          content: String.t(),
          finish_reason: atom() | nil,
          metadata: map()
        }

  @typedoc """
  Embedding vector representation.
  """
  @type embedding :: [float()]

  @typedoc """
  Model information structure.

  Contains:
  - `id` - Model identifier
  - `name` - Human-readable model name
  - `context_window` - Maximum context length in tokens
  - `capabilities` - List of supported capabilities
  - `pricing` - Cost per token (if available)
  """
  @type model_info :: %{
          id: String.t(),
          name: String.t(),
          context_window: non_neg_integer(),
          capabilities: [atom()],
          pricing:
            %{
              prompt_tokens: float(),
              completion_tokens: float()
            }
            | nil
        }

  @typedoc """
  Client options for requests.

  Common options across all providers:
  - `:model` - Model identifier (required)
  - `:temperature` - Sampling temperature (0.0-2.0, default: 0.7)
  - `:max_tokens` - Maximum tokens to generate
  - `:top_p` - Nucleus sampling parameter (0.0-1.0)
  - `:frequency_penalty` - Frequency penalty (-2.0 to 2.0)
  - `:presence_penalty` - Presence penalty (-2.0 to 2.0)
  - `:stop` - Stop sequences (list of strings)
  - `:timeout` - Request timeout in milliseconds (default: 30000)
  - `:api_key` - Provider API key (if not in config)
  - `:base_url` - Custom API endpoint (for self-hosted)
  - `:functions` - Available functions for function calling
  - `:stream` - Enable streaming (handled by stream_chat/2)
  """
  @type client_options :: keyword()

  @doc """
  Sends a chat completion request and returns the complete response.

  This is the primary method for synchronous chat interactions. It sends
  messages to the LLM provider and waits for the complete response.

  ## Parameters

  - `messages` - List of message maps with role and content
  - `opts` - Client options including model, temperature, etc.

  ## Returns

  - `{:ok, completion_response}` - Successful completion
  - `{:error, reason}` - Error with standardized reason

  ## Examples

      iex> messages = [
      ...>   %{role: :system, content: "You are a helpful assistant."},
      ...>   %{role: :user, content: "What is Elixir?"}
      ...> ]
      iex> Prismatic.LLM.Client.OpenAI.chat(messages, model: "gpt-4")
      {:ok, %{
        content: "Elixir is a functional programming language...",
        model: "gpt-4",
        finish_reason: :stop,
        usage: %{prompt_tokens: 15, completion_tokens: 45, total_tokens: 60},
        metadata: %{}
      }}

  ## Error Handling

      iex> Prismatic.LLM.Client.OpenAI.chat(messages, model: "invalid")
      {:error, :model_not_found}

      iex> Prismatic.LLM.Client.OpenAI.chat(messages, api_key: "invalid")
      {:error, :unauthorized}

  """
  @callback chat([message()], client_options()) ::
              {:ok, completion_response()} | {:error, term()}

  @doc """
  Streams a chat completion response in real-time.

  Use this for long-form responses where you want to provide immediate feedback
  to users. The stream will emit chunks as they arrive from the provider.

  ## Parameters

  - `messages` - List of message maps with role and content
  - `opts` - Client options (same as chat/2)

  ## Returns

  - `{:ok, stream}` - Enumerable stream of response chunks
  - `{:error, reason}` - Error if stream cannot be established

  ## Examples

      iex> messages = [%{role: :user, content: "Write a story"}]
      iex> {:ok, stream} = Prismatic.LLM.Client.OpenAI.stream_chat(messages, model: "gpt-4")
      iex> Enum.each(stream, fn chunk ->
      ...>   IO.write(chunk.content)
      ...> end)
      :ok

  ## Stream Characteristics

  - Chunks are emitted as soon as they arrive from the provider
  - Empty chunks may be emitted for metadata updates
  - Final chunk contains `finish_reason` field
  - Stream automatically closes on completion or error
  - Token usage available only in final chunk

  """
  @callback stream_chat([message()], client_options()) ::
              {:ok, Enumerable.t(stream_chunk())} | {:error, term()}

  @doc """
  Generates embeddings for text or list of texts.

  Embeddings are dense vector representations useful for semantic search,
  clustering, classification, and similarity comparisons.

  ## Parameters

  - `text_or_texts` - Single string or list of strings to embed
  - `opts` - Client options (model selection, etc.)

  ## Returns

  - `{:ok, embedding}` - Single embedding vector
  - `{:ok, [embedding]}` - List of embedding vectors
  - `{:error, reason}` - Error with description

  ## Examples

      iex> Prismatic.LLM.Client.OpenAI.embed("semantic search", model: "text-embedding-ada-002")
      {:ok, [0.123, -0.456, 0.789, ...]}  # 1536-dimensional vector

      iex> texts = ["query 1", "query 2", "query 3"]
      iex> Prismatic.LLM.Client.OpenAI.embed(texts, model: "text-embedding-ada-002")
      {:ok, [[0.1, 0.2, ...], [0.3, 0.4, ...], [0.5, 0.6, ...]]}

  ## Batch Processing

  Most providers support batch embedding with better performance:
  - OpenAI: Up to 2048 texts per request
  - Anthropic: Not supported (use multiple requests)
  - Ollama: Supports batch embedding

  """
  @callback embed(String.t() | [String.t()], client_options()) ::
              {:ok, embedding() | [embedding()]} | {:error, term()}

  @doc """
  Counts tokens in text using provider-specific tokenizer.

  Token counting is essential for:
  - Estimating API costs before requests
  - Ensuring input fits within model context windows
  - Optimizing prompt engineering
  - Tracking usage metrics

  ## Parameters

  - `text` - Text string to count tokens for
  - `opts` - Model specification (different models = different tokenizers)

  ## Returns

  - `{:ok, count}` - Number of tokens
  - `{:error, reason}` - Error (e.g., model not found)

  ## Examples

      iex> Prismatic.LLM.Client.OpenAI.count_tokens("Hello, world!", model: "gpt-4")
      {:ok, 4}

      iex> text = String.duplicate("word ", 1000)
      iex> {:ok, count} = Prismatic.LLM.Client.OpenAI.count_tokens(text, model: "gpt-4")
      iex> count
      1000

  ## Tokenizer Notes

  - OpenAI: Uses tiktoken library
  - Anthropic: Claude tokenizer (different from GPT)
  - Ollama: Model-specific tokenizers
  - LM Studio: Depends on loaded model

  """
  @callback count_tokens(String.t(), client_options()) ::
              {:ok, non_neg_integer()} | {:error, term()}

  @doc """
  Lists available models from the provider.

  Returns information about models available for the current API key,
  including capabilities, context windows, and pricing.

  ## Parameters

  - `opts` - Client options (may include API key override)

  ## Returns

  - `{:ok, [model_info]}` - List of available models
  - `{:error, reason}` - Error accessing model list

  ## Examples

      iex> Prismatic.LLM.Client.OpenAI.list_models()
      {:ok, [
        %{
          id: "gpt-4-turbo",
          name: "GPT-4 Turbo",
          context_window: 128000,
          capabilities: [:chat, :functions, :vision],
          pricing: %{prompt_tokens: 0.01, completion_tokens: 0.03}
        },
        %{
          id: "gpt-3.5-turbo",
          name: "GPT-3.5 Turbo",
          context_window: 16385,
          capabilities: [:chat, :functions],
          pricing: %{prompt_tokens: 0.0005, completion_tokens: 0.0015}
        }
      ]}

  ## Use Cases

  - Model selection in UI
  - Automatic model availability detection
  - Cost estimation for different models
  - Capability discovery for feature gating

  """
  @callback list_models(client_options()) ::
              {:ok, [model_info()]} | {:error, term()}

  @doc """
  Performs a health check on the provider API.

  Verifies that:
  - API endpoint is reachable
  - Authentication is valid
  - Provider service is operational

  This is a lightweight check suitable for:
  - Circuit breaker health checks
  - Monitoring and alerting
  - Provider availability detection
  - Automatic failover decisions

  ## Parameters

  - `opts` - Client options (may include API key, base_url)

  ## Returns

  - `:ok` - Provider is healthy and accessible
  - `{:error, reason}` - Provider is unhealthy or unreachable

  ## Examples

      iex> Prismatic.LLM.Client.OpenAI.health_check()
      :ok

      iex> Prismatic.LLM.Client.OpenAI.health_check(api_key: "invalid")
      {:error, :unauthorized}

      iex> Prismatic.LLM.Client.Ollama.health_check(base_url: "http://unreachable:11434")
      {:error, :unreachable}

  ## Implementation Notes

  - Should be fast (< 1 second timeout)
  - Should not consume significant API quota
  - May use provider-specific health endpoints
  - Should validate authentication when possible

  """
  @callback health_check(client_options()) ::
              :ok | {:error, term()}

  @doc """
  Retrieves provider-specific configuration and capabilities.

  Returns information about:
  - Default model selections
  - Available capabilities (streaming, functions, vision, etc.)
  - Rate limits and quotas
  - API version information
  - Connection settings

  ## Parameters

  - `opts` - Client options

  ## Returns

  - `{:ok, config}` - Provider configuration map
  - `{:error, reason}` - Error accessing configuration

  ## Examples

      iex> Prismatic.LLM.Client.OpenAI.get_config()
      {:ok, %{
        default_model: "gpt-4-turbo",
        capabilities: [:chat, :streaming, :functions, :embeddings],
        rate_limits: %{
          requests_per_minute: 500,
          tokens_per_minute: 150_000
        },
        api_version: "v1",
        base_url: "https://api.openai.com/v1"
      }}

  ## Use Cases

  - Automatic capability detection
  - Rate limit enforcement
  - Provider comparison in UI
  - Configuration validation

  """
  @callback get_config(client_options()) ::
              {:ok, map()} | {:error, term()}
end
