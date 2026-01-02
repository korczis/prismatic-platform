defmodule PrismaticCore.Behaviour.LLM do
  @moduledoc """
  Shared LLM provider behavior for all Prismatic Platform LLM integrations.

  This behavior defines the common interface that all LLM providers must implement,
  providing consistency across different LLM backends (OpenAI, Anthropic, Ollama,
  LM Studio, etc.).

  ## Required Callbacks

  ### Core Operations
  - `chat/3` - Send a chat message and get response
  - `stream/3` - Stream chat responses
  - `embed/2` - Generate text embeddings

  ### Health & Management
  - `health_check/1` - Check provider health
  - `list_models/1` - List available models

  ## Optional Callbacks

  Providers may implement additional callbacks for advanced functionality:
  - `fine_tune/3` - Fine-tune models (for supported providers)
  - `moderate/2` - Content moderation (for supported providers)

  ## Usage

      defmodule MyLLMProvider do
        @behaviour PrismaticCore.Behaviour.LLM

        @impl true
        @spec chat(term(), term(), term()) :: term()
        def chat(config, messages, options) do
          # Implementation
        end

        @impl true
        @spec stream(term(), term(), term()) :: term()
        def stream(config, messages, options) do
          # Implementation
        end

        # ... other required callbacks
      end

  ## Message Format

  Messages should follow this standardized format:

      %{
        role: "system" | "user" | "assistant",
        content: "message content",
        metadata: %{} # optional
      }

  ## Response Format

  Responses should follow this standardized format:

      %{
        content: "response content",
        model: "model-name",
        usage: %{
          prompt_tokens: integer(),
          completion_tokens: integer(),
          total_tokens: integer()
        },
        metadata: %{} # provider-specific data
      }

  """

  @type config :: map()
  @type message :: map()
  @type messages :: [message()]
  @type options :: keyword()
  @type response :: map()
  @type embedding :: [float()]
  @type model_info :: map()
  @type reason :: atom() | String.t()

  # Core Operations

  @doc """
  Sends a chat message and receives a response.

  ## Parameters

    - `config` - Provider configuration
    - `messages` - List of chat messages
    - `options` - Chat options (temperature, max_tokens, etc.)

  ## Returns

    - `{:ok, response}` on success
    - `{:error, reason}` on failure

  ## Examples

      messages = [
        %{role: "system", content: "You are a helpful assistant"},
        %{role: "user", content: "What is the capital of France?"}
      ]

      {:ok, response} = MyProvider.chat(config, messages, temperature: 0.7)

  """
  @callback chat(config(), messages(), options()) :: {:ok, response()} | {:error, reason()}

  @doc """
  Streams chat responses for real-time interaction.

  ## Parameters

    - `config` - Provider configuration
    - `messages` - List of chat messages
    - `options` - Streaming options

  ## Returns

    - `{:ok, stream}` where stream emits response chunks
    - `{:error, reason}` on failure

  Each chunk should be a map with:
  - `content` - Partial response content
  - `done` - Boolean indicating if response is complete
  - `metadata` - Optional metadata

  ## Examples

      {:ok, stream} = MyProvider.stream(config, messages, [])

      for chunk <- stream do
        IO.write(chunk.content)
        if chunk.done, do: IO.write("\\n")
      end

  """
  @callback stream(config(), messages(), options()) :: {:ok, Enumerable.t()} | {:error, reason()}

  @doc """
  Generates embeddings for text content.

  ## Parameters

    - `config` - Provider configuration
    - `text` - Text to embed (string or list of strings)

  ## Returns

    - `{:ok, embeddings}` where embeddings is a list or list of lists
    - `{:error, reason}` on failure

  ## Examples

      {:ok, [embedding]} = MyProvider.embed(config, "Hello world")
      {:ok, [emb1, emb2]} = MyProvider.embed(config, ["Text 1", "Text 2"])

  """
  @callback embed(config(), String.t() | [String.t()]) :: {:ok, [embedding()]} | {:error, reason()}

  @doc """
  Checks the health and availability of the LLM provider.

  ## Parameters

    - `config` - Provider configuration

  ## Returns

    - `:ok` if provider is healthy
    - `{:ok, details}` if provider is healthy with additional info
    - `{:error, reason}` if provider is unhealthy

  ## Examples

      :ok = MyProvider.health_check(config)
      {:ok, %{latency_ms: 120, models_available: 5}} = MyProvider.health_check(config)

  """
  @callback health_check(config()) :: :ok | {:ok, map()} | {:error, reason()}

  @doc """
  Lists available models for the provider.

  ## Parameters

    - `config` - Provider configuration

  ## Returns

    - `{:ok, models}` where models is a list of model info maps
    - `{:error, reason}` on failure

  Each model info should include:
  - `id` - Model identifier
  - `name` - Human-readable name
  - `description` - Model description
  - `capabilities` - List of supported capabilities

  ## Examples

      {:ok, models} = MyProvider.list_models(config)
      # => [%{id: "gpt-4", name: "GPT-4", capabilities: ["chat", "completion"]}]

  """
  @callback list_models(config()) :: {:ok, [model_info()]} | {:error, reason()}

  # Optional Callbacks

  @doc """
  Fine-tunes a model with custom data.

  This is an optional callback for providers that support fine-tuning.

  ## Parameters

    - `config` - Provider configuration
    - `model` - Base model to fine-tune
    - `training_data` - Training data specification

  ## Returns

    - `{:ok, job_id}` if fine-tuning started successfully
    - `{:error, reason}` on failure
    - `{:error, :not_supported}` if fine-tuning is not supported

  """
  @callback fine_tune(config(), String.t(), term()) :: {:ok, String.t()} | {:error, reason()}

  @doc """
  Moderates content for safety and policy compliance.

  This is an optional callback for providers that support content moderation.

  ## Parameters

    - `config` - Provider configuration
    - `content` - Content to moderate

  ## Returns

    - `{:ok, moderation_result}` with moderation details
    - `{:error, reason}` on failure
    - `{:error, :not_supported}` if moderation is not supported

  """
  @callback moderate(config(), String.t()) :: {:ok, map()} | {:error, reason()}

  # Default implementations for optional callbacks

  @optional_callbacks [
    fine_tune: 3,
    moderate: 2
  ]

  @doc """
  Provides default implementations for optional callbacks.

  Include this in your provider module to get default implementations:

      defmodule MyProvider do
        @behaviour PrismaticCore.Behaviour.LLM
        use PrismaticCore.Behaviour.LLM

        # Required callbacks...
      end

  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticCore.Behaviour.LLM

      # Default implementations for optional callbacks
      def fine_tune(_config, _model, _training_data), do: {:error, :not_supported}
      def moderate(_config, _content), do: {:error, :not_supported}

      # Allow overriding
      defoverridable fine_tune: 3, moderate: 2
    end
  end

  @doc """
  Utility function to normalize message format.

  ## Parameters

    - `messages` - Messages in various formats

  ## Returns

    - Normalized message list

  """
  @spec normalize_messages(messages()) :: messages()
  @doc """
  Executes normalize messages.

    iex> PrismaticCore.Behaviour.LLM.normalize_messages(arg_1)
    result

    iex> PrismaticCore.Behaviour.LLM.normalize_messages(arg_2)
    result

    iex> PrismaticCore.Behaviour.LLM.normalize_messages(arg_3)
    result
  """
  def normalize_messages(messages) when is_list(messages) do
    Enum.map(messages, &normalize_message/1)
  end

  defp normalize_message(%{role: role, content: content} = message)
    when role in ["system", "user", "assistant"] and is_binary(content) do
    Map.put_new(message, :metadata, %{})
  end

  defp normalize_message(message) do
    raise ArgumentError, "Invalid message format: #{inspect(message)}"
  end

  @doc """
  Utility function to validate provider configuration.

  ## Parameters

    - `config` - Configuration to validate
    - `required_keys` - List of required configuration keys

  ## Returns

    - `:ok` if configuration is valid
    - `{:error, reason}` if configuration is invalid

  """
  @spec validate_config(config(), [atom()]) :: :ok | {:error, reason()}
  @doc """
  Validates config given config and given required keys.

    iex> PrismaticCore.Behaviour.LLM.validate_config(%{}, arg_1)
    {:ok, validated}

    iex> PrismaticCore.Behaviour.LLM.validate_config(%{}, arg_2)
    {:ok, validated}

    iex> PrismaticCore.Behaviour.LLM.validate_config(%{}, arg_3)
    {:ok, validated}
  """
  def validate_config(config, required_keys) when is_map(config) and is_list(required_keys) do
    missing_keys = required_keys -- Map.keys(config)

    if missing_keys == [] do
      :ok
    else
      {:error, "Missing required configuration keys: #{inspect(missing_keys)}"}
    end
  end

  @doc """
  Utility function to measure LLM operation timing and emit telemetry.

  ## Parameters

    - `fun` - Function to time
    - `operation` - Operation name
    - `provider` - Provider name
    - `model` - Model name

  ## Returns

    - Function result

  """
  @spec time_operation(function(), String.t(), String.t(), String.t()) :: term()
  @doc """
  Executes time operation.

    iex> PrismaticCore.Behaviour.LLM.time_operation(fn x -> x end, arg_1, "id_1", arg_1)
    result

    iex> PrismaticCore.Behaviour.LLM.time_operation(fn x -> x end, arg_2, "id_2", arg_2)
    result

    iex> PrismaticCore.Behaviour.LLM.time_operation(fn x -> x end, arg_3, "id_3", arg_3)
    result
  """
  def time_operation(fun, operation, provider, model) when is_function(fun, 0) do
    {result, _measurements} = PrismaticCore.Utils.Telemetry.span(
      [:prismatic, :core, :llm, operation],
      %{provider: provider, model: model},
      fun
    )

    result
  end

  @doc """
  Utility function to calculate token usage from response.

  ## Parameters

    - `response` - LLM response with usage information

  ## Returns

    - Token usage map

  """
  @spec extract_usage(response()) :: map()
  @doc """
  Executes extract usage.

    iex> PrismaticCore.Behaviour.LLM.extract_usage(%{key: "value"})
    result

    iex> PrismaticCore.Behaviour.LLM.extract_usage(%{key: "value"})
    result

    iex> PrismaticCore.Behaviour.LLM.extract_usage(%{key: "value"})
    result
  """
  def extract_usage(%{usage: usage}) when is_map(usage), do: usage

  @spec extract_usage(term()) :: term()
  def extract_usage(response) do
    # Fallback: estimate tokens if not provided
    content = Map.get(response, :content, "")
    estimated_tokens = estimate_tokens(content)

    %{
      prompt_tokens: 0,
      completion_tokens: estimated_tokens,
      total_tokens: estimated_tokens
    }
  end

  @doc """
  Utility function to estimate token count from text.

  Uses a simple heuristic: roughly 4 characters per token for English text.

  ## Parameters

    - `text` - Text to estimate tokens for

  ## Returns

    - Estimated token count

  """
  @spec estimate_tokens(String.t()) :: integer()
  @doc """
  Executes estimate tokens.

    iex> PrismaticCore.Behaviour.LLM.estimate_tokens(arg_1)
    result

    iex> PrismaticCore.Behaviour.LLM.estimate_tokens(arg_2)
    result

    iex> PrismaticCore.Behaviour.LLM.estimate_tokens(arg_3)
    result
  """
  def estimate_tokens(text) when is_binary(text) do
    # Simple estimation: ~4 characters per token
    String.length(text) |> div(4) |> max(1)
  end

  @doc """
  Utility function to build standard error responses.

  ## Parameters

    - `reason` - Error reason
    - `details` - Additional error details

  ## Returns

    - Standardized error tuple

  """
  @spec build_error(reason(), map()) :: {:error, reason()}
  @doc """
  Builds error given reason.

    iex> PrismaticCore.Behaviour.LLM.build_error(arg_1, arg_1)
    %{...}

    iex> PrismaticCore.Behaviour.LLM.build_error(arg_2, arg_2)
    %{...}

    iex> PrismaticCore.Behaviour.LLM.build_error(arg_3, arg_3)
    %{...}
  """
  def build_error(reason, details \\ %{}) do
    PrismaticCore.Utils.Logging.error("LLM operation failed", %{
      reason: reason,
      details: details
    })

    {:error, reason}
  end

  @doc """
  Utility function to parse streaming response chunks.

  ## Parameters

    - `chunk` - Raw chunk data from provider
    - `parser_fun` - Function to parse provider-specific format

  ## Returns

    - Parsed chunk map

  """
  @spec parse_stream_chunk(term(), function()) :: map()
  @doc """
  Parses stream chunk given chunk and given parser fun.

    iex> PrismaticCore.Behaviour.LLM.parse_stream_chunk(arg_1, fn x -> x end)
    {:ok, parsed}

    iex> PrismaticCore.Behaviour.LLM.parse_stream_chunk(arg_2, fn x -> x end)
    {:ok, parsed}

    iex> PrismaticCore.Behaviour.LLM.parse_stream_chunk(arg_3, fn x -> x end)
    {:ok, parsed}
  """
  def parse_stream_chunk(chunk, parser_fun) when is_function(parser_fun, 1) do
    try do
      parser_fun.(chunk)
    rescue
      error ->
        PrismaticCore.Utils.Logging.error("Failed to parse stream chunk", %{
          chunk: inspect(chunk),
          error: inspect(error)
        })

        %{content: "", done: false, error: "Failed to parse chunk"}
    end
  end
end
