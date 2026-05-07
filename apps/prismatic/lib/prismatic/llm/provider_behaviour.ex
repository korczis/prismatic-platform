defmodule Prismatic.LLM.ProviderBehaviour do
  @moduledoc """
  Canonical behaviour for LLM provider adapters.

  Every LLM provider adapter must implement this behaviour. The router,
  telemetry, and health systems interact exclusively through this contract,
  ensuring provider-agnostic execution.

  This unifies the fragmented behaviours previously defined in:
  - `Prismatic.LLM.Behaviour` (chat/stream/embed/count_tokens/list_models/health_check)
  - `PrismaticWeb.LLM.Client.Behaviour` (init/models/health/stream/complete)
  - `PrismaticOllama.HttpClient` (post/get)

  ## Implementing a Provider

      defmodule MyProvider do
        @behaviour Prismatic.LLM.ProviderBehaviour

        @impl true
        def name, do: :my_provider

        @impl true
        def capabilities do
          %Prismatic.LLM.Capabilities.Set{
            provider: :my_provider,
            capabilities: MapSet.new([:chat_completion, :streaming])
          }
        end

        @impl true
        def chat(request), do: ...

        # ... remaining callbacks
      end
  """

  alias Prismatic.LLM.{Capabilities, Request, Response}

  @doc "Unique provider identifier atom."
  @callback name() :: atom()

  @doc "Declare the provider's capabilities."
  @callback capabilities() :: Capabilities.Set.t()

  @doc "Execute a chat completion request."
  @callback chat(Request.t()) :: {:ok, Response.t()} | {:error, Response.t()}

  @doc "Execute a streaming chat completion request. Returns a stream of chunks."
  @callback stream(Request.t()) :: {:ok, Enumerable.t()} | {:error, Response.t()}

  @doc "Generate vector embeddings."
  @callback embed(Request.t()) :: {:ok, Response.t()} | {:error, Response.t()}

  @doc "List available models."
  @callback list_models() :: {:ok, [map()]} | {:error, term()}

  @doc "Check provider health. Must be lightweight (no inference calls)."
  @callback health_check() :: {:ok, health_status()} | {:error, term()}

  @doc "Provider-specific configuration validation."
  @callback validate_config() :: :ok | {:error, [String.t()]}

  @type health_status :: %{
          status: :healthy | :degraded | :unhealthy,
          latency_ms: non_neg_integer() | nil,
          version: String.t() | nil,
          models_count: non_neg_integer() | nil,
          details: map()
        }

  @optional_callbacks [embed: 1, list_models: 0, validate_config: 0]

  @doc """
  Execute a request through the given provider module, wrapping it
  with telemetry and error normalization.

  This is the primary entry point used by the router.
  """
  @spec execute(module(), Request.t()) :: {:ok, Response.t()} | {:error, Response.t()}
  def execute(provider_module, %Request{} = request) do
    start_time = System.monotonic_time(:millisecond)
    provider_name = provider_module.name()

    emit_start(provider_name, request)

    result =
      case request.type do
        :chat -> provider_module.chat(request)
        :stream -> provider_module.stream(request)
        :embed -> call_embed(provider_module, request)
        type -> {:error, Response.error(:invalid_request, "Unsupported request type: #{type}")}
      end

    latency_ms = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, %Response{} = resp} ->
        resp = %{resp | latency_ms: latency_ms, provider: provider_name}
        emit_success(provider_name, request, resp, latency_ms)
        {:ok, resp}

      {:error, %Response{} = resp} ->
        resp = %{resp | latency_ms: latency_ms, provider: provider_name}
        emit_error(provider_name, request, resp, latency_ms)
        {:error, resp}

      other ->
        resp = Response.error(:provider_error, "Unexpected provider return: #{inspect(other)}")
        resp = %{resp | latency_ms: latency_ms, provider: provider_name}
        emit_error(provider_name, request, resp, latency_ms)
        {:error, resp}
    end
  end

  defp call_embed(module, request) do
    if function_exported?(module, :embed, 1) do
      module.embed(request)
    else
      {:error, Response.error(:unsupported_capability, "Provider does not support embeddings")}
    end
  end

  defp emit_start(provider, request) do
    :telemetry.execute(
      [:prismatic, :llm, :provider, :start],
      %{system_time: System.system_time(:millisecond)},
      %{provider: provider, request_id: request.id, type: request.type, model: request.model}
    )
  end

  defp emit_success(provider, request, response, latency_ms) do
    tokens =
      case response.usage do
        %{total_tokens: t} when is_integer(t) -> t
        _ -> 0
      end

    :telemetry.execute(
      [:prismatic, :llm, :provider, :stop],
      %{duration_ms: latency_ms, tokens: tokens},
      %{
        provider: provider,
        request_id: request.id,
        type: request.type,
        model: response.model,
        status: :ok
      }
    )
  end

  defp emit_error(provider, request, response, latency_ms) do
    error_code = if response.error, do: response.error.code, else: :unknown

    :telemetry.execute(
      [:prismatic, :llm, :provider, :stop],
      %{duration_ms: latency_ms, tokens: 0},
      %{
        provider: provider,
        request_id: request.id,
        type: request.type,
        model: request.model,
        status: :error,
        error_code: error_code
      }
    )
  end
end
