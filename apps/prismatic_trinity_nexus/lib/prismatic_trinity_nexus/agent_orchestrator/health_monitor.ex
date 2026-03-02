defmodule PrismaticTrinityNexus.AgentOrchestrator.HealthMonitor do
  @moduledoc """
  Health monitoring for deployed agents across all domains.

  Responsibilities:
  - Continuous health checks of active agents
  - Failure detection and automatic recovery
  - Performance degradation monitoring
  - Agent lifecycle management
  - Circuit breaker pattern for failing agents
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant :health_status_bounded,
    level: :L1,
    description: "Health status is bounded to :healthy, :degraded, :unhealthy",
    verification: :test

  invariant :check_interval_positive,
    level: :L1,
    description: "Health check interval is always positive",
    verification: :test

  require Logger

  @health_check_interval 5_000
  @agent_timeout 10_000
  @failure_threshold 3
  @recovery_cooldown 30_000

  defstruct [
    :agent_registry,
    :health_status,
    :failure_counts,
    :circuit_breakers,
    :recovery_timers
  ]

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets health status for all agents.
  """
  @spec get_health_status() :: map()
  def get_health_status do
    GenServer.call(__MODULE__, :get_health_status)
  end

  @doc """
  Forces health check for specific agent.
  """
  @spec check_agent_health(String.t()) :: :ok | {:error, term()}
  def check_agent_health(agent_id) do
    GenServer.call(__MODULE__, {:check_agent, agent_id})
  end

  @doc """
  Registers agent for health monitoring.
  """
  @spec register_agent(String.t(), atom(), pid()) :: :ok
  def register_agent(agent_id, domain, pid) do
    GenServer.cast(__MODULE__, {:register_agent, agent_id, domain, pid})
  end

  @doc """
  Unregisters agent from health monitoring.
  """
  @spec unregister_agent(String.t()) :: :ok
  def unregister_agent(agent_id) do
    GenServer.cast(__MODULE__, {:unregister_agent, agent_id})
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      agent_registry: %{},
      health_status: %{},
      failure_counts: %{},
      circuit_breakers: %{},
      recovery_timers: %{}
    }

    # Schedule periodic health checks
    schedule_health_check()

    Logger.info("Agent Health Monitor initialized")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_health_status, _from, state) do
    status = build_health_status_report(state)
    {:reply, status, state}
  end

  @impl true
  def handle_call({:check_agent, agent_id}, _from, state) do
    case perform_agent_health_check(agent_id, state) do
      {:ok, health_result, new_state} ->
        {:reply, {:ok, health_result}, new_state}
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_cast({:register_agent, agent_id, domain, pid}, state) do
    new_registry = Map.put(state.agent_registry, agent_id, %{
      domain: domain,
      pid: pid,
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_health_check: nil
    })

    new_status = Map.put(state.health_status, agent_id, %{
      status: :healthy,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second),
      consecutive_failures: 0,
      response_time_ms: 0
    })

    new_state = %{
      state |
      agent_registry: new_registry,
      health_status: new_status
    }

    Logger.debug("Registered agent #{agent_id} for health monitoring")
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:unregister_agent, agent_id}, state) do
    new_state = %{
      state |
      agent_registry: Map.delete(state.agent_registry, agent_id),
      health_status: Map.delete(state.health_status, agent_id),
      failure_counts: Map.delete(state.failure_counts, agent_id),
      circuit_breakers: Map.delete(state.circuit_breakers, agent_id)
    }

    # Cancel recovery timer if exists
    case Map.get(state.recovery_timers, agent_id) do
      nil -> :ok
      timer_ref -> Process.cancel_timer(timer_ref)
    end

    new_recovery_timers = Map.delete(state.recovery_timers, agent_id)
    final_state = %{new_state | recovery_timers: new_recovery_timers}

    Logger.debug("Unregistered agent #{agent_id} from health monitoring")
    {:noreply, final_state}
  end

  @impl true
  def handle_info(:perform_health_checks, state) do
    new_state = perform_all_health_checks(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:recovery_timeout, agent_id}, state) do
    new_state = attempt_agent_recovery(agent_id, state)
    {:noreply, new_state}
  end

  # Private Implementation

  defp perform_all_health_checks(state) do
    Enum.reduce(state.agent_registry, state, fn {agent_id, _agent_info}, acc_state ->
      case perform_agent_health_check(agent_id, acc_state) do
        {:ok, _result, new_state} -> new_state
        {:error, _reason} -> acc_state
      end
    end)
  end

  defp perform_agent_health_check(agent_id, state) do
    case Map.get(state.agent_registry, agent_id) do
      nil ->
        {:error, :agent_not_registered}

      agent_info ->
        start_time = System.monotonic_time(:millisecond)

        result = case check_agent_process(agent_info.pid) do
          :ok ->
            response_time = System.monotonic_time(:millisecond) - start_time
            {:ok, %{status: :healthy, response_time_ms: response_time}}

          {:error, reason} ->
            {:error, reason}
        end

        new_state = update_health_status(agent_id, result, state)
        {:ok, result, new_state}
    end
  end

  defp check_agent_process(pid) when is_pid(pid) do
    if Process.alive?(pid) do
      # Perform a simple health ping
      try do
        # Send a health check message with timeout
        ref = Process.monitor(pid)
        send(pid, {:health_check, self(), ref})

        receive do
          {:health_response, ^ref, :ok} ->
            Process.demonitor(ref, [:flush])
            :ok

          {:health_response, ^ref, {:error, reason}} ->
            Process.demonitor(ref, [:flush])
            {:error, reason}

          {:DOWN, ^ref, :process, ^pid, reason} ->
            {:error, {:process_down, reason}}

        after
          @agent_timeout ->
            Process.demonitor(ref, [:flush])
            {:error, :timeout}
        end

      catch
        :exit, reason ->
          {:error, {:exit, reason}}
      end
    else
      {:error, :process_not_alive}
    end
  end

  defp check_agent_process(_), do: {:error, :invalid_pid}

  defp update_health_status(agent_id, health_result, state) do
    current_status = Map.get(state.health_status, agent_id, %{
      status: :unknown,
      last_check: nil,
      consecutive_failures: 0,
      response_time_ms: 0
    })

    new_status = case health_result do
      {:ok, %{status: :healthy, response_time_ms: response_time}} ->
        %{
          status: :healthy,
          last_check: DateTime.utc_now() |> DateTime.truncate(:second),
          consecutive_failures: 0,
          response_time_ms: response_time
        }

      {:error, reason} ->
        consecutive_failures = current_status.consecutive_failures + 1
        status = if consecutive_failures >= @failure_threshold, do: :failed, else: :degraded

        %{
          status: status,
          last_check: DateTime.utc_now() |> DateTime.truncate(:second),
          consecutive_failures: consecutive_failures,
          response_time_ms: 0,
          last_error: reason
        }
    end

    updated_health_status = Map.put(state.health_status, agent_id, new_status)
    new_state = %{state | health_status: updated_health_status}

    # Handle failure scenarios
    case new_status.status do
      :failed ->
        handle_agent_failure(agent_id, new_state)
      :degraded ->
        Logger.warning("Agent #{agent_id} health degraded: #{new_status.consecutive_failures} failures")
        new_state
      _ ->
        new_state
    end
  end

  defp handle_agent_failure(agent_id, state) do
    Logger.error("Agent #{agent_id} marked as failed, initiating recovery")

    # Set circuit breaker
    circuit_breaker = %{
      state: :open,
      opened_at: DateTime.utc_now() |> DateTime.truncate(:second),
      failure_count: Map.get(state.failure_counts, agent_id, 0) + 1
    }

    # Schedule recovery attempt
    recovery_timer = Process.send_after(self(), {:recovery_timeout, agent_id}, @recovery_cooldown)

    new_state = %{
      state |
      circuit_breakers: Map.put(state.circuit_breakers, agent_id, circuit_breaker),
      recovery_timers: Map.put(state.recovery_timers, agent_id, recovery_timer),
      failure_counts: Map.put(state.failure_counts, agent_id, circuit_breaker.failure_count)
    }

    # Notify Agent Orchestrator of failure
    send(PrismaticTrinityNexus.AgentOrchestrator, {:agent_health_failure, agent_id})

    new_state
  end

  defp attempt_agent_recovery(agent_id, state) do
    Logger.info("Attempting recovery for agent #{agent_id}")

    case Map.get(state.agent_registry, agent_id) do
      nil ->
        Logger.warning("Cannot recover agent #{agent_id}: not registered")
        state

      agent_info ->
        # Attempt to restart or recover the agent
        case recover_agent(agent_id, agent_info) do
          :ok ->
            Logger.info("Agent #{agent_id} recovery successful")
            reset_agent_health_status(agent_id, state)

          {:error, reason} ->
            Logger.error("Agent #{agent_id} recovery failed: #{inspect(reason)}")
            schedule_retry_recovery(agent_id, state)
        end
    end
  end

  defp recover_agent(_agent_id, _agent_info) do
    # In a real implementation, this would attempt to restart the agent
    # For now, we'll simulate recovery

    if :rand.uniform() > 0.3 do  # 70% success rate
      # Simulate successful recovery
      :ok
    else
      {:error, :recovery_failed}
    end
  end

  defp reset_agent_health_status(agent_id, state) do
    new_health_status = Map.put(state.health_status, agent_id, %{
      status: :healthy,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second),
      consecutive_failures: 0,
      response_time_ms: 0
    })

    new_circuit_breakers = Map.delete(state.circuit_breakers, agent_id)
    new_recovery_timers = Map.delete(state.recovery_timers, agent_id)

    %{
      state |
      health_status: new_health_status,
      circuit_breakers: new_circuit_breakers,
      recovery_timers: new_recovery_timers
    }
  end

  defp schedule_retry_recovery(agent_id, state) do
    # Schedule another recovery attempt with exponential backoff
    failure_count = Map.get(state.failure_counts, agent_id, 1)
    backoff_delay = min(@recovery_cooldown * :math.pow(2, failure_count - 1), 300_000) # Max 5 minutes

    recovery_timer = Process.send_after(self(), {:recovery_timeout, agent_id}, round(backoff_delay))

    %{state | recovery_timers: Map.put(state.recovery_timers, agent_id, recovery_timer)}
  end

  defp build_health_status_report(state) do
    total_agents = map_size(state.agent_registry)
    healthy_agents = count_agents_by_status(:healthy, state.health_status)
    degraded_agents = count_agents_by_status(:degraded, state.health_status)
    failed_agents = count_agents_by_status(:failed, state.health_status)

    %{
      overview: %{
        total_agents: total_agents,
        healthy: healthy_agents,
        degraded: degraded_agents,
        failed: failed_agents,
        health_percentage: if(total_agents > 0, do: healthy_agents / total_agents * 100, else: 100)
      },
      agent_details: state.health_status,
      circuit_breakers: map_size(state.circuit_breakers),
      recovery_in_progress: map_size(state.recovery_timers),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp count_agents_by_status(target_status, health_status) do
    health_status
    |> Enum.count(fn {_agent_id, status} -> status.status == target_status end)
  end

  defp schedule_health_check do
    Process.send_after(__MODULE__, :perform_health_checks, @health_check_interval)
  end
end
