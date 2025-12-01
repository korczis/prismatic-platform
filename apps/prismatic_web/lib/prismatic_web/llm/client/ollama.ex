defmodule PrismaticWeb.LLM.Client.Ollama do
  @moduledoc """
  Ollama LLM runtime adapter with production-ready HTTP client.

  Provides integration with Ollama local LLM runtime via Req HTTP client.

  ## Configuration

  Default endpoint: `http://localhost:11434`

  ## Features

  - HTTP client with `/api/tags` for model listing
  - Health check via `/api/version`
  - Streaming inference via `/api/generate`
  - Non-streaming completion via `/api/generate`
  - Connection pooling and retry logic
  - Comprehensive error normalization

  ## References

  - Ollama API: https://github.com/ollama/ollama/blob/main/docs/api.md
  """

  @behaviour PrismaticWeb.LLM.Client.Behaviour

  alias PrismaticWeb.LLM.Gateway.Errors

  require Logger

  @connection_timeout 5_000
  @receive_timeout 60_000

  @impl true
  @spec init(keyword()) :: {:ok, map()} | {:error, term()}
  def init(opts) do
    endpoint = Keyword.get(opts, :endpoint, "http://localhost:11434")
    timeout = Keyword.get(opts, :timeout, @receive_timeout)

    state = %{
      endpoint: endpoint,
      timeout: timeout,
      initialized_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      req_client: build_req_client(endpoint, timeout)
    }

    Logger.info("[LLM.Ollama] Initialized with endpoint: #{endpoint}")

    :telemetry.execute(
      [:prismatic_web, :llm, :client, :init],
      %{count: 1},
      %{adapter: :ollama, endpoint: endpoint}
    )

    {:ok, state}
  end

  @impl true
  @spec models(map()) :: {:ok, [map()]} | {:error, term()}
  def models(state) do
    start_time = System.monotonic_time(:millisecond)

    case Req.get(state.req_client, url: "/api/tags") do
      {:ok, %{status: 200, body: %{"models" => models}}} ->
        parsed_models = Enum.map(models, &parse_model/1)
        latency = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :llm, :client, :models],
          %{count: length(parsed_models), latency_ms: latency},
          %{adapter: :ollama, endpoint: state.endpoint}
        )

        {:ok, parsed_models}

      {:ok, %{status: status, body: body}} ->
        error =
          Errors.create_error(:runtime_unavailable,
            runtime: :ollama,
            endpoint: state.endpoint,
            status: status,
            body: body
          )

        Logger.warning("[LLM.Ollama] Failed to fetch models: #{error.message}")
        {:error, error}

      {:error, %{reason: :econnrefused}} ->
        error =
          Errors.create_error(:connection_refused,
            runtime: :ollama,
            endpoint: state.endpoint
          )

        Logger.warning("[LLM.Ollama] Connection refused: #{error.message}")
        {:error, error}

      {:error, %{reason: :timeout}} ->
        error =
          Errors.create_error(:connection_timeout,
            runtime: :ollama,
            endpoint: state.endpoint,
            timeout_ms: @connection_timeout
          )

        Logger.warning("[LLM.Ollama] Connection timeout: #{error.message}")
        {:error, error}

      {:error, reason} ->
        error =
          Errors.create_error(:runtime_unavailable,
            runtime: :ollama,
            endpoint: state.endpoint,
            reason: reason
          )

        Logger.error("[LLM.Ollama] Unexpected error: #{inspect(reason)}")
        {:error, error}
    end
  end

  @impl true
  @spec health(map()) :: map()
  def health(state) do
    start_time = System.monotonic_time(:millisecond)

    case Req.get(state.req_client, url: "/api/version") do
      {:ok, %{status: 200, body: %{"version" => version}}} ->
        latency = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_web, :llm, :client, :health],
          %{latency_ms: latency, status: :healthy},
          %{adapter: :ollama, endpoint: state.endpoint}
        )

        %{
          status: :healthy,
          version: version,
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
      prompt: request.prompt,
      stream: true,
      options: build_options(request)
    }

    # Spawn async process to handle streaming
    task =
      Task.async(fn ->
        case Req.post(state.req_client,
               url: "/api/generate",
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
                runtime: :ollama,
                reason: reason,
                stream_ref: stream_ref
              )

            callback.(%{type: :error, content: error.message, metadata: %{error: error}})
        end
      end)

    :telemetry.execute(
      [:prismatic_web, :llm, :client, :stream_start],
      %{count: 1},
      %{adapter: :ollama, model: request.model, stream_ref: stream_ref}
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
      prompt: request.prompt,
      stream: false,
      options: build_options(request)
    }

    case Req.post(state.req_client, url: "/api/generate", json: payload) do
      {:ok, %{status: 200, body: body}} ->
        latency = System.monotonic_time(:millisecond) - start_time

        response = %{
          content: Map.get(body, "response", ""),
          model: Map.get(body, "model", request.model),
          tokens: Map.get(body, "eval_count"),
          metadata: %{
            duration_ms: latency,
            prompt_tokens: Map.get(body, "prompt_eval_count"),
            total_duration_ns: Map.get(body, "total_duration")
          }
        }

        :telemetry.execute(
          [:prismatic_web, :llm, :client, :complete],
          %{latency_ms: latency, tokens: response.tokens || 0},
          %{adapter: :ollama, model: request.model}
        )

        {:ok, response}

      {:ok, %{status: 404}} ->
        error =
          Errors.create_error(:invalid_model,
            runtime: :ollama,
            model: request.model,
            endpoint: state.endpoint
          )

        {:error, error}

      {:ok, %{status: status, body: body}} ->
        error =
          Errors.create_error(:invalid_request,
            runtime: :ollama,
            status: status,
            reason: inspect(body)
          )

        {:error, error}

      {:error, %{reason: :econnrefused}} ->
        error =
          Errors.create_error(:connection_refused,
            runtime: :ollama,
            endpoint: state.endpoint
          )

        {:error, error}

      {:error, %{reason: :timeout}} ->
        error =
          Errors.create_error(:request_timeout,
            runtime: :ollama,
            endpoint: state.endpoint,
            timeout_ms: state.timeout
          )

        {:error, error}

      {:error, reason} ->
        error =
          Errors.create_error(:runtime_unavailable,
            runtime: :ollama,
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

  defp parse_model(%{"name" => name} = model) do
    %{
      id: name,
      name: Map.get(model, "name", name),
      size: Map.get(model, "size"),
      modified_at: parse_modified_at(Map.get(model, "modified_at")),
      details: Map.get(model, "details", %{})
    }
  end

  defp parse_modified_at(nil), do: nil

  defp parse_modified_at(datetime_str) when is_binary(datetime_str) do
    case DateTime.from_iso8601(datetime_str) do
      {:ok, dt, _offset} -> dt
      _ -> nil
    end
  end

  defp build_options(request) do
    %{}
    |> maybe_put(:temperature, Map.get(request, :temperature))
    |> maybe_put(:num_predict, Map.get(request, :max_tokens))
    |> Map.merge(Map.get(request, :options) || %{})
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp handle_stream_chunk(data, callback) do
    case Jason.decode(data) do
      {:ok, %{"response" => content, "done" => false}} ->
        callback.(%{
          type: :content,
          content: content,
          tokens: nil,
          metadata: %{}
        })

      {:ok, %{"done" => true} = chunk} ->
        callback.(%{
          type: :content,
          content: Map.get(chunk, "response", ""),
          tokens: Map.get(chunk, "eval_count"),
          metadata: %{
            prompt_tokens: Map.get(chunk, "prompt_eval_count"),
            total_duration_ns: Map.get(chunk, "total_duration")
          }
        })

      {:error, _reason} ->
        # Skip malformed chunks
        :ok
    end
  end
end
