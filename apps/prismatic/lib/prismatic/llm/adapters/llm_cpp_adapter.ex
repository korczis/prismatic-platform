defmodule Prismatic.LLM.Adapters.LlmCppAdapter do
  @moduledoc """
  LLM provider adapter for llama.cpp HTTP server.

  Communicates with a llama.cpp server (or compatible) running locally.
  Supports both streaming (SSE) and non-streaming completion endpoints.

  ## Configuration

  Set via environment variables or application config:

      config :prismatic, Prismatic.LLM.Adapters.LlmCppAdapter,
        base_url: "http://localhost:8080",
        timeout_ms: 120_000

  Environment: `LLMCPP_BASE_URL` (default: `http://localhost:8080`)

  ## llama.cpp Server Endpoints

    * `POST /completion` - Text completion (streaming and non-streaming)
    * `GET /v1/models` - List loaded models (OpenAI-compatible)
    * `GET /health` - Server health status
  """

  @behaviour Prismatic.LLM.ProviderBehaviour

  alias Prismatic.LLM.{Capabilities, Config, Error, Request, Response}

  require Logger

  @default_base_url "http://localhost:8080"
  @default_timeout 120_000

  # --- ProviderBehaviour callbacks ---

  @impl true
  @spec name() :: :llm_cpp
  def name, do: :llm_cpp

  @impl true
  @spec capabilities() :: Capabilities.Set.t()
  def capabilities, do: Capabilities.for_provider(:llm_cpp)

  @impl true
  @spec chat(Request.t()) :: {:ok, Response.t()} | {:error, Response.t()}
  def chat(%Request{} = request) do
    prompt = build_prompt(request)
    timeout = request.timeout || @default_timeout

    body =
      %{
        prompt: prompt,
        n_predict: request.max_tokens || 2048,
        stream: false
      }
      |> maybe_put(:temperature, request.temperature)
      |> maybe_put(:top_p, request.top_p)
      |> maybe_put(:stop, request.stop)

    case http_post("/completion", body, timeout) do
      {:ok, %{"content" => content} = resp_body} ->
        usage = extract_usage(resp_body)

        {:ok,
         Response.success(content,
           model: resp_body["model"] || "llama.cpp",
           usage: usage,
           metadata: %{generation_settings: resp_body["generation_settings"]}
         )}

      {:ok, unexpected} ->
        {:error, Response.error(:provider_error, "Unexpected response: #{inspect(unexpected)}")}

      {:error, reason} ->
        {:error, Response.error(Error.from_transport(reason, :llm_cpp))}
    end
  end

  @impl true
  @spec stream(Request.t()) :: {:ok, Enumerable.t()} | {:error, Response.t()}
  def stream(%Request{} = request) do
    prompt = build_prompt(request)
    timeout = request.timeout || @default_timeout

    body =
      %{
        prompt: prompt,
        n_predict: request.max_tokens || 2048,
        stream: true
      }
      |> maybe_put(:temperature, request.temperature)
      |> maybe_put(:top_p, request.top_p)
      |> maybe_put(:stop, request.stop)

    url = base_url() <> "/completion"
    headers = [{"content-type", "application/json"}]
    encoded = Jason.encode!(body)

    stream =
      Stream.resource(
        fn ->
          req = Finch.build(:post, url, headers, encoded)
          {:ok, ref} = Finch.request(req, finch_pool(), receive_timeout: timeout)
          ref
        end,
        fn
          %Finch.Response{body: body} = _ref ->
            chunks = parse_sse_chunks(body)
            {chunks, :done}

          :done ->
            {:halt, :done}

          ref ->
            {[], ref}
        end,
        fn _ref -> :ok end
      )

    {:ok, stream}
  rescue
    e ->
      {:error, Response.error(:connection_refused, Exception.message(e))}
  end

  @impl true
  @spec list_models() :: {:ok, [map()]} | {:error, term()}
  def list_models do
    case http_get("/v1/models", 5_000) do
      {:ok, %{"data" => models}} when is_list(models) ->
        parsed =
          Enum.map(models, fn m ->
            %{
              id: m["id"],
              name: m["id"],
              owned_by: m["owned_by"] || "local",
              created: m["created"]
            }
          end)

        {:ok, parsed}

      {:ok, _} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    case http_get("/health", 5_000) do
      {:ok, body} when is_map(body) ->
        status =
          case body["status"] do
            s when s in ["ok", "no slot available"] -> :healthy
            "loading model" -> :degraded
            _ -> :unhealthy
          end

        {:ok,
         %{
           status: status,
           version: body["version"] || body["build_number"],
           details: Map.drop(body, ["status", "version", "build_number"])
         }}

      {:ok, _} ->
        {:ok, %{status: :healthy, version: nil, details: %{}}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  @spec validate_config() :: :ok | {:error, [String.t()]}
  def validate_config do
    errors = []

    url = base_url()

    errors =
      if url == "" or is_nil(url), do: ["LLMCPP_BASE_URL is not set" | errors], else: errors

    case errors do
      [] -> :ok
      errs -> {:error, errs}
    end
  end

  # --- Private helpers ---

  defp build_prompt(%Request{} = req) do
    messages = Request.to_messages(req)

    messages
    |> Enum.map(fn
      %{role: "system", content: c} -> "### System:\n#{c}"
      %{role: "user", content: c} -> "### User:\n#{c}"
      %{role: "assistant", content: c} -> "### Assistant:\n#{c}"
      %{content: c} -> c
    end)
    |> Enum.join("\n\n")
    |> Kernel.<>("\n\n### Assistant:\n")
  end

  defp extract_usage(body) do
    tokens_evaluated = body["tokens_evaluated"] || 0
    tokens_predicted = body["tokens_predicted"] || 0

    %{
      input_tokens: tokens_evaluated,
      output_tokens: tokens_predicted,
      total_tokens: tokens_evaluated + tokens_predicted
    }
  end

  defp parse_sse_chunks(body) when is_binary(body) do
    body
    |> String.split("\n")
    |> Enum.filter(&String.starts_with?(&1, "data: "))
    |> Enum.map(&String.trim_leading(&1, "data: "))
    |> Enum.reject(&(&1 == "[DONE]"))
    |> Enum.flat_map(fn chunk ->
      case Jason.decode(chunk) do
        {:ok, %{"content" => content, "stop" => false}} -> [content]
        {:ok, %{"content" => content}} -> [content]
        _ -> []
      end
    end)
  end

  defp parse_sse_chunks(_), do: []

  defp base_url do
    config = Config.load()
    provider_config = Config.provider_config(config, :llm_cpp)
    Map.get(provider_config, :base_url, @default_base_url)
  end

  defp finch_pool do
    if Code.ensure_loaded?(Prismatic.Finch) do
      Prismatic.Finch
    else
      PrismaticClaude.Finch
    end
  end

  defp http_post(path, body, timeout) do
    url = base_url() <> path
    headers = [{"content-type", "application/json"}]
    encoded = Jason.encode!(body)

    req = Finch.build(:post, url, headers, encoded)

    case Finch.request(req, finch_pool(), receive_timeout: timeout) do
      {:ok, %Finch.Response{status: status, body: resp_body}} when status in 200..299 ->
        case Jason.decode(resp_body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:ok, %{"raw" => resp_body}}
        end

      {:ok, %Finch.Response{status: status, body: resp_body}} ->
        {:error, Error.from_http(status, resp_body, :llm_cpp)}

      {:error, %Mint.TransportError{reason: reason}} ->
        {:error, Error.from_transport(reason, :llm_cpp)}

      {:error, reason} ->
        {:error, Error.from_transport(reason, :llm_cpp)}
    end
  end

  defp http_get(path, timeout) do
    url = base_url() <> path

    req = Finch.build(:get, url)

    case Finch.request(req, finch_pool(), receive_timeout: timeout) do
      {:ok, %Finch.Response{status: status, body: resp_body}} when status in 200..299 ->
        case Jason.decode(resp_body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:ok, %{"raw" => resp_body}}
        end

      {:ok, %Finch.Response{status: status, body: resp_body}} ->
        {:error, Error.from_http(status, resp_body, :llm_cpp)}

      {:error, %Mint.TransportError{reason: reason}} ->
        {:error, Error.from_transport(reason, :llm_cpp)}

      {:error, reason} ->
        {:error, Error.from_transport(reason, :llm_cpp)}
    end
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
