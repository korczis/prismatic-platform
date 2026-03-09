defmodule Prismatic.LLM.Client.Ollama do
  @moduledoc """
  Ollama LLM client adapter for the unified `Prismatic.LLM` facade.

  Wraps `PrismaticOllama` to provide the interface expected by the facade:
  `chat/2`, `stream_chat/2`, `embed/2`, `count_tokens/2`, `list_models/1`, `health_check/0`.
  """

  @compile {:no_warn_undefined, PrismaticOllama}

  require Logger

  @doc """
  Send a chat request to Ollama.

  Accepts a list of message maps and keyword options.
  Returns `{:ok, response_map}` with content, model, and usage fields.
  """
  @spec chat([map()], keyword()) :: {:ok, map()} | {:error, term()}
  def chat(messages, opts \\ []) do
    prompt = extract_prompt(messages)
    model = Keyword.get(opts, :model, default_model())

    case PrismaticOllama.chat(prompt, Keyword.put(opts, :model, model)) do
      {:ok, response} ->
        eval_count = Map.get(response, :eval_count, 0)

        {:ok,
         %{
           content: Map.get(response, :content, ""),
           model: Map.get(response, :model, model),
           usage: %{
             input_tokens: 0,
             output_tokens: eval_count,
             total_tokens: eval_count
           }
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "Stream chat responses from Ollama."
  @spec stream_chat([map()], keyword()) :: {:ok, Enumerable.t()} | {:error, term()}
  def stream_chat(messages, opts \\ []) do
    prompt = extract_prompt(messages)
    model = Keyword.get(opts, :model, default_model())

    # Create a stream function that collects chunks
    collector_pid = self()

    stream_fn = fn chunk ->
      send(collector_pid, {:chunk, chunk})
    end

    # Use the Ollama bridge's streaming capability via PrismaticOllama
    case Prismatic.LLM.Bridges.OllamaBridge.stream(
           prompt,
           stream_fn,
           Keyword.put(opts, :model, model)
         ) do
      {:ok, _full_response} ->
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

  @doc "Generate embeddings via Ollama."
  @spec embed(String.t() | [String.t()], keyword()) ::
          {:ok, [float()] | [[float()]]} | {:error, term()}
  def embed(text, opts \\ []) do
    PrismaticOllama.embed(text, opts)
  end

  @doc "Estimate token count (approximately 1 token per 4 characters)."
  @spec count_tokens(String.t(), keyword()) :: non_neg_integer()
  def count_tokens(text, _opts \\ []) when is_binary(text) do
    div(String.length(text), 4)
  end

  @doc "List available Ollama models."
  @spec list_models(keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_models(_opts \\ []) do
    case PrismaticOllama.list_models() do
      {:ok, models} ->
        formatted =
          Enum.map(models, fn model ->
            %{
              id: Map.get(model, :name, Map.get(model, "name", "unknown")),
              name: Map.get(model, :name, Map.get(model, "name", "unknown"))
            }
          end)

        {:ok, formatted}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "Check Ollama health."
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    case PrismaticOllama.health() do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @doc "Check Ollama health (with options)."
  @spec health_check(keyword()) :: :ok | {:error, term()}
  def health_check(_opts) do
    health_check()
  end

  defp extract_prompt(messages) when is_list(messages) do
    messages
    |> Enum.reverse()
    |> Enum.find_value("", fn
      %{role: :user, content: content} -> content
      %{role: "user", content: content} -> content
      _ -> nil
    end)
  end

  defp default_model do
    Application.get_env(:prismatic_ollama, :default_model, "qwen2.5-coder:7b")
  end
end
