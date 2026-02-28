defmodule Prismatic.LLM.Behaviour do
  @moduledoc """
  Main behaviour for high-level LLM interactions across all providers.

  This behaviour provides a unified interface for application-level LLM operations,
  abstracting away provider-specific implementation details. All LLM clients must
  implement this behaviour to ensure consistent API across providers.

  ## Features

  - Unified chat interface across all providers
  - Streaming support for real-time responses
  - Embedding generation for semantic search
  - Provider-agnostic error handling
  - Automatic provider selection and failover

  ## Example

      # Chat with automatic provider selection
      {:ok, response} = Prismatic.LLM.chat("Hello, world!", %{}, [])

      # Streaming response
      {:ok, stream} = Prismatic.LLM.stream("Explain AI", %{}, [])
      Enum.each(stream, fn chunk -> IO.write(chunk) end)

      # Generate embeddings
      {:ok, embedding} = Prismatic.LLM.embed("semantic search text", [])

  """

  @typedoc "User prompt or query text"
  @type prompt :: String.t()

  @typedoc "Conversation context including history, user preferences, etc."
  @type context :: map()

  @typedoc "LLM response text"
  @type response :: String.t()

  @typedoc """
  Options for LLM requests:

  - `:provider` - Specific provider to use (`:openai`, `:anthropic`, `:ollama`, `:lmstudio`)
  - `:model` - Model name (provider-specific)
  - `:temperature` - Sampling temperature (0.0-2.0, default: 0.7)
  - `:max_tokens` - Maximum tokens to generate
  - `:top_p` - Nucleus sampling parameter
  - `:frequency_penalty` - Frequency penalty (-2.0 to 2.0)
  - `:presence_penalty` - Presence penalty (-2.0 to 2.0)
  - `:stop` - Stop sequences
  - `:timeout` - Request timeout in milliseconds
  """
  @type options :: keyword()

  @typedoc "Vector embedding for semantic operations"
  @type embedding :: [float()]

  @doc """
  Sends a chat message and returns the complete response.

  ## Parameters

  - `prompt` - The user's message or query
  - `context` - Conversation context including history
  - `options` - Provider and generation options

  ## Returns

  - `{:ok, response}` - Successful response with generated text
  - `{:error, reason}` - Error with description

  ## Examples

      iex> Prismatic.LLM.chat("What is Elixir?", %{}, model: "gpt-4")
      {:ok, "Elixir is a functional programming language..."}

      iex> Prismatic.LLM.chat("Hello", %{history: [...]}, provider: :anthropic)
      {:ok, "Hi! How can I help you today?"}

  """
  @callback chat(prompt(), context(), options()) ::
              {:ok, response()} | {:error, term()}

  @doc """
  Streams a chat response in real-time as an enumerable.

  Use this for long-form responses to provide better UX with progressive rendering.
  The stream will emit chunks as they arrive from the provider.

  ## Parameters

  - `prompt` - The user's message or query
  - `context` - Conversation context
  - `options` - Provider and generation options

  ## Returns

  - `{:ok, stream}` - Enumerable stream of response chunks
  - `{:error, reason}` - Error with description

  ## Examples

      iex> {:ok, stream} = Prismatic.LLM.stream("Write a story", %{}, [])
      iex> Enum.each(stream, fn chunk -> IO.write(chunk) end)
      :ok

  """
  @callback stream(prompt(), context(), options()) ::
              {:ok, Enumerable.t()} | {:error, term()}

  @doc """
  Generates vector embeddings for semantic operations.

  Embeddings can be used for semantic search, clustering, classification,
  and other vector-based operations.

  ## Parameters

  - `text_or_texts` - Single text string or list of strings to embed
  - `options` - Provider and model options

  ## Returns

  - `{:ok, embedding}` - Single embedding vector
  - `{:ok, [embedding]}` - List of embedding vectors
  - `{:error, reason}` - Error with description

  ## Examples

      iex> Prismatic.LLM.embed("semantic search query", [])
      {:ok, [0.123, -0.456, 0.789, ...]}

      iex> Prismatic.LLM.embed(["text 1", "text 2"], [])
      {:ok, [[0.1, 0.2, ...], [0.3, 0.4, ...]]}

  """
  @callback embed(String.t() | [String.t()], options()) ::
              {:ok, embedding() | [embedding()]} | {:error, term()}

  @doc """
  Counts tokens in the given text using the provider's tokenizer.

  Useful for:
  - Estimating costs before making requests
  - Truncating input to fit model context limits
  - Validating input length

  ## Parameters

  - `text` - Text to count tokens for
  - `options` - Provider and model options

  ## Returns

  - `{:ok, count}` - Number of tokens
  - `{:error, reason}` - Error with description

  ## Examples

      iex> Prismatic.LLM.count_tokens("Hello, world!", model: "gpt-4")
      {:ok, 4}

  """
  @callback count_tokens(String.t(), options()) ::
              {:ok, non_neg_integer()} | {:error, term()}

  @doc """
  Gets information about available models from the provider.

  Returns metadata about models including capabilities, context lengths,
  and pricing information.

  ## Parameters

  - `options` - Provider options

  ## Returns

  - `{:ok, models}` - List of model information maps
  - `{:error, reason}` - Error with description

  ## Examples

      iex> Prismatic.LLM.list_models(provider: :openai)
      {:ok, [
        %{id: "gpt-4-turbo", context_window: 128000, ...},
        %{id: "gpt-4", context_window: 8192, ...}
      ]}

  """
  @callback list_models(options()) ::
              {:ok, [map()]} | {:error, term()}

  @doc """
  Performs a health check on the LLM service.

  Verifies that the provider is accessible and responding correctly.
  Useful for monitoring and circuit breaker implementations.

  ## Parameters

  - `options` - Provider options

  ## Returns

  - `:ok` - Service is healthy
  - `{:error, reason}` - Service is unhealthy or unreachable

  ## Examples

      iex> Prismatic.LLM.health_check(provider: :openai)
      :ok

      iex> Prismatic.LLM.health_check(provider: :ollama)
      {:error, :unreachable}

  """
  @callback health_check(options()) ::
              :ok | {:error, term()}
end
