defmodule PrismaticOllama.Chat do
  @moduledoc """
  Chat and text generation operations using Ollama local models.

  Supports both chat completions (multi-turn conversations) and
  single-shot text generation.
  """

  alias PrismaticOllama.Telemetry

  @doc """
  Send a chat message to an Ollama model.

  ## Parameters

    * `prompt` - The user message string
    * `opts` - Options:
      * `:model` - Model name (default: configured default)
      * `:system` - System prompt
      * `:temperature` - Sampling temperature (0.0-2.0)
      * `:context` - Previous conversation context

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
    system = Keyword.get(opts, :system)
    temperature = Keyword.get(opts, :temperature, 0.7)
    context = Keyword.get(opts, :context)

    messages = build_messages(prompt, system)

    body = %{
      model: model,
      messages: messages,
      stream: false,
      options: %{temperature: temperature}
    }

    body = if context, do: Map.put(body, :context, context), else: body

    metadata = %{model: model, prompt_length: byte_size(prompt)}

    Telemetry.span([:prismatic_ollama, :chat], metadata, fn ->
      start_time = System.monotonic_time(:millisecond)

      case http_client().post("/api/chat", body) do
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

  @spec default_model() :: String.t()
  defp default_model do
    Application.get_env(:prismatic_ollama, :default_model, "qwen2.5-coder:7b")
  end

  @spec http_client() :: module()
  defp http_client do
    PrismaticOllama.HttpClient.client()
  end
end
