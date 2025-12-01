defmodule PrismaticWeb.LLM.Providers.Behaviour do
  @moduledoc """
  Unified provider behaviour for chat completion with optional streaming.

  This behaviour defines a standard interface for all LLM providers,
  ensuring consistent API across OpenAI, Anthropic, Ollama, and LM Studio.

  ## Message Format

  All messages follow a consistent structure:
  - `role`: :system | :user | :assistant | :tool
  - `content`: String content of the message
  - `name`: Optional name for the message sender
  - `tool_calls`: Optional list of tool calls for function calling

  ## Response Format

  Responses include:
  - `stream?`: Boolean indicating if response was streamed
  - `content`: String content (nil for streaming responses)
  - `chunks`: Enumerable of chunks for streaming responses
  - `usage`: Token usage information
  - `model`: Actual model used for the request

  ## Error Handling

  All providers should return `{:error, reason}` for failures,
  with descriptive error messages for debugging.
  """

  @type message :: %{
          role: :system | :user | :assistant | :tool,
          content: String.t(),
          name: String.t() | nil,
          tool_calls: list() | nil
        }

  @type chat_opts :: %{
          model: String.t(),
          params: map(),
          stream?: boolean(),
          metadata?: map()
        }

  @type usage :: %{
          input_tokens: non_neg_integer(),
          output_tokens: non_neg_integer()
        }

  @type chat_response :: %{
          stream?: boolean(),
          content: String.t() | nil,
          chunks: Enumerable.t() | nil,
          usage: usage() | map(),
          model: String.t()
        }

  @doc """
  Sends a chat completion request to the LLM provider.

  ## Parameters

  - `messages`: List of conversation messages
  - `opts`: Request options including model, parameters, and metadata

  ## Returns

  - `{:ok, response}` on success
  - `{:error, reason}` on failure

  ## Examples

      messages = [
        %{role: :system, content: "You are a helpful assistant."},
        %{role: :user, content: "Hello!"}
      ]

      opts = %{
        model: "gpt-4",
        params: %{"temperature" => 0.7},
        stream?: false
      }

      {:ok, response} = Provider.chat(messages, opts)
  """
  @callback chat(messages :: [message()], opts :: chat_opts()) ::
              {:ok, chat_response()} | {:error, term()}

  @doc """
  Sends a chat completion request with streaming enabled.

  This is a convenience callback for streaming responses. Providers may
  implement this separately or use the chat/2 callback with stream?: true.

  ## Parameters

  - `messages`: List of conversation messages
  - `options`: Keyword list of options (model, temperature, etc.)

  ## Returns

  - `{:ok, stream}` where stream is an Enumerable.t() of content chunks
  - `{:error, reason}` on failure

  ## Examples

      messages = [%{role: :user, content: "Hello!"}]
      {:ok, stream} = Provider.chat_stream(messages, model: "gpt-4")

      Enum.each(stream, fn chunk ->
        IO.write(chunk)
      end)
  """
  @callback chat_stream(messages :: [message()], options :: keyword()) ::
              {:ok, Enumerable.t()} | {:error, term()}

  @doc """
  Estimates token count for a list of messages.

  This is useful for cost estimation and context window management.

  ## Parameters

  - `messages`: List of conversation messages
  - `opts`: Options including model for accurate estimation

  ## Returns

  - `{:ok, %{input_tokens: integer}}` on success
  - `{:error, reason}` on failure

  ## Examples

      messages = [%{role: :user, content: "How many tokens is this?"}]
      {:ok, %{input_tokens: 7}} = Provider.token_estimate(messages, %{model: "gpt-4"})
  """
  @callback token_estimate(messages :: [message()], opts :: map()) ::
              {:ok, %{input_tokens: non_neg_integer()}} | {:error, term()}

  @doc """
  Cancels an ongoing request if supported by the provider.

  ## Parameters

  - `request_id`: Identifier for the request to cancel

  ## Returns

  - `:ok` on successful cancellation
  - `{:error, reason}` if cancellation fails or is not supported

  ## Examples

      :ok = Provider.cancel_request(request_id)
  """
  @callback cancel_request(request_id :: String.t()) :: :ok | {:error, term()}

  @doc """
  Returns provider-specific configuration and capabilities.

  ## Returns

  Map containing:
  - `name`: Provider name
  - `models`: List of supported models
  - `streaming`: Whether streaming is supported
  - `function_calling`: Whether function calling is supported
  - `max_context`: Maximum context window size

  ## Examples

      %{
        name: "openai",
        models: ["gpt-4", "gpt-3.5-turbo"],
        streaming: true,
        function_calling: true,
        max_context: 128000
      }
  """
  @callback provider_info() :: map()

  @optional_callbacks [cancel_request: 1]

  @doc """
  Helper function to validate message format.
  """
  @spec validate_message(map()) :: {:ok, message()} | {:error, String.t()}
  def validate_message(%{role: role, content: content} = message)
      when role in [:system, :user, :assistant, :tool] and is_binary(content) do
    validated = %{
      role: role,
      content: content,
      name: Map.get(message, :name),
      tool_calls: Map.get(message, :tool_calls)
    }

    {:ok, validated}
  end

  def validate_message(_), do: {:error, "Invalid message format"}

  @doc """
  Helper function to validate chat options.
  """
  @spec validate_chat_opts(map()) :: {:ok, chat_opts()} | {:error, String.t()}
  def validate_chat_opts(%{model: model} = opts) when is_binary(model) do
    validated = %{
      model: model,
      params: Map.get(opts, :params, %{}),
      stream?: Map.get(opts, :stream?, false),
      metadata: Map.get(opts, :metadata, %{})
    }

    {:ok, validated}
  end

  def validate_chat_opts(_), do: {:error, "Invalid chat options - model is required"}

  @doc """
  Helper function to create standardized error responses.
  """
  @spec error_response(atom(), String.t(), map()) :: {:error, map()}
  def error_response(type, message, details \\ %{}) do
    {:error,
     %{
       type: type,
       message: message,
       details: details,
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
     }}
  end
end
