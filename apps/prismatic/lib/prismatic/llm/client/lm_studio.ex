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

  @doc """
  Stream chat responses from LM Studio.

  Uses the OpenAI-compatible streaming endpoint at `/v1/chat/completions` with streaming enabled.
  """
  @spec stream_chat(list(map()), keyword()) :: {:ok, Enumerable.t()} | {:error, term()}
  def stream_chat(messages, opts \\ []) do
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
      "max_tokens" => max_tokens,
      "stream" => true
    }

    # Create the stream using Task.async_stream for non-blocking operation
    stream =
      Task.async_stream(
        [1],
        fn _ ->
          case Req.post("#{base_url()}/v1/chat/completions",
                 json: body,
                 receive_timeout: 120_000,
                 retry: false
               ) do
            {:ok, %{status: 200} = response} ->
              # For now, return the full response as a single chunk
              # This could be enhanced to parse SSE streaming later
              content =
                get_in(response.body, ["choices", Access.at(0), "message", "content"]) || ""

              {:ok, content}

            {:ok, %{status: status, body: error_body}} ->
              {:error, {:http_error, status, error_body}}

            {:error, reason} ->
              {:error, reason}
          end
        end,
        max_concurrency: 1,
        timeout: 125_000
      )

    # Transform the task stream to yield text chunks
    text_stream =
      Stream.map(stream, fn
        {:ok, {:ok, content}} -> content
        {:ok, {:error, reason}} -> raise "Stream error: #{inspect(reason)}"
        {:exit, reason} -> raise "Stream exit: #{inspect(reason)}"
      end)

    {:ok, text_stream}
  end

  @doc """
  Generate embeddings using LM Studio's OpenAI-compatible embeddings endpoint.

  Uses the `/v1/embeddings` endpoint which may or may not be available depending
  on the model loaded in LM Studio.
  """
  @spec embed(String.t() | list(String.t()), keyword()) ::
          {:ok, [float()] | [[float()]]} | {:error, term()}
  def embed(text, opts \\ []) do
    model = Keyword.get(opts, :model, "text-embedding-ada-002")

    # Prepare input - can be string or list
    input =
      case text do
        texts when is_list(texts) -> texts
        single_text when is_binary(single_text) -> single_text
        _ -> to_string(text)
      end

    body = %{
      "model" => model,
      "input" => input
    }

    case Req.post("#{base_url()}/v1/embeddings",
           json: body,
           receive_timeout: 60_000,
           retry: false
         ) do
      {:ok, %{status: 200, body: response_data}} ->
        embeddings = get_in(response_data, ["data"])

        if embeddings do
          # Extract embedding vectors
          vectors =
            Enum.map(embeddings, fn embedding ->
              Map.get(embedding, "embedding", [])
            end)

          # Return single vector for string input, list of vectors for list input
          result =
            case text do
              _ when is_list(text) -> vectors
              _ -> List.first(vectors, [])
            end

          {:ok, result}
        else
          {:error, "No embeddings data in response"}
        end

      {:ok, %{status: 404}} ->
        {:error,
         "Embeddings endpoint not available - ensure LM Studio has an embedding model loaded"}

      {:ok, %{status: status, body: error_body}} ->
        {:error, {:http_error, status, error_body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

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
