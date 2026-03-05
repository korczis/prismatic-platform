defmodule Prismatic.LLM.Client.LMStudio do
  @moduledoc """
  LM Studio LLM client adapter for the unified `Prismatic.LLM` facade.

  LM Studio exposes an OpenAI-compatible API at `http://localhost:1234/v1`.
  Uses `Req` for HTTP communication.
  """

  require Logger

  @doc """
  Send a chat request to LM Studio.

  Converts messages to OpenAI-compatible format and sends to the local LM Studio server.
  """
  @spec chat(list(map()), keyword()) ::
          {:ok, %{content: String.t(), model: String.t(), usage: map()}} | {:error, term()}
  def chat(messages, opts \\ []) do
    model = Keyword.get(opts, :model, "default")
    temperature = Keyword.get(opts, :temperature, 0.7)
    max_tokens = Keyword.get(opts, :max_tokens, 1000)

    formatted_messages =
      Enum.map(messages, fn msg ->
        %{
          "role" => to_string(Map.get(msg, :role) || Map.get(msg, "role", "user")),
          "content" => Map.get(msg, :content) || Map.get(msg, "content", "")
        }
      end)

    body = %{
      "model" => model,
      "messages" => formatted_messages,
      "temperature" => temperature,
      "max_tokens" => max_tokens
    }

    case Req.post("#{base_url()}/v1/chat/completions",
           json: body,
           receive_timeout: 120_000,
           retry: false
         ) do
      {:ok, %{status: 200, body: resp}} ->
        content = get_in(resp, ["choices", Access.at(0), "message", "content"]) || ""
        usage = Map.get(resp, "usage", %{})

        {:ok,
         %{
           content: content,
           model: Map.get(resp, "model", model),
           usage: %{
             input_tokens: Map.get(usage, "prompt_tokens", 0),
             output_tokens: Map.get(usage, "completion_tokens", 0),
             total_tokens: Map.get(usage, "total_tokens", 0)
           }
         }}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "Stream chat is not yet implemented for LM Studio."
  @spec stream_chat(list(map()), keyword()) :: {:error, :not_implemented}
  def stream_chat(_messages, _opts \\ []), do: {:error, :not_implemented}

  @doc "Embeddings are not yet implemented for LM Studio."
  @spec embed(String.t() | list(String.t()), keyword()) :: {:error, :not_implemented}
  def embed(_text, _opts \\ []), do: {:error, :not_implemented}

  @doc "Check LM Studio health by querying the models endpoint."
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    case Req.get("#{base_url()}/v1/models", receive_timeout: 5_000, retry: false) do
      {:ok, %{status: 200}} -> :ok
      {:ok, %{status: status}} -> {:error, {:http_error, status}}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc "Check LM Studio health (with options)."
  @spec health_check(keyword()) :: :ok | {:error, term()}
  def health_check(_opts), do: health_check()

  @doc "List available LM Studio models."
  @spec list_models() :: {:ok, list(map())} | {:error, term()}
  def list_models do
    case Req.get("#{base_url()}/v1/models", receive_timeout: 5_000, retry: false) do
      {:ok, %{status: 200, body: %{"data" => models}}} ->
        formatted = Enum.map(models, fn m -> %{id: Map.get(m, "id", "unknown")} end)
        {:ok, formatted}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "List available LM Studio models (with options)."
  @spec list_models(keyword()) :: {:ok, list(map())} | {:error, term()}
  def list_models(_opts), do: list_models()

  @doc "Estimate token count."
  @spec count_tokens(String.t(), keyword()) :: non_neg_integer()
  def count_tokens(text, _opts \\ []) do
    div(String.length(text), 4)
  end

  defp base_url do
    Application.get_env(:prismatic_claude, :lmstudio_base_url, "http://localhost:1234")
  end
end
