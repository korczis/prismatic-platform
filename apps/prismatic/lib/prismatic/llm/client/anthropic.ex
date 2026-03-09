defmodule Prismatic.LLM.Client.Anthropic do
  @moduledoc """
  Facade adapter for the Anthropic Claude LLM client.

  Wraps `Prismatic.LLM.Clients.Claude` to conform to the interface expected
  by `Prismatic.LLM` facade. Translates between the facade's message-based
  API and the underlying client's prompt-based API.

  ## Supported Models

  - `claude-3-5-sonnet-20241022` (default)
  - `claude-3-haiku-20240307`
  - `claude-3-opus-20240229`

  ## Usage

      messages = [%{role: "user", content: "Explain recursion"}]
      {:ok, response} = Prismatic.LLM.Client.Anthropic.chat(messages, model: "claude-3-5-sonnet-20241022")
      response.content
      # => "Recursion is a programming technique where..."
      response.usage.total_tokens
      # => 156
  """

  require Logger

  @default_model "claude-3-5-sonnet-20241022"

  @known_models [
    %{id: "claude-3-5-sonnet-20241022"},
    %{id: "claude-3-haiku-20240307"},
    %{id: "claude-3-opus-20240229"}
  ]

  @doc """
  Send a chat request to the Anthropic Claude API.

  Extracts the user message text from the messages list and delegates to
  `Prismatic.LLM.Clients.Claude.run/3`. Returns a normalized response map
  with content, model, and usage fields.

  ## Parameters

  - `messages` - List of message maps with `:role` and `:content` keys
  - `opts` - Keyword list of options including `:model`, `:temperature`, `:max_tokens`

  ## Returns

  - `{:ok, response_map}` where response_map contains `:content`, `:model`, and `:usage`
  - `{:error, reason}` on failure
  """
  @spec chat(list(map()), keyword()) ::
          {:ok, %{content: String.t(), model: String.t(), usage: map()}} | {:error, term()}
  def chat(messages, opts \\ []) do
    model = Keyword.get(opts, :model, @default_model)
    prompt = extract_user_message(messages)

    case Prismatic.LLM.Clients.Claude.run(model, prompt, opts) do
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
  Stream a chat response from the Anthropic Claude API.

  Converts messages to proper format and delegates to the underlying
  Claude client's streaming functionality.

  ## Parameters

  - `messages` - List of message maps
  - `opts` - Keyword list of options

  ## Returns

  - `{:ok, stream}` - Enumerable stream of text chunks
  - `{:error, reason}` - Error tuple
  """
  @spec stream_chat(list(map()), keyword()) :: {:ok, Enumerable.t()} | {:error, term()}
  def stream_chat(messages, opts \\ []) do
    model = Keyword.get(opts, :model, @default_model)
    prompt = extract_user_message(messages)

    # Create a stream function that collects chunks
    collector_pid = self()

    stream_fn = fn chunk ->
      send(collector_pid, {:chunk, chunk})
    end

    # Use the underlying client's streaming capability
    case Prismatic.LLM.Clients.Claude.run(model, prompt, Keyword.put(opts, :stream, stream_fn)) do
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

  Anthropic does not provide an embeddings API. This function always returns
  `{:error, :not_supported}`.

  ## Parameters

  - `text` - String or list of strings to embed
  - `opts` - Keyword list of options
  """
  @spec embed(String.t() | list(String.t()), keyword()) :: {:error, :not_supported}
  def embed(_text, _opts \\ []) do
    {:error, :not_supported}
  end

  @doc """
  Check the health of the Anthropic Claude provider.

  Delegates to `Prismatic.LLM.Clients.Claude.health_check/0`.

  ## Returns

  - `:ok` if the API key is configured
  - `{:error, reason}` if the provider is unavailable
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    Prismatic.LLM.Clients.Claude.health_check()
  end

  @doc """
  Check the health of the Anthropic Claude provider with options.

  Delegates to `Prismatic.LLM.Clients.Claude.health_check/1`.

  ## Parameters

  - `opts` - Keyword list of options (e.g., `verbose: true`)
  """
  @spec health_check(keyword()) :: :ok | {:error, term()}
  def health_check(opts) do
    Prismatic.LLM.Clients.Claude.health_check(opts)
  end

  @doc """
  List available Anthropic Claude models.

  Returns a static list of known Claude models wrapped in an `:ok` tuple.

  ## Returns

  - `{:ok, list}` where each element is `%{id: model_id}`
  """
  @spec list_models() :: {:ok, list(map())}
  def list_models do
    {:ok, @known_models}
  end

  @doc """
  List available Anthropic Claude models with options.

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
  which is a reasonable approximation for English text with Claude models.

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
