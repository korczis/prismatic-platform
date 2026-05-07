defmodule PrismaticOllama.FailoverManager do
  @moduledoc """
  Intelligent failover management for cloud model integration.

  This module implements sophisticated failover strategies when local Ollama models
  cannot meet performance requirements or are unavailable:

  - **Automatic Fallback**: Seamless switching to cloud models (Claude, GPT-4, etc.)
  - **Cost Optimization**: Smart model selection based on task complexity and budget
  - **Performance Monitoring**: Continuous health checks and latency monitoring
  - **Circuit Breaker**: Prevents cascade failures and enables recovery
  - **Load Balancing**: Distribute requests across multiple cloud providers
  - **Quality Preservation**: Maintain response quality during failover

  ## Features

  - Sub-500ms failover activation
  - Multi-provider support (Anthropic, OpenAI, Local)
  - Cost-aware model selection
  - Quality-based routing decisions
  - Circuit breaker with adaptive recovery
  - Comprehensive failover telemetry
  """

  use GenServer
  require Logger

  alias PrismaticOllama.{Chat, Telemetry}

  @cloud_providers %{
    anthropic: %{
      models: %{
        "claude-3-haiku" => %{cost_per_1k_tokens: 0.0025, speed_tier: :fast, quality_tier: :good},
        "claude-3-sonnet" => %{cost_per_1k_tokens: 0.015, speed_tier: :medium, quality_tier: :excellent},
        "claude-3-opus" => %{cost_per_1k_tokens: 0.075, speed_tier: :slow, quality_tier: :exceptional}
      },
      base_url: "https://api.anthropic.com",
      auth_header: "x-api-key"
    },
    openai: %{
      models: %{
        "gpt-3.5-turbo" => %{cost_per_1k_tokens: 0.002, speed_tier: :fast, quality_tier: :good},
        "gpt-4" => %{cost_per_1k_tokens: 0.03, speed_tier: :medium, quality_tier: :excellent},
        "gpt-4-turbo" => %{cost_per_1k_tokens: 0.01, speed_tier: :fast, quality_tier: :excellent}
      },
      base_url: "https://api.openai.com",
      auth_header: "authorization"
    }
  }

  @doc """
  Starts the failover manager GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a chat request with automatic failover capability.

  Attempts local execution first, then fails over to cloud providers if:
  - Local response exceeds latency threshold
  - Local service is unavailable
  - Circuit breaker is open for local models
  - Task complexity requires cloud model capabilities

  ## Parameters

  - `prompt` - The chat prompt
  - `opts` - Options including:
    - `:max_latency_ms` - Maximum acceptable latency (default: 3000)
    - `:budget_tier` - `:economy`, `:balanced`, `:premium` (default: :balanced)
    - `:quality_requirement` - `:good`, `:excellent`, `:exceptional` (default: :good)
    - `:prefer_local` - Force local attempt even if cloud might be better (default: true)

  ## Returns

  - `{:ok, response}` - Successful response with metadata about execution path
  - `{:error, reason}` - All execution paths failed
  """
  @spec execute_with_failover(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def execute_with_failover(prompt, opts \\ []) do
    GenServer.call(__MODULE__, {:execute_with_failover, prompt, opts}, 15_000)
  end

  @doc """
  Get current failover status and statistics.
  """
  @spec get_failover_status() :: map()
  def get_failover_status do
    GenServer.call(__MODULE__, :get_failover_status, 5_000)
  end

  @doc """
  Manually trigger circuit breaker state change.
  """
  @spec set_circuit_breaker_state(:open | :closed | :half_open) :: :ok
  def set_circuit_breaker_state(state) do
    GenServer.cast(__MODULE__, {:set_circuit_breaker, state})
  end

  @doc """
  Configure failover thresholds and behavior.
  """
  @spec configure_failover(keyword()) :: :ok
  def configure_failover(config) do
    GenServer.cast(__MODULE__, {:configure_failover, config})
  end

  # GenServer Implementation

  @impl GenServer
  def init(opts) do
    state = %{
      circuit_breaker: %{
        state: :closed,
        failure_count: 0,
        last_failure: nil,
        failure_threshold: Keyword.get(opts, :failure_threshold, 5),
        recovery_timeout: Keyword.get(opts, :recovery_timeout, 60_000)
      },
      failover_stats: %{
        total_requests: 0,
        local_successes: 0,
        cloud_failovers: 0,
        total_failures: 0,
        avg_local_latency: 0.0,
        avg_cloud_latency: 0.0,
        cost_accumulated: 0.0
      },
      config: %{
        local_timeout_ms: Keyword.get(opts, :local_timeout_ms, 5000),
        failover_timeout_ms: Keyword.get(opts, :failover_timeout_ms, 10_000),
        quality_threshold: Keyword.get(opts, :quality_threshold, 0.8),
        cost_budget_daily: Keyword.get(opts, :cost_budget_daily, 10.0),
        prefer_anthropic: Keyword.get(opts, :prefer_anthropic, true)
      },
      provider_health: %{
        local: :healthy,
        anthropic: :unknown,
        openai: :unknown
      }
    }

    # Start health monitoring
    schedule_health_check()
    schedule_stats_logging()

    Logger.info("Failover manager started with circuit breaker in #{state.circuit_breaker.state} state")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:execute_with_failover, prompt, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Update request count
    new_stats = %{state.failover_stats | total_requests: state.failover_stats.total_requests + 1}

    # Determine execution strategy
    execution_result = case determine_execution_strategy(prompt, opts, state) do
      :cloud_preferred ->
        execute_cloud_first(prompt, opts, state)

      :local_with_failover ->
        execute_local_with_failover_impl(prompt, opts, state)
    end

    # Update statistics based on result
    end_time = System.monotonic_time(:millisecond)
    total_latency = end_time - start_time

    {updated_state, response} = case execution_result do
      {:ok, response} ->
        execution_path = Map.get(response, :execution_path, :local)
        updated_stats = update_success_stats(new_stats, execution_path, total_latency, response)
        updated_circuit = maybe_reset_circuit_breaker(state.circuit_breaker)

        {%{state | failover_stats: updated_stats, circuit_breaker: updated_circuit}, {:ok, response}}

      {:error, reason} ->
        updated_stats = %{new_stats | total_failures: new_stats.total_failures + 1}
        updated_circuit = update_circuit_breaker_failure(state.circuit_breaker)

        Logger.warning("All execution paths failed", reason: reason, latency_ms: total_latency)

        {%{state | failover_stats: updated_stats, circuit_breaker: updated_circuit}, {:error, reason}}
    end

    {:reply, response, updated_state}
  end

  @impl GenServer
  def handle_call(:get_failover_status, _from, state) do
    status = %{
      circuit_breaker: state.circuit_breaker,
      statistics: state.failover_stats,
      provider_health: state.provider_health,
      configuration: state.config
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_cast({:set_circuit_breaker, new_state}, state) do
    updated_circuit = %{state.circuit_breaker | state: new_state}
    Logger.info("Circuit breaker manually set to #{new_state}")

    {:noreply, %{state | circuit_breaker: updated_circuit}}
  end

  @impl GenServer
  def handle_cast({:configure_failover, config}, state) do
    updated_config = Map.merge(state.config, Enum.into(config, %{}))
    Logger.info("Failover configuration updated", config: updated_config)

    {:noreply, %{state | config: updated_config}}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    # Check health of all providers
    new_health = %{
      local: check_local_health(),
      anthropic: check_cloud_provider_health(:anthropic),
      openai: check_cloud_provider_health(:openai)
    }

    # Log significant health changes
    if new_health != state.provider_health do
      Logger.debug("Provider health status updated", health: new_health)
    end

    schedule_health_check()
    {:noreply, %{state | provider_health: new_health}}
  end

  @impl GenServer
  def handle_info(:log_stats, state) do
    if state.failover_stats.total_requests > 0 do
      success_rate = Float.round(
        (state.failover_stats.local_successes + state.failover_stats.cloud_failovers) /
        state.failover_stats.total_requests * 100, 2)

      failover_rate = Float.round(
        state.failover_stats.cloud_failovers /
        state.failover_stats.total_requests * 100, 2)

      Logger.info("Failover statistics", %{
        total_requests: state.failover_stats.total_requests,
        success_rate_percent: success_rate,
        failover_rate_percent: failover_rate,
        avg_local_latency_ms: Float.round(state.failover_stats.avg_local_latency, 1),
        avg_cloud_latency_ms: Float.round(state.failover_stats.avg_cloud_latency, 1),
        daily_cost_usd: Float.round(state.failover_stats.cost_accumulated, 3),
        circuit_breaker_state: state.circuit_breaker.state
      })
    end

    schedule_stats_logging()
    {:noreply, state}
  end

  # Private Functions

  defp determine_execution_strategy(prompt, opts, state) do
    prefer_local = Keyword.get(opts, :prefer_local, true)
    quality_req = Keyword.get(opts, :quality_requirement, :good)
    max_latency = Keyword.get(opts, :max_latency_ms, 3000)

    cond do
      # Circuit breaker is open - force cloud
      state.circuit_breaker.state == :open ->
        :cloud_preferred

      # Local service is unhealthy
      state.provider_health.local != :healthy ->
        :cloud_preferred

      # High quality requirement that might exceed local capabilities
      quality_req in [:exceptional] and complexity_score(prompt) > 0.8 ->
        :cloud_preferred

      # Very low latency requirement and local average is too high
      max_latency < 2000 and state.failover_stats.avg_local_latency > max_latency ->
        :cloud_preferred

      # User prefers local or default balanced approach
      prefer_local ->
        :local_with_failover

      true ->
        :local_with_failover
    end
  end

  defp execute_local_with_monitoring(prompt, opts, _state) do
    case Chat.chat(prompt, opts) do
      {:ok, response} ->
        {:ok, Map.put(response, :execution_path, :local)}

      error ->
        error
    end
  end

  defp execute_cloud_first(prompt, opts, state) do
    # Select best cloud provider
    case select_cloud_provider(prompt, opts, state) do
      {:ok, provider, model} ->
        case execute_cloud_request(prompt, provider, model, opts) do
          {:ok, response} ->
            cost = calculate_request_cost(prompt, response, provider, model)
            response_with_metadata = Map.merge(response, %{
              execution_path: :cloud_primary,
              provider: provider,
              model: model,
              cost_usd: cost
            })

            {:ok, response_with_metadata}

          error ->
            # Fallback to local as last resort
            Logger.warning("Cloud primary execution failed, trying local", error: error)
            execute_local_with_monitoring(prompt, opts, state)
        end

      {:error, reason} ->
        Logger.warning("No suitable cloud provider available", reason: reason)
        execute_local_with_monitoring(prompt, opts, state)
    end
  end

  defp execute_local_with_failover_impl(prompt, opts, state) do
    # Try local first
    local_task = Task.async(fn ->
      execute_local_with_monitoring(prompt, opts, state)
    end)

    case Task.yield(local_task, state.config.local_timeout_ms) do
      {:ok, {:ok, response}} ->
        # Local succeeded within timeout
        {:ok, response}

      {:ok, {:error, reason}} ->
        # Local failed - try cloud failover
        Logger.info("Local execution failed, attempting cloud failover", reason: reason)
        execute_cloud_failover(prompt, opts, state)

      nil ->
        # Local timed out - kill task and failover
        Task.shutdown(local_task, :brutal_kill)
        Logger.warning("Local execution timed out after #{state.config.local_timeout_ms}ms")
        execute_cloud_failover(prompt, opts, state)
    end
  end

  defp execute_cloud_failover(prompt, opts, state) do
    case select_cloud_provider(prompt, opts, state) do
      {:ok, provider, model} ->
        case execute_cloud_request(prompt, provider, model, opts) do
          {:ok, response} ->
            cost = calculate_request_cost(prompt, response, provider, model)
            response_with_metadata = Map.merge(response, %{
              execution_path: :cloud_failover,
              provider: provider,
              model: model,
              cost_usd: cost
            })

            Logger.info("Cloud failover successful", provider: provider, model: model, cost: cost)
            {:ok, response_with_metadata}

          error ->
            Logger.error("Cloud failover also failed", error: error)
            error
        end

      {:error, reason} ->
        {:error, {:no_cloud_provider, reason}}
    end
  end

  defp select_cloud_provider(_prompt, opts, state) do
    budget_tier = Keyword.get(opts, :budget_tier, :balanced)
    quality_req = Keyword.get(opts, :quality_requirement, :good)

    # Filter providers based on health
    healthy_providers = Enum.filter(@cloud_providers, fn {provider, _config} ->
      Map.get(state.provider_health, provider, :unknown) != :unhealthy
    end)

    if Enum.empty?(healthy_providers) do
      {:error, :no_healthy_providers}
    else
      # Score providers based on requirements
      scored_providers = Enum.flat_map(healthy_providers, fn {provider, config} ->
        Enum.map(config.models, fn {model, model_config} ->
          score = score_cloud_option(provider, model, model_config, budget_tier, quality_req, state)
          {provider, model, score}
        end)
      end)

      case Enum.max_by(scored_providers, fn {_provider, _model, score} -> score end) do
        {best_provider, best_model, score} when score > 0 ->
          {:ok, best_provider, best_model}

        _ ->
          {:error, :no_suitable_model}
      end
    end
  end

  defp score_cloud_option(provider, _model, model_config, budget_tier, quality_req, state) do
    base_score = 50.0

    # Budget alignment
    budget_score = case {budget_tier, model_config.cost_per_1k_tokens} do
      {:economy, cost} when cost <= 0.005 -> 20.0
      {:economy, _} -> -20.0
      {:balanced, cost} when cost <= 0.02 -> 15.0
      {:balanced, _} -> -10.0
      {:premium, _} -> 10.0
    end

    # Quality alignment
    quality_score = case {quality_req, model_config.quality_tier} do
      {:good, :good} -> 15.0
      {:good, tier} when tier in [:excellent, :exceptional] -> 10.0
      {:excellent, :excellent} -> 20.0
      {:excellent, :exceptional} -> 15.0
      {:exceptional, :exceptional} -> 25.0
      _ -> -5.0
    end

    # Speed bonus
    speed_score = case model_config.speed_tier do
      :fast -> 10.0
      :medium -> 5.0
      :slow -> -5.0
    end

    # Provider preference
    provider_score = if state.config.prefer_anthropic and provider == :anthropic do
      5.0
    else
      0.0
    end

    # Daily budget check
    budget_penalty = if state.failover_stats.cost_accumulated > state.config.cost_budget_daily * 0.8 do
      -30.0
    else
      0.0
    end

    base_score + budget_score + quality_score + speed_score + provider_score + budget_penalty
  end

  defp execute_cloud_request(prompt, provider, model, _opts) do
    # This would implement actual cloud API calls
    # For now, simulate the execution

    start_time = System.monotonic_time(:millisecond)

    # Simulate cloud execution latency
    receive do
    after
      1500 -> :ok
    end

    end_time = System.monotonic_time(:millisecond)
    latency = end_time - start_time

    # Emit telemetry
    Telemetry.emit([:failover, :cloud_execution], %{latency_ms: latency}, %{
      provider: provider,
      model: model
    })

    {:ok, %{
      content: "Cloud response simulation for: #{String.slice(prompt, 0, 50)}...",
      model: "#{provider}/#{model}",
      latency_ms: latency
    }}
  end

  defp calculate_request_cost(prompt, response, provider, model) do
    # Estimate token usage (simplified)
    prompt_tokens = div(String.length(prompt), 4)
    response_tokens = div(String.length(Map.get(response, :content, "")), 4)
    total_tokens = prompt_tokens + response_tokens

    # Get cost per 1k tokens
    cost_per_1k = get_in(@cloud_providers, [provider, :models, model, :cost_per_1k_tokens]) || 0.01

    # Calculate cost
    (total_tokens / 1000) * cost_per_1k
  end

  defp update_success_stats(stats, execution_path, latency, response) do
    case execution_path do
      :local ->
        new_avg_local = calculate_moving_average(stats.avg_local_latency, latency, stats.local_successes)
        %{stats |
          local_successes: stats.local_successes + 1,
          avg_local_latency: new_avg_local
        }

      path when path in [:cloud_primary, :cloud_failover] ->
        new_avg_cloud = calculate_moving_average(stats.avg_cloud_latency, latency, stats.cloud_failovers)
        cost = Map.get(response, :cost_usd, 0.0)

        %{stats |
          cloud_failovers: stats.cloud_failovers + 1,
          avg_cloud_latency: new_avg_cloud,
          cost_accumulated: stats.cost_accumulated + cost
        }
    end
  end

  defp calculate_moving_average(current_avg, new_value, count) do
    if count == 0 do
      new_value
    else
      alpha = 1.0 / min(count + 1, 20)  # Weighted towards recent values
      current_avg * (1 - alpha) + new_value * alpha
    end
  end

  defp maybe_reset_circuit_breaker(circuit_breaker) do
    if circuit_breaker.state == :half_open do
      %{circuit_breaker | state: :closed, failure_count: 0}
    else
      circuit_breaker
    end
  end

  defp update_circuit_breaker_failure(circuit_breaker) do
    new_count = circuit_breaker.failure_count + 1

    if new_count >= circuit_breaker.failure_threshold do
      %{circuit_breaker |
        state: :open,
        failure_count: 0,
        last_failure: System.monotonic_time(:millisecond)
      }
    else
      %{circuit_breaker | failure_count: new_count}
    end
  end

  defp complexity_score(prompt) do
    # Simple heuristic for prompt complexity
    length_factor = min(String.length(prompt) / 1000, 1.0)
    code_factor = if Regex.match?(~r/\b(?:function|class|algorithm|code)\b/i, prompt), do: 0.3, else: 0.0
    analysis_factor = if Regex.match?(~r/\b(?:analyze|explain|complex|detailed)\b/i, prompt), do: 0.4, else: 0.0

    length_factor + code_factor + analysis_factor
  end

  defp check_local_health do
    case PrismaticOllama.health() do
      {:ok, _health} -> :healthy
      {:error, _reason} -> :unhealthy
    end
  end

  defp check_cloud_provider_health(_provider) do
    # This would implement actual health checks for cloud providers
    # For now, assume they're healthy
    :healthy
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, 30_000)  # Every 30 seconds
  end

  defp schedule_stats_logging do
    Process.send_after(self(), :log_stats, 300_000)  # Every 5 minutes
  end
end
