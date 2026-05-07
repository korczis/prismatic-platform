defmodule Prismatic.LLM.Adapters.LMStudioAdapter do
  @moduledoc """
  LLM provider adapter for LM Studio's OpenAI-compatible API.

  LM Studio exposes an OpenAI-compatible endpoint at `http://localhost:1234`.
  This adapter uses the `/v1/chat/completions` and `/v1/models` endpoints.

  ## Configuration

      config :prismatic, Prismatic.LLM.Adapters.LMStudioAdapter,
        base_url: "http://localhost:1234"

  Environment: `LMSTUDIO_BASE_URL` (default: `http://localhost:1234`)
  """

  @behaviour Prismatic.LLM.ProviderBehaviour

  alias Prismatic.LLM.{Capabilities, Config, Error, Request, Response}

  require Logger

  @default_base_url "http://localhost:1234"
  @default_timeout 120_000

  @impl true
  @spec name() :: :lm_studio
  def name, do: :lm_studio

  @impl true
  @spec capabilities() :: Capabilities.Set.t()
  def capabilities, do: Capabilities.for_provider(:lm_studio)

  @impl true
  @spec chat(Request.t()) :: {:ok, Response.t()} | {:error, Response.t()}
  def chat(%Request{} = request) do
    messages = Request.to_messages(request)
    timeout = request.timeout || @default_timeout

    body =
      %{
        model: request.model || "default",
        messages: messages,
        stream: false
      }
      |> maybe_put(:temperature, request.temperature)
      |> maybe_put(:max_tokens, request.max_tokens)
      |> maybe_put(:top_p, request.top_p)
      |> maybe_put(:stop, request.stop)

    case http_post("/v1/chat/completions", body, timeout) do
      {:ok, %{"choices" => [%{"message" => %{"content" => content}} | _]} = resp} ->
        usage = extract_usage(resp)

        {:ok,
         Response.success(content,
           model: resp["model"] || request.model,
           usage: usage
         )}

      {:ok, unexpected} ->
        {:error, Response.error(:provider_error, "Unexpected response: #{inspect(unexpected)}")}

      {:error, %Error{} = err} ->
        {:error, Response.error(err)}

      {:error, reason} ->
        {:error, Response.error(Error.from_transport(reason, :lm_studio))}
    end
  end

  @impl true
  @spec stream(Request.t()) :: {:ok, Enumerable.t()} | {:error, Response.t()}
  def stream(%Request{} = request) do
    messages = Request.to_messages(request)
    timeout = request.timeout || @default_timeout

    body =
      %{
        model: request.model || "default",
        messages: messages,
        stream: true
      }
      |> maybe_put(:temperature, request.temperature)
      |> maybe_put(:max_tokens, request.max_tokens)

    url = base_url() <> "/v1/chat/completions"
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
              name: extract_display_name(m["id"]),
              owned_by: m["owned_by"] || "local"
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
    case http_get("/v1/models", 5_000) do
      {:ok, %{"data" => models}} when is_list(models) ->
        {:ok,
         %{
           status: :healthy,
           version: "lm-studio",
           models_count: length(models),
           details: %{}
         }}

      {:ok, _} ->
        {:ok, %{status: :healthy, version: "lm-studio", details: %{}}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # --- Private ---

  defp extract_usage(%{"usage" => %{"total_tokens" => t} = usage}) do
    %{
      input_tokens: usage["prompt_tokens"] || 0,
      output_tokens: usage["completion_tokens"] || 0,
      total_tokens: t
    }
  end

  defp extract_usage(_), do: nil

  defp extract_display_name(nil), do: "unknown"

  defp extract_display_name(id) when is_binary(id) do
    id
    |> String.split("/")
    |> List.last()
    |> String.replace(~r/\.(gguf|bin)$/i, "")
    |> String.replace(~r/[-_]/, " ")
  end

  defp parse_sse_chunks(body) when is_binary(body) do
    body
    |> String.split("\n")
    |> Enum.filter(&String.starts_with?(&1, "data: "))
    |> Enum.map(&String.trim_leading(&1, "data: "))
    |> Enum.reject(&(&1 == "[DONE]"))
    |> Enum.flat_map(fn chunk ->
      case Jason.decode(chunk) do
        {:ok, %{"choices" => [%{"delta" => %{"content" => c}} | _]}} when is_binary(c) -> [c]
        _ -> []
      end
    end)
  end

  defp parse_sse_chunks(_), do: []

  defp base_url do
    config = Config.load()
    provider_config = Config.provider_config(config, :lm_studio)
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
      {:ok, %Finch.Response{status: s, body: b}} when s in 200..299 ->
        case Jason.decode(b) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:ok, %{"raw" => b}}
        end

      {:ok, %Finch.Response{status: s, body: b}} ->
        {:error, Error.from_http(s, b, :lm_studio)}

      {:error, %Mint.TransportError{reason: reason}} ->
        {:error, Error.from_transport(reason, :lm_studio)}

      {:error, reason} ->
        {:error, Error.from_transport(reason, :lm_studio)}
    end
  end

  defp http_get(path, timeout) do
    url = base_url() <> path
    req = Finch.build(:get, url)

    case Finch.request(req, finch_pool(), receive_timeout: timeout) do
      {:ok, %Finch.Response{status: s, body: b}} when s in 200..299 ->
        case Jason.decode(b) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:ok, %{"raw" => b}}
        end

      {:ok, %Finch.Response{status: s, body: b}} ->
        {:error, Error.from_http(s, b, :lm_studio)}

      {:error, %Mint.TransportError{reason: reason}} ->
        {:error, Error.from_transport(reason, :lm_studio)}

      {:error, reason} ->
        {:error, Error.from_transport(reason, :lm_studio)}
    end
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
