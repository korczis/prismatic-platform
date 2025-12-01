defmodule PrismaticWeb.LLM.ProviderDetector do
  @moduledoc """
  Automatic provider detection and health checking.

  Mycelized integration with local LLM providers (Ollama, LMStudio)
  and cloud providers (OpenAI, Anthropic).

  Features:
  - Auto-detection of available providers
  - Health checking with caching
  - Fallback chain support
  - Mycelium coordination integration
  """

  use GenServer

  alias PrismaticWeb.LLM.CircuitBreaker

  require Logger

  @check_interval to_timeout(second: 30)

  # ARCHER SUPREME: Provider list with environment variable support
  defp providers do
    [
      %{name: "ollama", url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"), type: :local, priority: 1},
      %{
        name: "lmstudio",
        url: System.get_env("PRISMATIC_LMSTUDIO_URL", "http://localhost:1234/v1"),
        type: :local,
        priority: 2
      },
      %{name: "openai", url: nil, type: :cloud, priority: 3},
      %{name: "anthropic", url: nil, type: :cloud, priority: 4}
    ]
  end

  # ARCHER SUPREME: Check if provider is explicitly disabled
  defp provider_disabled?(provider_name) do
    case String.upcase(provider_name) do
      "OLLAMA" -> System.get_env("PRISMATIC_DISABLE_OLLAMA") == "true"
      "LMSTUDIO" -> System.get_env("PRISMATIC_DISABLE_LMSTUDIO") == "true"
      "OPENAI" -> System.get_env("PRISMATIC_DISABLE_OPENAI") == "true"
      "ANTHROPIC" -> System.get_env("PRISMATIC_DISABLE_ANTHROPIC") == "true"
      _ -> false
    end
  end

  # ============================================================================
  # Client API
  # ============================================================================

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get list of available providers (cached, fast)
  """
  @spec available_providers() :: term()
  def available_providers do
    case GenServer.call(__MODULE__, :get_available, 1000) do
      providers when is_list(providers) -> {:ok, providers}
      _ -> {:error, :not_initialized}
    end
  rescue
    _ -> {:error, :detector_not_running}
  end

  @doc """
  Get the best available provider based on priority and health
  """
  @spec best_provider() :: term()
  def best_provider do
    case available_providers() do
      {:ok, [best | _]} -> {:ok, best}
      {:ok, []} -> {:error, :no_providers_available}
      error -> error
    end
  end

  @doc """
  Force immediate health check of all providers
  """
  @spec check_all() :: term()
  def check_all do
    GenServer.call(__MODULE__, :check_all, 10_000)
  end

  @doc """
  Check specific provider health
  """
  @spec check_provider(term()) :: term()
  def check_provider(provider_name) do
    GenServer.call(__MODULE__, {:check_provider, provider_name}, 5_000)
  end

  # ============================================================================
  # Server Implementation
  # ============================================================================

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    Logger.info("Starting LLM Provider Detector with Circuit Breaker protection")

    # Initialize circuit breakers for each provider
    circuit_breakers =
      Map.new(providers(), fn provider ->
        {provider.name, CircuitBreaker.new(name: "#{provider.name}_health")}
      end)

    # Initial check
    send(self(), :check_providers)

    # Schedule periodic checks
    Process.send_after(self(), :check_providers, @check_interval)

    {:ok, %{providers: [], last_check: nil, circuit_breakers: circuit_breakers}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:get_available, _from, state) do
    {:reply, state.providers, state}
  end

  @impl true
  def handle_call(:check_all, _from, state) do
    available = check_providers()
    new_state = %{state | providers: available, last_check: DateTime.truncate(DateTime.utc_now(), :second)}
    {:reply, {:ok, available}, new_state}
  end

  @impl true
  def handle_call({:check_provider, name}, _from, state) do
    provider_config = Enum.find(providers(), fn p -> p.name == name end)

    result =
      if provider_config do
        check_single_provider(provider_config)
      else
        {:error, :unknown_provider}
      end

    {:reply, result, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:check_providers, state) do
    {available, updated_breakers} = check_providers_with_circuit_breakers(state.circuit_breakers)

    # Log changes
    if available != state.providers do
      Logger.info("Provider availability changed",
        available: Enum.map(available, & &1.name),
        count: length(available)
      )
    end

    # Schedule next check
    Process.send_after(self(), :check_providers, @check_interval)

    {:noreply,
     %{
       state
       | providers: available,
         last_check: DateTime.truncate(DateTime.utc_now(), :second),
         circuit_breakers: updated_breakers
     }}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp check_providers_with_circuit_breakers(circuit_breakers) do
    results =
      Enum.map(providers(), fn provider ->
        breaker = Map.get(circuit_breakers, provider.name)

        # ARCHER SUPREME: Check if provider is explicitly disabled
        cond do
          provider_disabled?(provider.name) ->
            Logger.info(
              "Provider #{provider.name} explicitly disabled via PRISMATIC_DISABLE_#{String.upcase(provider.name)}"
            )

            {:disabled, provider.name, breaker}

          CircuitBreaker.should_check?(breaker) ->
            # Perform health check
            case check_single_provider(provider) do
              {:ok, provider_data} ->
                # Record success and get updated circuit breaker
                new_breaker = CircuitBreaker.record_success(breaker)
                {:ok, provider_data, provider.name, new_breaker}

              {:error, reason} ->
                # Record failure and get updated circuit breaker
                Logger.debug("Provider #{provider.name} health check failed: #{inspect(reason)}")
                new_breaker = CircuitBreaker.record_failure(breaker)
                {:error, provider.name, new_breaker}
            end

          true ->
            # Circuit breaker says skip this check
            Logger.debug("Circuit breaker for #{provider.name} not allowing check yet")
            {:skipped, provider.name, breaker}
        end
      end)

    # Split successful checks from failed/skipped
    {successful, failed_or_skipped} =
      Enum.split_with(results, fn
        {:ok, _, _, _} -> true
        _ -> false
      end)

    # Extract successful providers
    available_providers =
      successful
      |> Enum.map(fn {:ok, provider, _, _} -> provider end)
      |> Enum.sort_by(& &1.priority)

    # Collect all updated circuit breakers (from successes, failures, and disabled)
    all_breaker_updates =
      Map.new(
        Enum.map(successful, fn {:ok, _, name, breaker} -> {name, breaker} end) ++
          Enum.map(failed_or_skipped, fn
            {:error, name, breaker} -> {name, breaker}
            {:skipped, name, breaker} -> {name, breaker}
            {:disabled, name, breaker} -> {name, breaker}
          end)
      )

    {available_providers, all_breaker_updates}
  end

  defp check_providers do
    providers()
    |> Task.async_stream(&check_single_provider/1,
      timeout: 3_000,
      max_concurrency: 4,
      on_timeout: :kill_task
    )
    |> Enum.filter(fn
      {:ok, {:ok, _provider}} -> true
      _ -> false
    end)
    |> Enum.map(fn {:ok, {:ok, provider}} -> provider end)
    |> Enum.sort_by(& &1.priority)
  end

  defp check_single_provider(%{name: "ollama"} = config) do
    url = config.url <> "/api/tags"

    case http_get(url, 2_000) do
      {:ok, _body} ->
        {:ok,
         Map.merge(config, %{
           status: :healthy,
           checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
           models: get_ollama_models()
         })}

      {:error, reason} ->
        Logger.debug("Ollama not available: #{inspect(reason)}")
        {:error, :unavailable}
    end
  end

  defp check_single_provider(%{name: "lmstudio"} = config) do
    url = config.url <> "/models"

    case http_get(url, 2_000) do
      {:ok, _body} ->
        {:ok,
         Map.merge(config, %{
           status: :healthy,
           checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
           models: get_lmstudio_models()
         })}

      {:error, reason} ->
        Logger.debug("LM Studio not available: #{inspect(reason)}")
        {:error, :unavailable}
    end
  end

  defp check_single_provider(%{name: "openai"} = config) do
    if System.get_env("OPENAI_API_KEY") do
      {:ok,
       Map.merge(config, %{
         status: :healthy,
         checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
         has_api_key: true
       })}
    else
      Logger.debug("OpenAI API key not configured")
      {:error, :no_api_key}
    end
  end

  defp check_single_provider(%{name: "anthropic"} = config) do
    if System.get_env("ANTHROPIC_API_KEY") do
      {:ok,
       Map.merge(config, %{
         status: :healthy,
         checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
         has_api_key: true
       })}
    else
      Logger.debug("Anthropic API key not configured")
      {:error, :no_api_key}
    end
  end

  defp http_get(url, timeout) do
    case :get |> Finch.build(url) |> Finch.request(PrismaticWeb.Finch, receive_timeout: timeout) do
      {:ok, %{status: 200, body: body}} -> {:ok, body}
      {:ok, %{status: status}} -> {:error, {:http_error, status}}
      {:error, reason} -> {:error, reason}
    end
  rescue
    _ -> {:error, :connection_failed}
  end

  defp get_ollama_models do
    case http_get("http://localhost:11434/api/tags", 2_000) do
      {:ok, body} ->
        case Jason.decode(body) do
          {:ok, %{"models" => models}} ->
            Enum.map(models, fn m -> m["name"] end)

          _ ->
            []
        end

      _ ->
        []
    end
  end

  defp get_lmstudio_models do
    case http_get("http://localhost:1234/v1/models", 2_000) do
      {:ok, body} ->
        case Jason.decode(body) do
          {:ok, %{"data" => models}} ->
            Enum.map(models, fn m -> m["id"] end)

          _ ->
            []
        end

      _ ->
        []
    end
  end
end
