defmodule Prismatic.LLM.Client.OpenAI do
  @moduledoc """
  Facade adapter for the OpenAI LLM client.

  Wraps `Prismatic.LLM.Clients.OpenAI` to conform to the interface expected
  by `Prismatic.LLM` facade. Translates between the facade's message-based
  API and the underlying client's prompt-based API.

  ## Supported Models

  - `gpt-4o` (default)
  - `gpt-4o-mini`
  - `gpt-4-turbo`
  - `gpt-4-turbo-preview`
  - `gpt-3.5-turbo`

  ## Usage

      messages = [%{role: "user", content: "Hello"}]
      {:ok, response} = Prismatic.LLM.Client.OpenAI.chat(messages, model: "gpt-4o")
      response.content
      # => "Hello! How can I help you?"
      response.usage.total_tokens
      # => 42

  ## Missing API key

  Every function that reaches the underlying client passes its error through
  unchanged. A missing or empty `OPENAI_API_KEY` therefore surfaces as
  `{:error, {:config, {:missing_env | :empty_env, "OPENAI_API_KEY"}}}`; there is no
  fallback to a local mock.
  """

  alias Prismatic.LLM.Clients.OpenAI, as: OpenAIClient

  require Logger

  @default_model "gpt-4o"

  @doc """
  Send a chat request to OpenAI.

  Extracts the user message text from the messages list and delegates to
  `Prismatic.LLM.Clients.OpenAI.run/3`. Returns a normalized response map
  with content, model, and usage fields.

  ## Parameters

  - `messages` - List of message maps with `:role` and `:content` keys
  - `opts` - Keyword list of options including `:model`, `:temperature`, `:max_tokens`

  ## Returns

  - `{:ok, response_map}` where response_map contains `:content`, `:model`, and `:usage`
  - `{:error, OpenAIClient.config_error()}` when the API key is not configured
  - `{:error, reason}` on any other failure
  """
  @spec chat(list(map()), keyword()) ::
          {:ok, %{content: String.t(), model: String.t(), usage: map()}}
          | {:error, OpenAIClient.config_error()}
          | {:error, term()}
  def chat(messages, opts \\ []) do
    model = Keyword.get(opts, :model, @default_model)
    prompt = extract_user_message(messages)

    case Prismatic.LLM.Clients.OpenAI.run(model, prompt, opts) do
      {:ok, response_text, usage} ->
        {:ok,
         %{
           content: response_text,
           model: model,
           usage: %{
             input_tokens: Map.get(usage, :input_tokens, 0),
             output_tokens: Map.get(usage, :output_tokens, 0),
             total_tokens: Map.get(usage, :total_tokens, 0)
           }
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Stream a chat response from OpenAI.

  Converts messages to proper format and delegates to the underlying
  OpenAI client's streaming functionality.

  ## Parameters

  - `messages` - List of message maps
  - `opts` - Keyword list of options

  ## Returns

  - `{:ok, stream}` - Enumerable stream of text chunks
  - `{:error, OpenAIClient.config_error()}` when the API key is not configured
  - `{:error, reason}` - any other error
  """
  @spec stream_chat(list(map()), keyword()) ::
          {:ok, Enumerable.t()} | {:error, OpenAIClient.config_error()} | {:error, term()}
  def stream_chat(messages, opts \\ []) do
    model = Keyword.get(opts, :model, @default_model)
    prompt = extract_user_message(messages)

    # Create a stream function that collects chunks
    collector_pid = self()

    stream_fn = fn chunk ->
      send(collector_pid, {:chunk, chunk})
    end

    # Use the underlying client's streaming capability
    case Prismatic.LLM.Clients.OpenAI.run(model, prompt, Keyword.put(opts, :stream, stream_fn)) do
      {:ok, _full_response, _usage} ->
        # Create a stream that yields the chunks
        stream =
          Stream.unfold(:start, fn
            :start ->
              receive do
                {:chunk, chunk} -> {chunk, :continue}
              after
                100 -> nil
              end

            :continue ->
              receive do
                {:chunk, chunk} -> {chunk, :continue}
              after
                100 -> nil
              end
          end)

        {:ok, stream}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Generate embeddings for text.

  OpenAI embeddings are not implemented in this facade layer.
  Returns a descriptive error for now.

  ## Parameters

  - `text` - String or list of strings to embed
  - `opts` - Keyword list of options

  ## Returns

  - `{:error, reason}` - Error tuple
  """
  @spec embed(String.t() | list(String.t()), keyword()) :: {:error, term()}
  def embed(_text, _opts \\ []) do
    {:error,
     "OpenAI embeddings not implemented in facade layer - use Prismatic.LLM.Clients.OpenAI directly if needed"}
  end

  @doc """
  Check the health of the OpenAI provider.

  Delegates to `Prismatic.LLM.Clients.OpenAI.health_check/0`.

  ## Returns

  - `:ok` if the API key is configured
  - `{:error, OpenAIClient.config_error()}` if it is not
  """
  @spec health_check() :: :ok | {:error, OpenAIClient.config_error()}
  def health_check do
    Prismatic.LLM.Clients.OpenAI.health_check()
  end

  @doc """
  Check the health of the OpenAI provider with options.

  Delegates to `Prismatic.LLM.Clients.OpenAI.health_check/1`.

  ## Parameters

  - `opts` - Keyword list of options (e.g., `verbose: true`)

  Returns the same values as `health_check/0`.
  """
  @spec health_check(keyword()) :: :ok | {:error, OpenAIClient.config_error()}
  def health_check(opts) do
    Prismatic.LLM.Clients.OpenAI.health_check(opts)
  end

  @doc """
  List available OpenAI models.

  Returns the list of model identifiers wrapped in an `:ok` tuple
  with model maps containing an `:id` field.

  ## Returns

  - `{:ok, list}` where each element is `%{id: model_id}`
  """
  @spec list_models() :: {:ok, list(map())}
  def list_models do
    models =
      Prismatic.LLM.Clients.OpenAI.list_models()
      |> Enum.map(fn model_id -> %{id: model_id} end)

    {:ok, models}
  end

  @doc """
  List available OpenAI models with options.

  Options are currently unused. Returns the same result as `list_models/0`.

  ## Parameters

  - `opts` - Keyword list of options (reserved for future use)
  """
  @spec list_models(keyword()) :: {:ok, list(map())}
  def list_models(_opts) do
    list_models()
  end

  @doc """
  Estimate token count for a text string.

  Uses a simple heuristic of approximately 4 characters per token,
  which is a reasonable approximation for English text with GPT models.

  ## Parameters

  - `text` - The text string to count tokens for
  - `opts` - Keyword list of options (currently unused)

  ## Returns

  The estimated token count as an integer.
  """
  @spec count_tokens(String.t(), keyword()) :: non_neg_integer()
  def count_tokens(text, _opts \\ []) do
    div(String.length(text), 4)
  end

  # Private helpers

  @spec extract_user_message(list(map())) :: String.t()
  defp extract_user_message(messages) when is_list(messages) do
    messages
    |> Enum.filter(fn msg ->
      role = Map.get(msg, :role) || Map.get(msg, "role")
      role in ["user", :user]
    end)
    |> List.last()
    |> case do
      nil ->
        Logger.warning("No user message found in messages list, using empty prompt")
        ""

      msg ->
        Map.get(msg, :content) || Map.get(msg, "content") || ""
    end
  end

  defp extract_user_message(_), do: ""
end
