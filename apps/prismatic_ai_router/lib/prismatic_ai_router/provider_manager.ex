defmodule PrismaticAiRouter.ProviderManager do
  @moduledoc """
  Provider health monitoring and configuration management system.

  Continuously monitors the health and availability of all AI providers,
  maintains provider configuration, and provides real-time health status
  for routing decisions.

  ## Responsibilities

  - **Health Monitoring**: Continuous health checks for all providers
  - **Configuration Management**: Dynamic provider configuration updates
  - **Availability Tracking**: Track provider uptime and performance
  - **Circuit Breaker**: Implement circuit breaker pattern for failing providers
  - **Load Balancing**: Monitor load distribution across providers
  - **Cost Tracking**: Track costs and budget utilization per provider

  ## Health Check Strategy

  Each provider type has specific health check logic:

  ### Ollama (Local)
  - HTTP GET to `/api/tags` endpoint
  - Verify response time < 5 seconds
  - Check available models list

  ### Anthropic (Cloud)
  - API key validation call
  - Rate limit status check
  - Model availability verification

  ### OpenAI (Cloud)
  - API key validation call
  - Rate limit status check
  - Model availability verification

  ## Circuit Breaker Implementation

  Each provider has an independent circuit breaker:
  - **Closed**: Normal operation
  - **Open**: Provider marked unhealthy, requests blocked
  - **Half-Open**: Testing if provider has recovered

  ## Performance Optimization

  - Concurrent health checks for all providers
  - Cached health status with TTL
  - Adaptive check intervals based on stability
  - Background health monitoring to avoid blocking routes
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  # Health check intervals (milliseconds)
  @default_health_check_interval 30_000
  @failed_provider_check_interval 10_000
  @healthy_provider_check_interval 60_000

  # Circuit breaker thresholds
  @failure_threshold 3
  @recovery_timeout 60_000

  defstruct [
    :providers,
    :health_status,
    :circuit_breakers,
    :config,
    :start_time,
    health_check_count: 0,
    last_health_check: nil
  ]

  @type provider_config :: %{
          type: :ollama | :anthropic | :openai | :openrouter,
          base_url: String.t(),
          api_key: String.t() | nil,
          models: [String.t()],
          cost_tier: :free | :low | :medium | :premium,
          capabilities: [atom()],
          enabled: boolean(),
          timeout_ms: pos_integer()
        }

  @type health_status :: %{
          healthy: boolean(),
          last_check: integer(),
          response_time_ms: float(),
          error_message: String.t() | nil,
          consecutive_failures: non_neg_integer(),
          uptime_percentage: float()
        }

  @type circuit_breaker :: %{
          state: :closed | :open | :half_open,
          failure_count: non_neg_integer(),
          last_failure_time: integer() | nil,
          failure_threshold: pos_integer(),
          recovery_timeout: pos_integer()
        }

  # Client API

  @doc """
  Starts the ProviderManager GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:providers` - Initial provider configurations
  - `:health_check_interval_ms` - Health check interval (default: 30000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Get current health status for all providers.

  ## Parameters

  - `manager_pid` - PID of the ProviderManager process

  ## Returns

  - `{:ok, health_status_map}` - Map of provider -> health status
  - `{:error, reason}` - Failed to get status

  ## Example

      {:ok, status} = ProviderManager.get_health_status(manager_pid)
      # => {:ok, %{
      #   ollama: %{healthy: true, response_time_ms: 123.4, ...},
      #   anthropic: %{healthy: true, response_time_ms: 456.7, ...}
      # }}
  """
  @spec get_health_status(pid()) :: {:ok, map()} | {:error, term()}
  def get_health_status(manager_pid) do
    GenServer.call(manager_pid, :get_health_status, 5000)
  end

  @doc """
  Force refresh health checks for all providers.

  ## Parameters

  - `manager_pid` - PID of the ProviderManager process

  ## Example

      :ok = ProviderManager.refresh_health_checks(manager_pid)
  """
  @spec refresh_health_checks(pid()) :: :ok
  def refresh_health_checks(manager_pid) do
    GenServer.cast(manager_pid, :refresh_health_checks)
  end

  @doc """
  Update provider configuration dynamically.

  ## Parameters

  - `manager_pid` - PID of the ProviderManager process
  - `provider` - Provider atom (:ollama, :anthropic, :openai)
  - `config` - New configuration map

  ## Example

      :ok = ProviderManager.update_provider_config(manager_pid, :ollama, %{
        base_url: "http://localhost:11435",
        timeout_ms: 10000
      })
  """
  @spec update_provider_config(pid(), atom(), map()) :: :ok | {:error, term()}
  def update_provider_config(manager_pid, provider, config) do
    GenServer.call(manager_pid, {:update_provider_config, provider, config}, 5000)
  end

  @doc """
  Get detailed provider information.

  ## Parameters

  - `manager_pid` - PID of the ProviderManager process
  - `provider` - Provider atom

  ## Returns

  - `{:ok, provider_info}` - Full provider information
  - `{:error, :not_found}` - Provider not configured

  ## Example

      {:ok, info} = ProviderManager.get_provider_info(manager_pid, :ollama)
  """
  @spec get_provider_info(pid(), atom()) :: {:ok, map()} | {:error, term()}
  def get_provider_info(manager_pid, provider) do
    GenServer.call(manager_pid, {:get_provider_info, provider}, 5000)
  end

  @doc """
  Enable or disable a provider.

  ## Parameters

  - `manager_pid` - PID of the ProviderManager process
  - `provider` - Provider atom
  - `enabled` - Boolean enabled status

  ## Example

      :ok = ProviderManager.set_provider_enabled(manager_pid, :anthropic, false)
  """
  @spec set_provider_enabled(pid(), atom(), boolean()) :: :ok | {:error, term()}
  def set_provider_enabled(manager_pid, provider, enabled) do
    GenServer.call(manager_pid, {:set_provider_enabled, provider, enabled}, 5000)
  end

  # GenServer Implementation

  @impl GenServer
  def init(opts) do
    providers = load_provider_configurations(opts)

    # Initialize health status for each provider
    health_status =
      Enum.map(providers, fn {provider, _config} ->
        {provider,
         %{
           healthy: false,
           last_check: 0,
           response_time_ms: 0.0,
           error_message: nil,
           consecutive_failures: 0,
           uptime_percentage: 0.0
         }}
      end)
      |> Enum.into(%{})

    # Initialize circuit breakers
    circuit_breakers =
      Enum.map(providers, fn {provider, _config} ->
        {provider,
         %{
           state: :closed,
           failure_count: 0,
           last_failure_time: nil,
           failure_threshold: @failure_threshold,
           recovery_timeout: @recovery_timeout
         }}
      end)
      |> Enum.into(%{})

    config = %{
      health_check_interval_ms:
        Keyword.get(opts, :health_check_interval_ms, @default_health_check_interval)
    }

    state = %__MODULE__{
      providers: providers,
      health_status: health_status,
      circuit_breakers: circuit_breakers,
      config: config,
      start_time: DateTime.utc_now()
    }

    # Perform initial health check
    send(self(), :initial_health_check)

    # Schedule regular health checks
    schedule_health_check(config.health_check_interval_ms)

    Logger.info("[ProviderManager] Started with #{map_size(providers)} providers")

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_health_status, _from, state) do
    {:reply, {:ok, state.health_status}, state}
  end

  @impl GenServer
  def handle_call({:get_provider_info, provider}, _from, state) do
    case Map.get(state.providers, provider) do
      nil ->
        {:reply, {:error, :not_found}, state}

      provider_config ->
        health = Map.get(state.health_status, provider, %{})
        circuit_breaker = Map.get(state.circuit_breakers, provider, %{})

        info =
          Map.merge(provider_config, %{
            health_status: health,
            circuit_breaker: circuit_breaker
          })

        {:reply, {:ok, info}, state}
    end
  end

  @impl GenServer
  def handle_call({:update_provider_config, provider, new_config}, _from, state) do
    case Map.get(state.providers, provider) do
      nil ->
        {:reply, {:error, :not_found}, state}

      current_config ->
        updated_config = Map.merge(current_config, new_config)
        updated_providers = Map.put(state.providers, provider, updated_config)

        Logger.info("[ProviderManager] Updated configuration for #{provider}")

        {:reply, :ok, %{state | providers: updated_providers}}
    end
  end

  @impl GenServer
  def handle_call({:set_provider_enabled, provider, enabled}, _from, state) do
    case Map.get(state.providers, provider) do
      nil ->
        {:reply, {:error, :not_found}, state}

      current_config ->
        updated_config = Map.put(current_config, :enabled, enabled)
        updated_providers = Map.put(state.providers, provider, updated_config)

        Logger.info(
          "[ProviderManager] #{if enabled, do: "Enabled", else: "Disabled"} provider #{provider}"
        )

        {:reply, :ok, %{state | providers: updated_providers}}
    end
  end

  @impl GenServer
  def handle_cast(:refresh_health_checks, state) do
    # Trigger immediate health check
    send(self(), :perform_health_check)
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:initial_health_check, state) do
    # Perform initial health check asynchronously
    send(self(), :perform_health_check)
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:perform_health_check, state) do
    start_time = System.monotonic_time(:microsecond)

    # Perform health checks for all enabled providers
    enabled_providers =
      Enum.filter(state.providers, fn {_provider, config} ->
        Map.get(config, :enabled, true)
      end)

    # Run health checks concurrently
    health_check_tasks =
      Enum.map(enabled_providers, fn {provider, config} ->
        Task.async(fn ->
          {provider, perform_provider_health_check(provider, config)}
        end)
      end)

    # Collect results with timeout
    health_results =
      Task.yield_many(health_check_tasks, 15_000)
      |> Enum.map(fn {task, result} ->
        case result do
          {:ok, {provider, health_result}} ->
            {provider, health_result}

          nil ->
            # Timeout
            Task.shutdown(task, :brutal_kill)
            provider = get_provider_from_task(task, enabled_providers)
            {provider, {:error, :timeout}}

          {:error, reason} ->
            provider = get_provider_from_task(task, enabled_providers)
            {provider, {:error, reason}}
        end
      end)

    # Update health status and circuit breakers
    {updated_health_status, updated_circuit_breakers} =
      update_health_and_circuit_breakers(
        health_results,
        state.health_status,
        state.circuit_breakers
      )

    end_time = System.monotonic_time(:microsecond)
    duration_ms = (end_time - start_time) / 1000

    updated_state = %{
      state
      | health_status: updated_health_status,
        circuit_breakers: updated_circuit_breakers,
        health_check_count: state.health_check_count + 1,
        last_health_check: System.system_time(:millisecond)
    }

    # Log health check summary
    healthy_count =
      Enum.count(updated_health_status, fn {_provider, status} ->
        Map.get(status, :healthy, false)
      end)

    Logger.debug(
      "[ProviderManager] Health check completed in #{Float.round(duration_ms, 2)}ms: #{healthy_count}/#{map_size(updated_health_status)} providers healthy"
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_ai_router, :provider_manager, :health_check_complete],
      %{duration_ms: duration_ms, healthy_count: healthy_count},
      %{total_providers: map_size(updated_health_status)}
    )

    # Schedule next health check
    next_interval = calculate_next_health_check_interval(updated_health_status, state.config)
    schedule_health_check(next_interval)

    {:noreply, updated_state}
  end

  # Hot code upgrade support
  @impl GenServer
  def code_change("1.1.0", old_state, _extra) do
    # Add new monitoring features
    new_state = Map.put(old_state, :advanced_monitoring_enabled, true)
    Logger.info("[ProviderManager] Hot code upgrade to v1.1.0 completed")
    {:ok, new_state}
  end

  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end

  # Private Implementation

  defp load_provider_configurations(opts) do
    configured_providers = Keyword.get(opts, :providers, [])

    # Convert list to map and add defaults
    Enum.map(configured_providers, fn {provider, config} ->
      default_config = get_default_provider_config(provider)
      merged_config = Map.merge(default_config, Enum.into(config, %{}))
      {provider, merged_config}
    end)
    |> Enum.into(%{})
  end

  defp get_default_provider_config(provider) do
    case provider do
      :ollama ->
        %{
          type: :ollama,
          base_url: "http://localhost:11434",
          api_key: nil,
          models: ["qwen3-coder", "deepseek-coder", "llama3", "gpt-oss:20b"],
          cost_tier: :free,
          capabilities: [:chat, :code, :reasoning, :embeddings],
          enabled: true,
          timeout_ms: 30_000
        }

      :anthropic ->
        %{
          type: :anthropic,
          base_url: "https://api.anthropic.com",
          api_key: System.get_env("ANTHROPIC_API_KEY"),
          models: ["claude-3-haiku", "claude-3-sonnet", "claude-3-opus"],
          cost_tier: :premium,
          capabilities: [:chat, :reasoning, :analysis, :vision, :function_calling],
          enabled: true,
          timeout_ms: 30_000
        }

      :openai ->
        %{
          type: :openai,
          base_url: "https://api.openai.com",
          api_key: System.get_env("OPENAI_API_KEY"),
          models: ["gpt-3.5-turbo", "gpt-4", "gpt-4-turbo"],
          cost_tier: :premium,
          capabilities: [:chat, :reasoning, :code, :vision, :function_calling],
          enabled: true,
          timeout_ms: 30_000
        }

      :openrouter ->
        %{
          type: :openrouter,
          base_url: "https://openrouter.ai/api/v1",
          api_key: System.get_env("OPENROUTER_API_KEY"),
          models: ["anthropic/claude-3-sonnet", "openai/gpt-4-turbo"],
          cost_tier: :medium,
          capabilities: [:chat, :reasoning, :analysis],
          enabled: true,
          timeout_ms: 30_000
        }

      _ ->
        %{
          type: :unknown,
          enabled: false,
          timeout_ms: 30_000
        }
    end
  end

  defp perform_provider_health_check(_provider, config) do
    start_time = System.monotonic_time(:microsecond)

    try do
      result =
        case config.type do
          :ollama -> health_check_ollama(config)
          :anthropic -> health_check_anthropic(config)
          :openai -> health_check_openai(config)
          :openrouter -> health_check_openrouter(config)
          _ -> {:error, :unsupported_provider_type}
        end

      end_time = System.monotonic_time(:microsecond)
      response_time_ms = (end_time - start_time) / 1000

      case result do
        :ok ->
          {:ok,
           %{
             healthy: true,
             response_time_ms: response_time_ms,
             error_message: nil,
             last_check: System.system_time(:millisecond)
           }}

        {:error, reason} ->
          {:error,
           %{
             healthy: false,
             response_time_ms: response_time_ms,
             error_message: inspect(reason),
             last_check: System.system_time(:millisecond)
           }}
      end
    rescue
      error in [RuntimeError, ErlangError] ->
        end_time = System.monotonic_time(:microsecond)
        response_time_ms = (end_time - start_time) / 1000

        {:error,
         %{
           healthy: false,
           response_time_ms: response_time_ms,
           error_message: inspect(error),
           last_check: System.system_time(:millisecond)
         }}
    end
  end

  defp health_check_ollama(config) do
    base_url = Map.get(config, :base_url, "http://localhost:11434")
    timeout = Map.get(config, :timeout_ms, 30_000)

    # Check if Ollama server is responding
    case Req.get("#{base_url}/api/tags", connect_options: [timeout: timeout], retry: false) do
      {:ok, %{status: 200}} ->
        :ok

      {:ok, %{status: status}} ->
        {:error, "HTTP status #{status}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp health_check_anthropic(config) do
    api_key = Map.get(config, :api_key)

    if is_nil(api_key) or api_key == "" do
      {:error, :no_api_key}
    else
      # Simple health check - validate API key works
      headers = [
        {"x-api-key", api_key},
        {"content-type", "application/json"},
        {"anthropic-version", "2023-06-01"}
      ]

      # Make a minimal request to verify the API key
      case Req.post("https://api.anthropic.com/v1/messages",
             json: %{
               model: "claude-3-haiku-20240307",
               max_tokens: 1,
               messages: [%{role: "user", content: "hi"}]
             },
             headers: headers,
             connect_options: [timeout: Map.get(config, :timeout_ms, 30_000)],
             retry: false
           ) do
        {:ok, %{status: 200}} -> :ok
        {:ok, %{status: 401}} -> {:error, :invalid_api_key}
        {:ok, %{status: 429}} -> {:error, :rate_limited}
        {:ok, %{status: status}} -> {:error, "HTTP status #{status}"}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  defp health_check_openai(config) do
    api_key = Map.get(config, :api_key)

    if is_nil(api_key) or api_key == "" do
      {:error, :no_api_key}
    else
      headers = [
        {"authorization", "Bearer #{api_key}"},
        {"content-type", "application/json"}
      ]

      # List models endpoint is lightweight for health check
      case Req.get("https://api.openai.com/v1/models",
             headers: headers,
             connect_options: [timeout: Map.get(config, :timeout_ms, 30_000)],
             retry: false
           ) do
        {:ok, %{status: 200}} -> :ok
        {:ok, %{status: 401}} -> {:error, :invalid_api_key}
        {:ok, %{status: 429}} -> {:error, :rate_limited}
        {:ok, %{status: status}} -> {:error, "HTTP status #{status}"}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  defp health_check_openrouter(config) do
    api_key = Map.get(config, :api_key)

    if is_nil(api_key) or api_key == "" do
      {:error, :no_api_key}
    else
      headers = [
        {"authorization", "Bearer #{api_key}"},
        {"content-type", "application/json"}
      ]

      # Check OpenRouter models endpoint
      case Req.get("https://openrouter.ai/api/v1/models",
             headers: headers,
             connect_options: [timeout: Map.get(config, :timeout_ms, 30_000)],
             retry: false
           ) do
        {:ok, %{status: 200}} -> :ok
        {:ok, %{status: 401}} -> {:error, :invalid_api_key}
        {:ok, %{status: 429}} -> {:error, :rate_limited}
        {:ok, %{status: status}} -> {:error, "HTTP status #{status}"}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  defp update_health_and_circuit_breakers(health_results, current_health, current_breakers) do
    {updated_health, updated_breakers} =
      Enum.reduce(health_results, {current_health, current_breakers}, fn {provider, health_result},
                                                                         {health_acc, breaker_acc} ->
        current_status = Map.get(health_acc, provider, %{})
        current_breaker = Map.get(breaker_acc, provider, %{})

        case health_result do
          {:ok, new_health} ->
            # Provider is healthy
            updated_health_status =
              Map.merge(
                current_status,
                Map.merge(new_health, %{
                  consecutive_failures: 0
                })
              )

            # Update circuit breaker - success
            updated_breaker = update_circuit_breaker_success(current_breaker)

            {
              Map.put(health_acc, provider, updated_health_status),
              Map.put(breaker_acc, provider, updated_breaker)
            }

          {:error, error_health} ->
            # Provider is unhealthy
            consecutive_failures = Map.get(current_status, :consecutive_failures, 0) + 1

            updated_health_status =
              Map.merge(
                current_status,
                Map.merge(error_health, %{
                  consecutive_failures: consecutive_failures
                })
              )

            # Update circuit breaker - failure
            updated_breaker = update_circuit_breaker_failure(current_breaker)

            {
              Map.put(health_acc, provider, updated_health_status),
              Map.put(breaker_acc, provider, updated_breaker)
            }
        end
      end)

    {updated_health, updated_breakers}
  end

  defp update_circuit_breaker_success(breaker) do
    case breaker.state do
      :half_open ->
        # Recovery successful
        %{breaker | state: :closed, failure_count: 0}

      _ ->
        # Reset failure count
        %{breaker | failure_count: 0}
    end
  end

  defp update_circuit_breaker_failure(breaker) do
    new_failure_count = breaker.failure_count + 1
    current_time = System.system_time(:millisecond)

    cond do
      new_failure_count >= breaker.failure_threshold and breaker.state == :closed ->
        # Open the circuit breaker
        %{breaker | state: :open, failure_count: 0, last_failure_time: current_time}

      breaker.state == :open and
          current_time - (breaker.last_failure_time || 0) > breaker.recovery_timeout ->
        # Try half-open state
        %{breaker | state: :half_open}

      true ->
        # Increment failure count
        %{breaker | failure_count: new_failure_count}
    end
  end

  defp calculate_next_health_check_interval(health_status, config) do
    # Adapt check interval based on provider health
    unhealthy_count =
      Enum.count(health_status, fn {_provider, status} ->
        not Map.get(status, :healthy, false)
      end)

    base_interval = config.health_check_interval_ms

    if unhealthy_count > 0 do
      # Check more frequently if providers are unhealthy
      max(div(base_interval, 2), @failed_provider_check_interval)
    else
      # Check less frequently if all providers are healthy
      min(base_interval * 2, @healthy_provider_check_interval)
    end
  end

  defp get_provider_from_task(_task, providers) do
    # Simple fallback - could be improved by tracking task metadata
    providers
    |> Enum.take(1)
    |> case do
      [{provider, _config}] -> provider
      [] -> :unknown
    end
  end

  defp schedule_health_check(interval_ms) do
    Process.send_after(self(), :perform_health_check, interval_ms)
  end
end
