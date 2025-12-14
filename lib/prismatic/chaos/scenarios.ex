defmodule Prismatic.Chaos.Scenarios do
  @moduledoc """
  Comprehensive chaos engineering scenarios for staging burn-in validation.

  Each scenario implements specific failure modes with configurable severity,
  duration, and recovery testing.

  ## Scenario Categories

  ### Infrastructure Scenarios
  - MCP server degradation/failures
  - Redis connection failures
  - Stripe webhook failures
  - Database pool exhaustion

  ### Load Scenarios
  - Router oscillation (1000+ req/sec)
  - Concurrent agent load
  - Memory pressure
  - CPU saturation

  ### Chaos Scenarios
  - Process crashes
  - Network partitions
  - Data corruption
  - Cache invalidation cascades

  ### Validation Scenarios
  - SLO/SLI compliance
  - MTTR measurement
  - Performance regression detection
  """

  use GenServer
  require Logger

  alias Prismatic.Chaos.{Metrics, Safety}

  defmodule Scenario do
    @moduledoc false
    @enforce_keys [:id, :type, :description, :execute_fn]
    defstruct [
      :id,
      :type,
      :description,
      :execute_fn,
      :cleanup_fn,
      :duration_seconds,
      :severity,
      started_at: nil,
      completed_at: nil,
      status: :pending,
      metrics: %{},
      errors: []
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            type: atom(),
            description: String.t(),
            execute_fn: (-> any()),
            cleanup_fn: (-> any()) | nil,
            duration_seconds: pos_integer() | nil,
            severity: :low | :medium | :high | :critical,
            started_at: DateTime.t() | nil,
            completed_at: DateTime.t() | nil,
            status: :pending | :running | :completed | :failed,
            metrics: map(),
            errors: [String.t()]
          }
  end

  # Client API

  @doc """
  Executes a chaos scenario with monitoring and automatic cleanup.
  """
  @spec execute_scenario(Scenario.t()) :: {:ok, Scenario.t()} | {:error, term()}
  def execute_scenario(%Scenario{} = scenario) do
    GenServer.call(__MODULE__, {:execute_scenario, scenario}, :infinity)
  end

  @doc """
  Stops a running scenario immediately.
  """
  @spec stop_scenario(String.t()) :: :ok
  def stop_scenario(scenario_id) do
    GenServer.cast(__MODULE__, {:stop_scenario, scenario_id})
  end

  @doc """
  Gets status of all running scenarios.
  """
  @spec get_running_scenarios() :: {:ok, [Scenario.t()]}
  def get_running_scenarios do
    GenServer.call(__MODULE__, :get_running_scenarios)
  end

  # Scenario Definitions

  @doc """
  MCP server degradation scenario - simulates MCP server becoming slow/unresponsive.
  """
  @spec mcp_degradation_scenario(keyword()) :: Scenario.t()
  def mcp_degradation_scenario(opts \\ []) do
    %Scenario{
      id: "mcp_degradation_#{System.unique_integer([:positive])}",
      type: :infrastructure,
      description: "MCP server degradation with latency injection",
      severity: Keyword.get(opts, :severity, :medium),
      duration_seconds: Keyword.get(opts, :duration, 300),
      execute_fn: fn ->
        inject_mcp_latency(Keyword.get(opts, :latency_ms, 500))
      end,
      cleanup_fn: fn ->
        clear_mcp_latency_injection()
      end
    }
  end

  @doc """
  Redis connection failure scenario - simulates Redis unavailability.
  """
  @spec redis_failure_scenario(keyword()) :: Scenario.t()
  def redis_failure_scenario(opts \\ []) do
    %Scenario{
      id: "redis_failure_#{System.unique_integer([:positive])}",
      type: :infrastructure,
      description: "Redis connection failures and cache invalidation",
      severity: Keyword.get(opts, :severity, :high),
      duration_seconds: Keyword.get(opts, :duration, 180),
      execute_fn: fn ->
        simulate_redis_failure(Keyword.get(opts, :failure_rate, 0.5))
      end,
      cleanup_fn: fn ->
        restore_redis_connection()
      end
    }
  end

  @doc """
  Stripe webhook timeout scenario - simulates Stripe webhook 5xx errors.
  """
  @spec stripe_webhook_timeout_scenario(keyword()) :: Scenario.t()
  def stripe_webhook_timeout_scenario(opts \\ []) do
    %Scenario{
      id: "stripe_webhook_timeout_#{System.unique_integer([:positive])}",
      type: :infrastructure,
      description: "Stripe webhook 5xx errors and timeout simulation",
      severity: Keyword.get(opts, :severity, :critical),
      duration_seconds: Keyword.get(opts, :duration, 120),
      execute_fn: fn ->
        inject_stripe_webhook_failures(Keyword.get(opts, :error_rate, 0.3))
      end,
      cleanup_fn: fn ->
        clear_stripe_webhook_failures()
      end
    }
  end

  @doc """
  Database pool exhaustion scenario - exhausts Ecto connection pool.
  """
  @spec database_pool_exhaustion_scenario(keyword()) :: Scenario.t()
  def database_pool_exhaustion_scenario(opts \\ []) do
    %Scenario{
      id: "db_pool_exhaustion_#{System.unique_integer([:positive])}",
      type: :infrastructure,
      description: "Database connection pool exhaustion",
      severity: Keyword.get(opts, :severity, :critical),
      duration_seconds: Keyword.get(opts, :duration, 60),
      execute_fn: fn ->
        exhaust_database_pool(Keyword.get(opts, :pool_size, 10))
      end,
      cleanup_fn: fn ->
        release_database_connections()
      end
    }
  end

  @doc """
  Router oscillation scenario - generates high-frequency request load.
  """
  @spec router_oscillation_scenario(keyword()) :: Scenario.t()
  def router_oscillation_scenario(opts \\ []) do
    %Scenario{
      id: "router_oscillation_#{System.unique_integer([:positive])}",
      type: :load,
      description: "Router oscillation stress testing (1000+ req/sec)",
      severity: Keyword.get(opts, :severity, :high),
      duration_seconds: Keyword.get(opts, :duration, 600),
      execute_fn: fn ->
        generate_request_load(Keyword.get(opts, :requests_per_second, 1000))
      end,
      cleanup_fn: fn ->
        stop_request_load()
      end
    }
  end

  @doc """
  Concurrent agent scenario - spawns many concurrent agent processes.
  """
  @spec concurrent_agent_scenario(keyword()) :: Scenario.t()
  def concurrent_agent_scenario(opts \\ []) do
    %Scenario{
      id: "concurrent_agents_#{System.unique_integer([:positive])}",
      type: :load,
      description: "Concurrent agent coordination load testing",
      severity: Keyword.get(opts, :severity, :medium),
      duration_seconds: Keyword.get(opts, :duration, 300),
      execute_fn: fn ->
        spawn_concurrent_agents(Keyword.get(opts, :agent_count, 100))
      end,
      cleanup_fn: fn ->
        cleanup_concurrent_agents()
      end
    }
  end

  @doc """
  Memory pressure scenario - allocates large amounts of memory.
  """
  @spec memory_pressure_scenario(keyword()) :: Scenario.t()
  def memory_pressure_scenario(opts \\ []) do
    %Scenario{
      id: "memory_pressure_#{System.unique_integer([:positive])}",
      type: :load,
      description: "Memory pressure and garbage collection testing",
      severity: Keyword.get(opts, :severity, :high),
      duration_seconds: Keyword.get(opts, :duration, 180),
      execute_fn: fn ->
        apply_memory_pressure(Keyword.get(opts, :memory_mb, 512))
      end,
      cleanup_fn: fn ->
        release_memory_pressure()
      end
    }
  end

  @doc """
  CPU saturation scenario - generates high CPU load.
  """
  @spec cpu_saturation_scenario(keyword()) :: Scenario.t()
  def cpu_saturation_scenario(opts \\ []) do
    %Scenario{
      id: "cpu_saturation_#{System.unique_integer([:positive])}",
      type: :load,
      description: "CPU saturation testing",
      severity: Keyword.get(opts, :severity, :medium),
      duration_seconds: Keyword.get(opts, :duration, 120),
      execute_fn: fn ->
        saturate_cpu(Keyword.get(opts, :cpu_percent, 80))
      end,
      cleanup_fn: fn ->
        stop_cpu_saturation()
      end
    }
  end

  @doc """
  Process crash scenario - kills random processes to test supervision.
  """
  @spec process_crash_scenario(keyword()) :: Scenario.t()
  def process_crash_scenario(opts \\ []) do
    %Scenario{
      id: "process_crash_#{System.unique_integer([:positive])}",
      type: :chaos,
      description: "Random process crashes and supervision recovery",
      severity: Keyword.get(opts, :severity, :high),
      duration_seconds: Keyword.get(opts, :duration, 300),
      execute_fn: fn ->
        inject_process_crashes(Keyword.get(opts, :crash_rate, 0.1))
      end,
      cleanup_fn: fn ->
        stop_process_crash_injection()
      end
    }
  end

  # GenServer Implementation

  defmodule State do
    @moduledoc false
    defstruct running_scenarios: %{}, completed_scenarios: []

    @type t :: %__MODULE__{
            running_scenarios: %{String.t() => Scenario.t()},
            completed_scenarios: [Scenario.t()]
          }
  end

  @impl true
  def init(_opts) do
    # Create ETS table for chaos configuration if it doesn't exist
    case :ets.whereis(:chaos_config) do
      :undefined ->
        :ets.new(:chaos_config, [:set, :public, :named_table, read_concurrency: true])
        Logger.info("[Scenarios] Created :chaos_config ETS table")

      _table ->
        Logger.debug("[Scenarios] :chaos_config ETS table already exists")
    end

    {:ok, %State{}}
  end

  @impl true
  def handle_call({:execute_scenario, scenario}, _from, state) do
    Logger.info("[Scenarios] Starting scenario: #{scenario.id} - #{scenario.description}")

    # Start scenario execution in background
    updated_scenario = %{scenario | status: :running, started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}

    Task.start(fn ->
      execute_scenario_async(updated_scenario)
    end)

    new_state = %{
      state
      | running_scenarios: Map.put(state.running_scenarios, scenario.id, updated_scenario)
    }

    {:reply, {:ok, updated_scenario}, new_state}
  end

  @impl true
  def handle_call(:get_running_scenarios, _from, state) do
    scenarios = Map.values(state.running_scenarios)
    {:reply, {:ok, scenarios}, state}
  end

  @impl true
  def handle_cast({:stop_scenario, scenario_id}, state) do
    case Map.get(state.running_scenarios, scenario_id) do
      nil ->
        {:noreply, state}

      scenario ->
        Logger.info("[Scenarios] Stopping scenario: #{scenario_id}")

        if scenario.cleanup_fn do
          scenario.cleanup_fn.()
        end

        new_state = %{
          state
          | running_scenarios: Map.delete(state.running_scenarios, scenario_id)
        }

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:scenario_complete, scenario_id, result}, state) do
    case Map.get(state.running_scenarios, scenario_id) do
      nil ->
        {:noreply, state}

      scenario ->
        completed_scenario = %{
          scenario
          | status: :completed,
            completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            metrics: result
        }

        new_state = %{
          state
          | running_scenarios: Map.delete(state.running_scenarios, scenario_id),
            completed_scenarios: [completed_scenario | state.completed_scenarios]
        }

        {:noreply, new_state}
    end
  end

  # Private Functions

  defp execute_scenario_async(scenario) do
    try do
      result = scenario.execute_fn.()

      # Non-blocking duration wait using receive/after
      if scenario.duration_seconds do
        receive do
          :cancel -> :cancelled
        after
          scenario.duration_seconds * 1000 -> :timeout
        end
      end

      # Cleanup
      if scenario.cleanup_fn do
        scenario.cleanup_fn.()
      end

      send(__MODULE__, {:scenario_complete, scenario.id, result})
    rescue
      e ->
        Logger.error(
          "[Scenarios] Scenario #{scenario.id} failed: #{Exception.message(e)}"
        )

        send(
          __MODULE__,
          {:scenario_complete, scenario.id, %{error: Exception.message(e)}}
        )
    end
  end

  # Injection Functions (Stubs - to be implemented)

  defp inject_mcp_latency(latency_ms) do
    Logger.info("[Scenarios] Injecting MCP latency: #{latency_ms}ms")

    # Set process dictionary flag for MCP latency injection
    # MCP connector will check this and add artificial delay
    Process.put(:mcp_chaos_latency_ms, latency_ms)

    # Also store in ETS for cross-process access
    :ets.insert(:chaos_config, {:mcp_latency_ms, latency_ms, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)})

    Logger.info("[Scenarios] MCP latency injection active: #{latency_ms}ms")
    %{latency_injected: latency_ms, method: "process_dictionary_and_ets"}
  end

  defp clear_mcp_latency_injection do
    Logger.info("[Scenarios] Clearing MCP latency injection")

    # Clear process dictionary
    Process.delete(:mcp_chaos_latency_ms)

    # Clear ETS
    :ets.delete(:chaos_config, :mcp_latency_ms)

    Logger.info("[Scenarios] MCP latency injection cleared")
    :ok
  end

  defp simulate_redis_failure(failure_rate) do
    Logger.info("[Scenarios] Simulating Redis failures at #{failure_rate * 100}% rate")

    # Set failure rate in ETS for Redis wrapper to check
    :ets.insert(:chaos_config, {:redis_failure_rate, failure_rate, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)})

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic, :chaos, :redis_failure, :injected],
      %{failure_rate: failure_rate},
      %{timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
    )

    Logger.info("[Scenarios] Redis failure injection active: #{failure_rate * 100}% failure rate")
    %{failure_rate: failure_rate, method: "probabilistic_failure"}
  end

  defp restore_redis_connection do
    Logger.info("[Scenarios] Restoring Redis connection")

    # Clear failure rate
    :ets.delete(:chaos_config, :redis_failure_rate)

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic, :chaos, :redis_failure, :cleared],
      %{},
      %{timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
    )

    Logger.info("[Scenarios] Redis connection restored")
    :ok
  end

  defp inject_stripe_webhook_failures(error_rate) do
    Logger.info(
      "[Scenarios] Injecting Stripe webhook failures at #{error_rate * 100}% rate"
    )

    # Set error rate in ETS for Stripe webhook controller to check
    :ets.insert(:chaos_config, {:stripe_webhook_error_rate, error_rate, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)})

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic, :chaos, :stripe_webhook, :injected],
      %{error_rate: error_rate},
      %{timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
    )

    Logger.info(
      "[Scenarios] Stripe webhook failure injection active: #{error_rate * 100}% error rate"
    )

    %{error_rate: error_rate, method: "probabilistic_5xx_errors"}
  end

  defp clear_stripe_webhook_failures do
    Logger.info("[Scenarios] Clearing Stripe webhook failures")

    # Clear error rate
    :ets.delete(:chaos_config, :stripe_webhook_error_rate)

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic, :chaos, :stripe_webhook, :cleared],
      %{},
      %{timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
    )

    Logger.info("[Scenarios] Stripe webhook failures cleared")
    :ok
  end

  defp exhaust_database_pool(pool_size) do
    Logger.info("[Scenarios] Exhausting database pool (size: #{pool_size})")

    # Spawn processes that hold database connections without releasing
    connection_holders =
      Enum.map(1..pool_size, fn i ->
        Task.async(fn ->
          case Prismatic.Repo.transaction(fn ->
                 # Hold connection open with non-blocking receive/after
                 receive do
                   :release -> :ok
                 after
                   :timer.seconds(600) -> :timeout
                 end
               end) do
            {:ok, _} ->
              {:ok, i}

            {:error, reason} ->
              Logger.warning("[Scenarios] Failed to hold DB connection #{i}: #{inspect(reason)}")
              {:error, i, reason}
          end
        end)
      end)

    # Store task refs for cleanup
    :ets.insert(:chaos_config, {:db_pool_exhaustion_tasks, connection_holders})

    Logger.info("[Scenarios] Database pool exhaustion active: #{pool_size} connections held")

    %{
      pool_size: pool_size,
      connections_held: length(connection_holders),
      method: "long_running_transactions"
    }
  end

  defp release_database_connections do
    Logger.info("[Scenarios] Releasing database connections")

    # Kill all connection-holding tasks
    case :ets.lookup(:chaos_config, :db_pool_exhaustion_tasks) do
      [{:db_pool_exhaustion_tasks, tasks}] ->
        Enum.each(tasks, fn task ->
          Task.shutdown(task, :brutal_kill)
        end)

        :ets.delete(:chaos_config, :db_pool_exhaustion_tasks)
        Logger.info("[Scenarios] Released #{length(tasks)} database connections")

      [] ->
        Logger.debug("[Scenarios] No database connections to release")
    end

    :ok
  end

  defp generate_request_load(rps) do
    Logger.info("[Scenarios] Generating request load: #{rps} req/sec")

    # Spawn load generator process
    load_generator =
      Task.async(fn ->
        interval_ms = div(1000, rps)

        Stream.repeatedly(fn ->
          # Send HTTP request to health endpoint (low impact)
          result =
            case Finch.build(:get, "http://localhost:4000/api/health")
                 |> Finch.request(Prismatic.Finch) do
              {:ok, _response} ->
                :ok

              {:error, reason} ->
                Logger.debug("[Scenarios] Load request failed: #{inspect(reason)}")
                :error
            end

          # Responsive rate limiting with zero blocking
          # Supports dynamic rate adjustment via messages
          receive do
            {:update_rate, new_rps} ->
              Logger.debug("[Scenarios] Updated rate: #{new_rps} req/sec")
              # Return with updated interval (would need state management for full impl)
              result

            :stop ->
              Logger.info("[Scenarios] Load generator stopped via message")
              :stopped
          after
            interval_ms ->
              result
          end
        end)
        |> Stream.take_while(fn result ->
          # Stop if message-based termination
          if result == :stopped do
            false
          else
            # Check if should continue via ETS flag
            case :ets.lookup(:chaos_config, :request_load_active) do
              [{:request_load_active, true}] -> true
              _ -> false
            end
          end
        end)
        |> Enum.to_list()
      end)

    # Mark as active
    :ets.insert(:chaos_config, {:request_load_active, true})
    :ets.insert(:chaos_config, {:request_load_task, load_generator})

    Logger.info("[Scenarios] Request load generator active: #{rps} req/sec")
    %{requests_per_second: rps, method: "finch_http_requests"}
  end

  defp stop_request_load do
    Logger.info("[Scenarios] Stopping request load")

    # Deactivate
    :ets.insert(:chaos_config, {:request_load_active, false})

    # Kill task
    case :ets.lookup(:chaos_config, :request_load_task) do
      [{:request_load_task, task}] ->
        Task.shutdown(task, :brutal_kill)
        :ets.delete(:chaos_config, :request_load_task)

      [] ->
        :ok
    end

    Logger.info("[Scenarios] Request load stopped")
    :ok
  end

  defp spawn_concurrent_agents(count) do
    Logger.info("[Scenarios] Spawning #{count} concurrent agents")

    # Spawn mock agent processes
    agent_pids =
      Enum.map(1..count, fn i ->
        spawn(fn ->
          # Simulate agent work
          agent_loop(i)
        end)
      end)

    # Store PIDs for cleanup
    :ets.insert(:chaos_config, {:concurrent_agent_pids, agent_pids})

    Logger.info("[Scenarios] Spawned #{length(agent_pids)} concurrent agents")
    %{agent_count: length(agent_pids), method: "spawned_processes"}
  end

  defp cleanup_concurrent_agents do
    Logger.info("[Scenarios] Cleaning up concurrent agents")

    case :ets.lookup(:chaos_config, :concurrent_agent_pids) do
      [{:concurrent_agent_pids, pids}] ->
        Enum.each(pids, fn pid ->
          if Process.alive?(pid) do
            Process.exit(pid, :kill)
          end
        end)

        :ets.delete(:chaos_config, :concurrent_agent_pids)
        Logger.info("[Scenarios] Cleaned up #{length(pids)} concurrent agents")

      [] ->
        Logger.debug("[Scenarios] No concurrent agents to clean up")
    end

    :ok
  end

  # Mock agent work loop
  defp agent_loop(id) do
    receive do
      :stop -> :ok
    after
      1000 ->
        # Simulate periodic work
        Logger.debug("[ChaosAgent-#{id}] Working...")
        agent_loop(id)
    end
  end

  defp apply_memory_pressure(memory_mb) do
    Logger.info("[Scenarios] Applying memory pressure: #{memory_mb}MB")

    # Allocate large binaries to consume memory
    binary_size = memory_mb * 1024 * 1024
    large_binary = :crypto.strong_rand_bytes(binary_size)

    # Store in process dictionary to keep in memory
    Process.put(:chaos_memory_pressure, large_binary)

    # Also spawn a process to hold additional memory
    memory_holder =
      spawn(fn ->
        extra_binary = :crypto.strong_rand_bytes(div(binary_size, 2))

        receive do
          :release -> :ok
        after
          :timer.minutes(10) -> :ok
        end

        # Reference binary to prevent GC
        byte_size(extra_binary)
      end)

    :ets.insert(:chaos_config, {:memory_pressure_holder, memory_holder})

    Logger.info("[Scenarios] Memory pressure applied: #{memory_mb}MB allocated")
    %{memory_mb: memory_mb, method: "large_binary_allocation"}
  end

  defp release_memory_pressure do
    Logger.info("[Scenarios] Releasing memory pressure")

    # Clear process dictionary
    Process.delete(:chaos_memory_pressure)

    # Kill memory holder process
    case :ets.lookup(:chaos_config, :memory_pressure_holder) do
      [{:memory_pressure_holder, pid}] ->
        if Process.alive?(pid) do
          send(pid, :release)
        end

        :ets.delete(:chaos_config, :memory_pressure_holder)

      [] ->
        :ok
    end

    # Force garbage collection
    :erlang.garbage_collect()

    Logger.info("[Scenarios] Memory pressure released")
    :ok
  end

  defp saturate_cpu(cpu_percent) do
    Logger.info("[Scenarios] Saturating CPU: #{cpu_percent}%")

    # Calculate number of schedulers to saturate
    num_schedulers = :erlang.system_info(:schedulers)
    num_workers = round(num_schedulers * cpu_percent / 100)

    # Spawn CPU-intensive worker processes
    cpu_workers =
      Enum.map(1..num_workers, fn i ->
        spawn(fn ->
          cpu_intensive_loop(i)
        end)
      end)

    :ets.insert(:chaos_config, {:cpu_saturation_workers, cpu_workers})

    Logger.info(
      "[Scenarios] CPU saturation active: #{num_workers}/#{num_schedulers} schedulers (~#{cpu_percent}%)"
    )

    %{
      cpu_percent: cpu_percent,
      workers_spawned: num_workers,
      total_schedulers: num_schedulers,
      method: "hash_computation_loops"
    }
  end

  defp stop_cpu_saturation do
    Logger.info("[Scenarios] Stopping CPU saturation")

    case :ets.lookup(:chaos_config, :cpu_saturation_workers) do
      [{:cpu_saturation_workers, pids}] ->
        Enum.each(pids, fn pid ->
          if Process.alive?(pid) do
            Process.exit(pid, :kill)
          end
        end)

        :ets.delete(:chaos_config, :cpu_saturation_workers)
        Logger.info("[Scenarios] Stopped #{length(pids)} CPU workers")

      [] ->
        Logger.debug("[Scenarios] No CPU workers to stop")
    end

    :ok
  end

  # CPU-intensive loop for saturation testing
  defp cpu_intensive_loop(worker_id) do
    receive do
      :stop -> :ok
    after
      0 ->
        # Perform CPU-intensive computation (SHA256 hashing)
        _hash = :crypto.hash(:sha256, "chaos_engineering_cpu_load_#{worker_id}")
        cpu_intensive_loop(worker_id)
    end
  end

  defp inject_process_crashes(crash_rate) do
    Logger.info("[Scenarios] Injecting process crashes at #{crash_rate * 100}% rate")

    # Spawn process that periodically kills supervised processes
    crash_injector =
      Task.async(fn ->
        crash_injection_loop(crash_rate)
      end)

    :ets.insert(:chaos_config, {:process_crash_injector, crash_injector})
    :ets.insert(:chaos_config, {:process_crash_active, true})

    Logger.info("[Scenarios] Process crash injection active: #{crash_rate * 100}% rate")
    %{crash_rate: crash_rate, method: "supervised_process_termination"}
  end

  defp stop_process_crash_injection do
    Logger.info("[Scenarios] Stopping process crash injection")

    # Deactivate
    :ets.insert(:chaos_config, {:process_crash_active, false})

    # Kill crash injector task
    case :ets.lookup(:chaos_config, :process_crash_injector) do
      [{:process_crash_injector, task}] ->
        Task.shutdown(task, :brutal_kill)
        :ets.delete(:chaos_config, :process_crash_injector)

      [] ->
        :ok
    end

    Logger.info("[Scenarios] Process crash injection stopped")
    :ok
  end

  # Crash injection loop
  defp crash_injection_loop(crash_rate) do
    # Check if still active
    case :ets.lookup(:chaos_config, :process_crash_active) do
      [{:process_crash_active, true}] ->
        # Randomly decide whether to crash a process
        if :rand.uniform() < crash_rate do
          # Find supervised processes (GenServers)
          supervised_processes = find_supervised_processes()

          if supervised_processes != [] do
            # Pick random process
            target_pid = Enum.random(supervised_processes)

            Logger.warning(
              "[Scenarios] Crashing supervised process: #{inspect(target_pid)}"
            )

            # Kill process (supervisor will restart it)
            Process.exit(target_pid, :kill)
          end
        end

        # Non-blocking wait before next iteration
        receive do
          :stop -> :ok
        after
          1000 -> crash_injection_loop(crash_rate)
        end

      _ ->
        # Injection stopped
        :ok
    end
  end

  # Find supervised GenServer processes (excluding critical ones)
  defp find_supervised_processes do
    Process.list()
    |> Enum.filter(fn pid ->
      case Process.info(pid, :registered_name) do
        {:registered_name, name} when is_atom(name) ->
          # Exclude critical processes
          name_str = Atom.to_string(name)

          not String.contains?(name_str, ["Repo", "PubSub", "Endpoint", "Supervisor"]) and
            String.contains?(name_str, ["Agent", "Worker", "Cache"])

        _ ->
          false
      end
    end)
  end
end


