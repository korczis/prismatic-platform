defmodule PrismaticOllama.Chat do
  @moduledoc """
  Chat and text generation operations using Ollama local models.

  Supports both chat completions (multi-turn conversations) and
  single-shot text generation.
  """

  alias PrismaticOllama.Telemetry

  @default_temperature 0.7

  @doc """
  Send a chat message to an Ollama model.

  ## Parameters

    * `prompt` - The user message string
    * `opts` - Options:
      * `:model` - Model name (default: configured default)
      * `:system` - System prompt
      * `:temperature` - Sampling temperature (0.0-2.0). Wins over any
        `temperature` inside `:options`; see `build_chat_body/3` for precedence.
      * `:context` - Previous conversation context
      * `:format` - `"json"` or a JSON schema map; Ollama then constrains the
        reply to it (structured output)
      * `:options` - extra Ollama model options merged into `options`, e.g.
        `%{num_ctx: 16_384, seed: 1}`. Ollama's default context window is small
        and silently truncates long prompts.
      * `:timeout` - HTTP receive timeout in ms (default: `:timeout_ms` config)

  ## Returns

    * `{:ok, response}` - Map with `:content`, `:model`, `:latency_ms`
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, response} = PrismaticOllama.Chat.chat("Hello")
      iex> is_binary(response.content)
      true

      iex> {:ok, response} = PrismaticOllama.Chat.chat("Hi", model: "llama3")
      iex> is_integer(response.latency_ms)
      true

  """
  @spec chat(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def chat(prompt, opts \\ []) when is_binary(prompt) do
    model = Keyword.get(opts, :model, default_model())
    body = build_chat_body(prompt, model, opts)

    metadata = %{model: model, prompt_length: byte_size(prompt)}

    Telemetry.span([:prismatic_ollama, :chat], metadata, fn ->
      start_time = System.monotonic_time(:millisecond)

      case post_chat(body, opts) do
        {:ok, %{"message" => %{"content" => content}} = response} ->
          latency = System.monotonic_time(:millisecond) - start_time

          {:ok,
           %{
             content: content,
             model: Map.get(response, "model", model),
             latency_ms: latency,
             context: Map.get(response, "context"),
             eval_count: Map.get(response, "eval_count"),
             eval_duration: Map.get(response, "eval_duration")
           }}

        {:ok, unexpected} ->
          {:error, {:unexpected_response, unexpected}}

        {:error, reason} ->
          {:error, reason}
      end
    end)
  end

  @doc """
  Generate text completion (non-chat mode).

  ## Parameters

    * `prompt` - The prompt string
    * `opts` - Options:
      * `:model` - Model name
      * `:temperature` - Sampling temperature
      * `:max_tokens` - Maximum tokens to generate

  ## Returns

    * `{:ok, response}` - Map with `:text`, `:model`, `:latency_ms`
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, response} = PrismaticOllama.Chat.generate("Once upon a time")
      iex> is_binary(response.text)
      true

  """
  @spec generate(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def generate(prompt, opts \\ []) when is_binary(prompt) do
    model = Keyword.get(opts, :model, default_model())
    temperature = Keyword.get(opts, :temperature, 0.7)

    body = %{
      model: model,
      prompt: prompt,
      stream: false,
      options: %{temperature: temperature}
    }

    metadata = %{model: model, prompt_length: byte_size(prompt)}

    Telemetry.span([:prismatic_ollama, :generate], metadata, fn ->
      start_time = System.monotonic_time(:millisecond)

      case http_client().post("/api/generate", body) do
        {:ok, %{"response" => text} = response} ->
          latency = System.monotonic_time(:millisecond) - start_time

          {:ok,
           %{
             text: text,
             model: Map.get(response, "model", model),
             latency_ms: latency,
             context: Map.get(response, "context"),
             eval_count: Map.get(response, "eval_count"),
             eval_duration: Map.get(response, "eval_duration")
           }}

        {:ok, unexpected} ->
          {:error, {:unexpected_response, unexpected}}

        {:error, reason} ->
          {:error, reason}
      end
    end)
  end

  @doc """
  Build the messages list for a chat request.

  Constructs the message array with an optional system prompt followed
  by the user prompt.

  ## Parameters

    * `prompt` - The user message content
    * `system` - Optional system prompt (nil to omit)

  ## Returns

  A list of message maps with `:role` and `:content` keys.

  ## Examples

      iex> PrismaticOllama.Chat.build_messages("hello", nil)
      [%{role: "user", content: "hello"}]

      iex> PrismaticOllama.Chat.build_messages("hello", "Be concise")
      [%{role: "system", content: "Be concise"}, %{role: "user", content: "hello"}]

  """
  @spec build_messages(String.t(), String.t() | nil) :: [map()]
  def build_messages(prompt, nil), do: [%{role: "user", content: prompt}]

  def build_messages(prompt, system) do
    [
      %{role: "system", content: system},
      %{role: "user", content: prompt}
    ]
  end

  @doc """
  Build the `/api/chat` request body for `prompt` and `model` from `chat/2` options.

  ## Temperature precedence

  The model `options` map is resolved in three layers, highest priority last:

    1. the default temperature `#{@default_temperature}`, used only when neither
       layer below sets one;
    2. the caller's `:options` map (atom or string keys), merged as given;
    3. an explicit `:temperature` option, which always wins — it replaces any
       `temperature` / `"temperature"` key coming from `:options`.

  ## Examples

      iex> body = PrismaticOllama.Chat.build_chat_body("hi", "m", temperature: 0.1,
      ...>   options: %{temperature: 0.9, seed: 1})
      iex> body.options
      %{temperature: 0.1, seed: 1}

      iex> PrismaticOllama.Chat.build_chat_body("hi", "m", options: %{temperature: 0.9}).options
      %{temperature: 0.9}

      iex> PrismaticOllama.Chat.build_chat_body("hi", "m", []).options
      %{temperature: 0.7}

  """
  @spec build_chat_body(String.t(), String.t(), keyword()) :: map()
  def build_chat_body(prompt, model, opts) when is_binary(prompt) and is_list(opts) do
    body = %{
      model: model,
      messages: build_messages(prompt, Keyword.get(opts, :system)),
      stream: false,
      options: model_options(opts)
    }

    body
    |> put_if_present(:context, Keyword.get(opts, :context))
    |> put_if_present(:format, Keyword.get(opts, :format))
  end

  defp model_options(opts) do
    caller_options = Keyword.get(opts, :options, %{})

    case Keyword.fetch(opts, :temperature) do
      {:ok, temperature} ->
        caller_options
        |> Map.delete("temperature")
        |> Map.put(:temperature, temperature)

      :error ->
        if Map.has_key?(caller_options, :temperature) or
             Map.has_key?(caller_options, "temperature"),
           do: caller_options,
           else: Map.put(caller_options, :temperature, @default_temperature)
    end
  end

  defp put_if_present(map, _key, nil), do: map
  defp put_if_present(map, key, value), do: Map.put(map, key, value)

  defp post_chat(body, opts) do
    case Keyword.fetch(opts, :timeout) do
      {:ok, timeout} -> http_client().post("/api/chat", body, timeout: timeout)
      :error -> http_client().post("/api/chat", body)
    end
  end

  @spec default_model() :: String.t()
  defp default_model do
    Application.get_env(:prismatic_ollama, :default_model, "qwen2.5-coder:7b")
  end

  @spec http_client() :: module()
  defp http_client do
    PrismaticOllama.HttpClient.client()
  end
end
