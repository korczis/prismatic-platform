defmodule PrismaticWeb.LLM.Client.LlamaCPP do
  @moduledoc """
  LlamaCPP server adapter with production-ready HTTP client.

  Provides integration with llama.cpp server via Req HTTP client.

  ## Configuration

  Default endpoint: `http://localhost:8080`

  ## Features

  - HTTP client with `/v1/models` for model listing
  - Health check via `/health`
  - Streaming inference via `/completion` with SSE
  - Non-streaming completion via `/completion`
  - Connection pooling and retry logic
  - Comprehensive error normalization

  ## References

  - llama.cpp server: https://github.com/ggerganov/llama.cpp/tree/master/examples/server
  """

  @behaviour PrismaticWeb.LLM.Client.Behaviour

  alias PrismaticWeb.LLM.Gateway.Errors

  require Logger

  @connection_timeout 5_000
  @receive_timeout 60_000

  @impl true
  @spec init(keyword()) :: {:ok, map()} | {:error, term()}
  def init(opts) do
    endpoint = Keyword.get(opts, :endpoint, "http://localhost:8080")
    timeout = Keyword.get(opts, :timeout, @receive_timeout)

    state = %{
      endpoint: endpoint,
      timeout: timeout,
      initialized_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      req_client: build_req_client(endpoint, timeout)
    }

    Logger.info("[LLM.LlamaCPP] Initialized with endpoint: #{endpoint}")

    :telemetry.execute(
      [:prismatic_web, :llm, :client, :init],
      %{count: 1},
      %{adapter: :llama_cpp, endpoint: endpoint}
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
          %{adapter: :llama_cpp, endpoint: state.endpoint}
        )

        {:ok, parsed_models}

      {:ok, %{status: status, body: body}} ->
        error =
          Errors.create_error(:runtime_unavailable,
            runtime: :llama_cpp,
            endpoint: state.endpoint,
            status: status,
            body: body
          )

        Logger.warning("[LLM.LlamaCPP] Failed to fetch models: #{error.message}")
        {:error, error}

      {:error, %{reason: :econnrefused}} ->
        error =
          Errors.create_error(:connection_refused,
            runtime: :llama_cpp,
            endpoint: state.endpoint
          )

        Logger.warning("[LLM.LlamaCPP] Connection refused: #{error.message}")
        {:error, error}

      {:error, %{reason: :timeout}} ->
        error =
          Errors.create_error(:connection_timeout,
            runtime: :llama_cpp,
            endpoint: state.endpoint,
            timeout_ms: @connection_timeout
          )

        Logger.warning("[LLM.LlamaCPP] Connection timeout: #{error.message}")
        {:error, error}

      {:error, reason} ->
        error =
          Errors.create_error(:runtime_unavailable,
            runtime: :llama_cpp,
            endpoint: state.endpoint,
            reason: reason
          )

        Logger.error("[LLM.LlamaCPP] Unexpected error: #{inspect(reason)}")
        {:error, error}
    end
  end

  @impl true
  @spec health(map()) :: map()
  def health(state) do
    start_time = System.monotonic_time(:millisecond)

    case Req.get(state.req_client, url: "/health") do
      {:ok, %{status: 200, body: body}} ->
        latency = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :llm, :client, :health],
          %{latency_ms: latency, status: :healthy},
          %{adapter: :llama_cpp, endpoint: state.endpoint}
        )

        %{
          status: :healthy,
          version: extract_version(body),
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
      prompt: request.prompt,
      stream: true,
      temperature: Map.get(request, :temperature, 0.7),
      n_predict: Map.get(request, :max_tokens, 512)
    }

    # Spawn async process to handle streaming
    task =
      Task.async(fn ->
        case Req.post(state.req_client,
               url: "/completion",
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
                runtime: :llama_cpp,
                reason: reason,
                stream_ref: stream_ref
              )

            callback.(%{type: :error, content: error.message, metadata: %{error: error}})
        end
      end)

    :telemetry.execute(
      [:prismatic_web, :llm, :client, :stream_start],
      %{count: 1},
      %{adapter: :llama_cpp, model: request.model, stream_ref: stream_ref}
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
      prompt: request.prompt,
      stream: false,
      temperature: Map.get(request, :temperature, 0.7),
      n_predict: Map.get(request, :max_tokens, 512)
    }

    case Req.post(state.req_client, url: "/completion", json: payload) do
      {:ok, %{status: 200, body: body}} ->
        latency = System.monotonic_time(:millisecond) - start_time

        response = %{
          content: Map.get(body, "content", ""),
          model: request.model,
          tokens: Map.get(body, "tokens_evaluated"),
          metadata: %{
            duration_ms: latency,
            prompt_tokens: Map.get(body, "tokens_predicted"),
            timings: Map.get(body, "timings", %{})
          }
        }

        :telemetry.execute(
          [:prismatic_web, :llm, :client, :complete],
          %{latency_ms: latency, tokens: response.tokens || 0},
          %{adapter: :llama_cpp, model: request.model}
        )

        {:ok, response}

      {:ok, %{status: 404}} ->
        error =
          Errors.create_error(:invalid_model,
            runtime: :llama_cpp,
            model: request.model,
            endpoint: state.endpoint
          )

        {:error, error}

      {:ok, %{status: status, body: body}} ->
        error =
          Errors.create_error(:invalid_request,
            runtime: :llama_cpp,
            status: status,
            reason: inspect(body)
          )

        {:error, error}

      {:error, %{reason: :econnrefused}} ->
        error =
          Errors.create_error(:connection_refused,
            runtime: :llama_cpp,
            endpoint: state.endpoint
          )

        {:error, error}

      {:error, %{reason: :timeout}} ->
        error =
          Errors.create_error(:request_timeout,
            runtime: :llama_cpp,
            endpoint: state.endpoint,
            timeout_ms: state.timeout
          )

        {:error, error}

      {:error, reason} ->
        error =
          Errors.create_error(:runtime_unavailable,
            runtime: :llama_cpp,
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
      name: Map.get(model, "id", id),
      size: nil,
      modified_at: nil,
      details: Map.take(model, ["object", "owned_by"])
    }
  end

  defp extract_version(body) when is_map(body) do
    Map.get(body, "version") || Map.get(body, "build_number")
  end

  defp extract_version(_), do: nil

  defp handle_stream_chunk(data, callback) do
    # llama.cpp sends SSE format: "data: {...}\n\n"
    data
    |> String.split("\n")
    |> Enum.each(fn line ->
      case String.trim_leading(line, "data: ") do
        ^line ->
          :ok

        json_str when byte_size(json_str) > 0 ->
          case Jason.decode(json_str) do
            {:ok, %{"content" => content, "stop" => false}} ->
              callback.(%{
                type: :content,
                content: content,
                tokens: nil,
                metadata: %{}
              })

            {:ok, %{"stop" => true} = chunk} ->
              callback.(%{
                type: :content,
                content: Map.get(chunk, "content", ""),
                tokens: Map.get(chunk, "tokens_evaluated"),
                metadata: Map.get(chunk, "timings", %{})
              })

            {:error, _reason} ->
              :ok
          end

        _ ->
          :ok
      end
    end)
  end
end
