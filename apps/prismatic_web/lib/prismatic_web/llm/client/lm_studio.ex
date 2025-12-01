defmodule PrismaticWeb.LLM.Client.LMStudio do
  @moduledoc """
  LM Studio local server adapter with production-ready HTTP client.

  Provides integration with LM Studio's local OpenAI-compatible API via Req.

  ## Configuration

  Default endpoint: `http://localhost:1234`

  ## Features

  - HTTP client with `/v1/models` for model listing (OpenAI-compatible)
  - Health check via `/v1/models` availability
  - Streaming inference via `/v1/chat/completions` with SSE
  - Non-streaming completion via `/v1/chat/completions`
  - OpenAI-compatible message format
  - Connection pooling and retry logic
  - Comprehensive error normalization

  ## References

  - LM Studio: https://lmstudio.ai/
  - OpenAI API: https://platform.openai.com/docs/api-reference
  """

  @behaviour PrismaticWeb.LLM.Client.Behaviour

  alias PrismaticWeb.LLM.Gateway.Errors

  require Logger

  @connection_timeout 5_000
  @receive_timeout 60_000

  @impl true
  @spec init(keyword()) :: {:ok, map()} | {:error, term()}
  def init(opts) do
    endpoint = Keyword.get(opts, :endpoint, "http://localhost:1234")
    timeout = Keyword.get(opts, :timeout, @receive_timeout)

    state = %{
      endpoint: endpoint,
      timeout: timeout,
      initialized_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      req_client: build_req_client(endpoint, timeout)
    }

    Logger.info("[LLM.LMStudio] Initialized with endpoint: #{endpoint}")

    :telemetry.execute(
      [:prismatic_web, :llm, :client, :init],
      %{count: 1},
      %{adapter: :lm_studio, endpoint: endpoint}
    )

    {:ok, state}
  end

  @impl true
  @spec models(map()) :: {:ok, [map()]} | {:error, term()}
  def models(state) do
    start_time = System.monotonic_time(:millisecond)

    case Req.get(state.req_client, url: "/v1/models") do
      {:ok, %{status: 200, body: %{"data" => models}}} ->
        parsed_models = Enum.map(models, &parse_model/1)
        latency = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :llm, :client, :models],
          %{count: length(parsed_models), latency_ms: latency},
          %{adapter: :lm_studio, endpoint: state.endpoint}
        )

        {:ok, parsed_models}

      {:ok, %{status: status, body: body}} ->
        error =
          Errors.create_error(:runtime_unavailable,
            runtime: :lm_studio,
            endpoint: state.endpoint,
            status: status,
            body: body
          )

        Logger.warning("[LLM.LMStudio] Failed to fetch models: #{error.message}")
        {:error, error}

      {:error, %{reason: :econnrefused}} ->
        error =
          Errors.create_error(:connection_refused,
            runtime: :lm_studio,
            endpoint: state.endpoint
          )

        Logger.warning("[LLM.LMStudio] Connection refused: #{error.message}")
        {:error, error}

      {:error, %{reason: :timeout}} ->
        error =
          Errors.create_error(:connection_timeout,
            runtime: :lm_studio,
            endpoint: state.endpoint,
            timeout_ms: @connection_timeout
          )

        Logger.warning("[LLM.LMStudio] Connection timeout: #{error.message}")
        {:error, error}

      {:error, reason} ->
        error =
          Errors.create_error(:runtime_unavailable,
            runtime: :lm_studio,
            endpoint: state.endpoint,
            reason: reason
          )

        Logger.error("[LLM.LMStudio] Unexpected error: #{inspect(reason)}")
        {:error, error}
    end
  end

  @impl true
  @spec health(map()) :: map()
  def health(state) do
    start_time = System.monotonic_time(:millisecond)

    # LM Studio uses /v1/models endpoint for health check (OpenAI-compatible)
    case Req.get(state.req_client, url: "/v1/models") do
      {:ok, %{status: 200, body: %{"data" => _models}}} ->
        latency = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :llm, :client, :health],
          %{latency_ms: latency, status: :healthy},
          %{adapter: :lm_studio, endpoint: state.endpoint}
        )

        %{
          status: :healthy,
          version: "lm-studio",
          latency_ms: latency,
          last_check: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          error: nil,
          endpoint: state.endpoint
        }

      {:ok, %{status: status}} ->
        latency = System.monotonic_time(:millisecond) - start_time

        %{
          status: :degraded,
          version: nil,
          latency_ms: latency,
          last_check: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          error: "HTTP #{status}",
          endpoint: state.endpoint
        }

      {:error, %{reason: :econnrefused}} ->
        %{
          status: :unhealthy,
          version: nil,
          latency_ms: nil,
          last_check: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          error: "Connection refused",
          endpoint: state.endpoint
        }

      {:error, %{reason: :timeout}} ->
        latency = System.monotonic_time(:millisecond) - start_time

        %{
          status: :unhealthy,
          version: nil,
          latency_ms: latency,
          last_check: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          error: "Connection timeout",
          endpoint: state.endpoint
        }

      {:error, reason} ->
        %{
          status: :unhealthy,
          version: nil,
          latency_ms: nil,
          last_check: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          error: inspect(reason),
          endpoint: state.endpoint
        }
    end
  end

  @impl true
  @spec stream(map(), map(), function()) :: {:ok, reference()} | {:error, term()}
  def stream(request, state, callback) do
    stream_ref = make_ref()

    payload = %{
      model: request.model,
      messages: [%{role: "user", content: request.prompt}],
      stream: true,
      temperature: Map.get(request, :temperature, 0.7),
      max_tokens: Map.get(request, :max_tokens, 512)
    }

    # Spawn async process to handle streaming
    task =
      Task.async(fn ->
        case Req.post(state.req_client,
               url: "/v1/chat/completions",
               json: payload,
               into: fn {:data, data}, {req, resp} ->
                 handle_stream_chunk(data, callback)
                 {:cont, {req, resp}}
               end
             ) do
          {:ok, _response} ->
            callback.(%{type: :done, content: "", tokens: nil, metadata: %{}})

          {:error, reason} ->
            error =
              Errors.create_error(:stream_failed,
                runtime: :lm_studio,
                reason: reason,
                stream_ref: stream_ref
              )

            callback.(%{type: :error, content: error.message, metadata: %{error: error}})
        end
      end)

    :telemetry.execute(
      [:prismatic_web, :llm, :client, :stream_start],
      %{count: 1},
      %{adapter: :lm_studio, model: request.model, stream_ref: stream_ref}
    )

    # Store task reference for potential cancellation
    Process.put({:stream_task, stream_ref}, task)

    {:ok, stream_ref}
  end

  @impl true
  @spec complete(map(), map()) :: {:ok, map()} | {:error, term()}
  def complete(request, state) do
    start_time = System.monotonic_time(:millisecond)

    payload = %{
      model: request.model,
      messages: [%{role: "user", content: request.prompt}],
      stream: false,
      temperature: Map.get(request, :temperature, 0.7),
      max_tokens: Map.get(request, :max_tokens, 512)
    }

    case Req.post(state.req_client, url: "/v1/chat/completions", json: payload) do
      {:ok, %{status: 200, body: body}} ->
        latency = System.monotonic_time(:millisecond) - start_time

        content = get_in(body, ["choices", Access.at(0), "message", "content"]) || ""
        usage = Map.get(body, "usage", %{})

        response = %{
          content: content,
          model: Map.get(body, "model", request.model),
          tokens: Map.get(usage, "completion_tokens"),
          metadata: %{
            duration_ms: latency,
            prompt_tokens: Map.get(usage, "prompt_tokens"),
            total_tokens: Map.get(usage, "total_tokens")
          }
        }

        :telemetry.execute(
          [:prismatic_web, :llm, :client, :complete],
          %{latency_ms: latency, tokens: response.tokens || 0},
          %{adapter: :lm_studio, model: request.model}
        )

        {:ok, response}

      {:ok, %{status: 404}} ->
        error =
          Errors.create_error(:invalid_model,
            runtime: :lm_studio,
            model: request.model,
            endpoint: state.endpoint
          )

        {:error, error}

      {:ok, %{status: status, body: body}} ->
        error =
          Errors.create_error(:invalid_request,
            runtime: :lm_studio,
            status: status,
            reason: inspect(body)
          )

        {:error, error}

      {:error, %{reason: :econnrefused}} ->
        error =
          Errors.create_error(:connection_refused,
            runtime: :lm_studio,
            endpoint: state.endpoint
          )

        {:error, error}

      {:error, %{reason: :timeout}} ->
        error =
          Errors.create_error(:request_timeout,
            runtime: :lm_studio,
            endpoint: state.endpoint,
            timeout_ms: state.timeout
          )

        {:error, error}

      {:error, reason} ->
        error =
          Errors.create_error(:runtime_unavailable,
            runtime: :lm_studio,
            endpoint: state.endpoint,
            reason: reason
          )

        {:error, error}
    end
  end

  # Private Functions

  defp build_req_client(endpoint, timeout) do
    Req.new(
      base_url: endpoint,
      connect_options: [timeout: @connection_timeout],
      receive_timeout: timeout,
      retry: :transient,
      max_retries: 3,
      retry_delay: fn attempt -> round(100 * :math.pow(2, attempt)) end
    )
  end

  defp parse_model(%{"id" => id} = model) do
    %{
      id: id,
      name: extract_display_name(id),
      size: nil,
      modified_at: parse_created_at(Map.get(model, "created")),
      details: %{
        object: Map.get(model, "object"),
        owned_by: Map.get(model, "owned_by")
      }
    }
  end

  defp extract_display_name(id) do
    # LM Studio IDs are like "TheBloke/Llama-2-7B-Chat-GGUF/llama-2-7b-chat.Q4_K_M.gguf"
    # Extract a friendly name from the path
    id
    |> String.split("/")
    |> List.last()
    |> String.replace(~r/\.(gguf|bin)$/, "")
    |> String.replace(~r/[._-]/, " ")
    |> String.capitalize()
  end

  defp parse_created_at(nil), do: nil

  defp parse_created_at(unix_timestamp) when is_integer(unix_timestamp) do
    unix_timestamp
    |> DateTime.from_unix()
    |> case do
      {:ok, dt} -> dt
      _ -> nil
    end
  end

  defp handle_stream_chunk(data, callback) do
    # LM Studio sends SSE format: "data: {...}\n\n"
    data
    |> String.split("\n")
    |> Enum.each(fn line ->
      case String.trim_leading(line, "data: ") do
        ^line ->
          :ok

        "[DONE]" ->
          :ok

        json_str when byte_size(json_str) > 0 ->
          case Jason.decode(json_str) do
            {:ok, %{"choices" => [%{"delta" => %{"content" => content}} | _]}} ->
              callback.(%{
                type: :content,
                content: content,
                tokens: nil,
                metadata: %{}
              })

            {:ok, %{"choices" => [%{"finish_reason" => _reason} | _]}} ->
              # Stream completion marker
              :ok

            {:error, _reason} ->
              :ok

            _ ->
              :ok
          end

        _ ->
          :ok
      end
    end)
  end
end
