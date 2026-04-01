defmodule Prismatic.LLM.Health do
  @moduledoc """
  Unified health check aggregator for all LLM providers.

  Probes each registered provider's health endpoint and caches the
  results with a configurable TTL. Used by the router to avoid
  dispatching to unhealthy providers.

  ## Examples

      iex> Prismatic.LLM.Health.check_all()
      %{
        ollama: %{status: :healthy, latency_ms: 12, version: "0.3.12"},
        anthropic: %{status: :healthy, latency_ms: 245},
        llm_cpp: %{status: :unhealthy, error: :connection_refused}
      }

      iex> Prismatic.LLM.Health.healthy_providers()
      [:ollama, :anthropic]
  """

  alias Prismatic.LLM.{Config, Telemetry}

  @cache_ttl_ms 5_000

  @provider_modules %{
    ollama: Prismatic.LLM.Adapters.OllamaAdapter,
    llm_cpp: Prismatic.LLM.Adapters.LlmCppAdapter,
    lm_studio: Prismatic.LLM.Adapters.LMStudioAdapter,
    anthropic: Prismatic.LLM.Adapters.ClaudeAdapter,
    openai: Prismatic.LLM.Adapters.OpenAIAdapter
  }

  @doc "Check health of a single provider."
  @spec check(atom()) :: {:ok, map()} | {:error, term()}
  def check(provider_id) do
    case get_cached(provider_id) do
      {:ok, cached} ->
        {:ok, cached}

      :miss ->
        result = do_check(provider_id)
        cache_result(provider_id, result)
        result
    end
  end

  @doc "Check health of all configured providers."
  @spec check_all() :: %{atom() => map()}
  def check_all do
    config = Config.load()

    config
    |> Config.effective_priorities()
    |> Task.async_stream(
      fn provider_id ->
        {provider_id, do_check(provider_id)}
      end,
      timeout: 10_000,
      on_timeout: :kill_task,
      max_concurrency: 5
    )
    |> Enum.reduce(%{}, fn
      {:ok, {provider_id, {:ok, status}}}, acc ->
        Map.put(acc, provider_id, status)

      {:ok, {provider_id, {:error, reason}}}, acc ->
        Map.put(acc, provider_id, %{status: :unhealthy, error: reason})

      {:exit, _reason}, acc ->
        acc
    end)
  end

  @doc "Return list of currently healthy provider IDs."
  @spec healthy_providers() :: [atom()]
  def healthy_providers do
    check_all()
    |> Enum.filter(fn {_id, status} -> status[:status] == :healthy end)
    |> Enum.map(fn {id, _} -> id end)
  end

  @doc "Check if a specific provider is healthy."
  @spec healthy?(atom()) :: boolean()
  def healthy?(provider_id) do
    case check(provider_id) do
      {:ok, %{status: :healthy}} -> true
      _ -> false
    end
  end

  @doc "Get the provider module for a given provider ID."
  @spec provider_module(atom()) :: {:ok, module()} | {:error, :unknown_provider}
  def provider_module(provider_id) do
    case Map.get(@provider_modules, provider_id) do
      nil -> {:error, :unknown_provider}
      mod -> {:ok, mod}
    end
  end

  @doc "List all registered provider IDs."
  @spec registered_providers() :: [atom()]
  def registered_providers, do: Map.keys(@provider_modules)

  # --- Internal ---

  defp do_check(provider_id) do
    start = System.monotonic_time(:millisecond)

    result =
      case Map.get(@provider_modules, provider_id) do
        nil ->
          {:error, :unknown_provider}

        module ->
          if Code.ensure_loaded?(module) and function_exported?(module, :health_check, 0) do
            try do
              module.health_check()
            rescue
              e -> {:error, Exception.message(e)}
            end
          else
            {:error, :module_not_available}
          end
      end

    latency = System.monotonic_time(:millisecond) - start

    status =
      case result do
        {:ok, info} when is_map(info) -> info
        :ok -> %{status: :healthy}
        {:error, reason} -> %{status: :unhealthy, error: reason}
      end

    status = Map.put_new(status, :latency_ms, latency)

    Telemetry.emit_health_check(provider_id, status[:status] || :unknown, latency)

    {:ok, status}
  end

  # Simple ETS-free process dictionary cache for health results.
  # In production, this would use the existing ETS infrastructure.
  defp get_cached(provider_id) do
    case Process.get({:llm_health_cache, provider_id}) do
      {result, ts} when is_integer(ts) ->
        if System.monotonic_time(:millisecond) - ts < @cache_ttl_ms do
          {:ok, result}
        else
          :miss
        end

      _ ->
        :miss
    end
  end

  defp cache_result(provider_id, {:ok, result}) do
    Process.put({:llm_health_cache, provider_id}, {result, System.monotonic_time(:millisecond)})
  end

  defp cache_result(_, _), do: :ok
end
