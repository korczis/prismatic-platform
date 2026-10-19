defmodule Prismatic.MCP.HealthAggregator do
  @moduledoc """
  Aggregates health information across the MCP infrastructure.

  Provides unified health monitoring, assessment, and recovery recommendations
  for the entire MCP ecosystem including the orchestrator, servers, and system resources.
  """

  use GenServer
  require Logger

  @health_check_interval 30_000
  @cpu_threshold 80.0
  @memory_threshold 85.0

  defstruct [
    :orchestrator_health,
    :servers_health,
    :system_health,
    :overall_health,
    :last_check,
    :recommendations
  ]

  @doc """
  Start the HealthAggregator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get the overall health overview of the entire MCP infrastructure.
  """
  @spec get_health_overview() :: map()
  def get_health_overview do
    GenServer.call(__MODULE__, :get_health_overview, 15_000)
  end

  @doc """
  Check the health of a specific server.
  """
  @spec check_server_health(term()) :: {:ok, map()} | {:error, term()}
  def check_server_health(server_name) do
    GenServer.call(__MODULE__, {:check_server_health, server_name}, 15_000)
  end

  @doc """
  Force an immediate health check across all components.
  """
  @spec force_health_check() :: map()
  def force_health_check do
    GenServer.call(__MODULE__, :force_health_check, 15_000)
  end

  @doc """
  Get health status with minimal overhead for monitoring.
  """
  @spec get_health_status() :: map()
  def get_health_status do
    GenServer.call(__MODULE__, :get_health_status, 15_000)
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    # Schedule periodic health checks
    interval = Keyword.get(opts, :health_check_interval, @health_check_interval)
    Process.send_after(self(), :perform_health_check, interval)

    initial_state = %__MODULE__{
      orchestrator_health: %{status: :unknown, level: :unknown},
      servers_health: %{
        essential: %{healthy: 0, total: 0},
        important: %{healthy: 0, total: 0},
        optional: %{healthy: 0, total: 0}
      },
      system_health: %{cpu: 0, memory: 0, level: :unknown},
      overall_health: %{level: :unknown, score: 0},
      last_check: nil,
      recommendations: []
    }

    {:ok, initial_state}
  end

  @impl true
  def handle_call(:get_health_overview, _from, state) do
    health_overview = %{
      orchestrator: state.orchestrator_health,
      servers: state.servers_health,
      system: state.system_health,
      overall: state.overall_health,
      last_check: state.last_check,
      recommendations: state.recommendations
    }

    {:reply, {:ok, health_overview}, state}
  end

  @impl true
  def handle_call({:check_server_health, server_name}, _from, state) do
    result =
      try do
        case GenServer.call(Prismatic.MCP.ServerManager, {:get_server_status, server_name}, 1_500) do
          {:ok, server_config} ->
            perform_server_health_check(server_name, server_config)

          {:error, reason} ->
            {:error, reason}
        end
      catch
        :exit, {:timeout, _} -> {:error, :server_manager_timeout}
        :exit, reason -> {:error, {:exit, reason}}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:force_health_check, _from, state) do
    new_state = perform_comprehensive_health_check(state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:get_health_status, _from, state) do
    status = %{
      level: state.overall_health.level,
      score: state.overall_health.score,
      last_check: state.last_check
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_info(:perform_health_check, state) do
    # Perform periodic health check
    new_state = perform_comprehensive_health_check(state)

    # Schedule next health check
    Process.send_after(self(), :perform_health_check, @health_check_interval)

    {:noreply, new_state}
  end

  # Why: the comprehensive check shuts down timed-out tasks, and late task replies,
  # :DOWN messages or stray sends would otherwise raise FunctionClauseError and restart
  # the aggregator that every orchestrator health check depends on.
  def handle_info(msg, state) do
    Logger.debug(fn -> "[MCP.HealthAggregator] Ignoring message: #{inspect(msg)}" end)
    {:noreply, state}
  end

  # Private Functions

  defp perform_comprehensive_health_check(state) do
    now = DateTime.utc_now()

    # Run all 3 health checks in parallel instead of sequentially
    tasks = [
      Task.async(fn -> {:orchestrator, check_orchestrator_health()} end),
      Task.async(fn -> {:servers, check_all_servers_health()} end),
      Task.async(fn -> {:system, check_system_health()} end)
    ]

    results =
      tasks
      |> Task.yield_many(8_000)
      |> Enum.map(fn
        {_task, {:ok, result}} ->
          result

        {task, nil} ->
          Task.shutdown(task, :brutal_kill)
          nil

        {_task, {:exit, _}} ->
          nil
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    orchestrator_health =
      Map.get(results, :orchestrator, %{
        status: :unknown,
        level: :degraded,
        message: "Check timed out"
      })

    servers_health =
      Map.get(results, :servers, %{
        essential: %{healthy: 0, total: 0},
        important: %{healthy: 0, total: 0},
        optional: %{healthy: 0, total: 0}
      })

    system_health = Map.get(results, :system, %{cpu: %{usage: 0}, memory: %{usage: 0}})
    servers_health = server_tiers_for(orchestrator_health, servers_health)

    # Calculate overall health
    overall_health = calculate_overall_health(orchestrator_health, servers_health, system_health)

    # Generate recommendations
    recommendations = generate_recommendations(orchestrator_health, servers_health, system_health)

    %{
      state
      | orchestrator_health: orchestrator_health,
        servers_health: servers_health,
        system_health: system_health,
        overall_health: overall_health,
        last_check: now,
        recommendations: recommendations
    }
  end

  @doc """
  Maps an AutoBootOrchestrator phase to a health level.

  `:dormant` maps to `:inactive`, which raises no alarm and no recommendation: since #2089
  auto-boot is opt-in, so a dormant orchestrator is the configured default, not a fault.
  """
  @spec orchestrator_level(atom()) :: :healthy | :warning | :critical | :degraded | :inactive
  def orchestrator_level(:dormant), do: :inactive
  def orchestrator_level(:ready), do: :healthy

  # Why the phase names: the orchestrator's boot phases are :foundation, :priority_servers,
  # :external_servers and :validation, and a failed boot ends in :error. The old mapping
  # listed :starting and :failed, which it never emits, so a booting node read :degraded
  # and a failed boot never read :critical.
  def orchestrator_level(phase)
      when phase in [:foundation, :priority_servers, :external_servers, :validation],
      do: :warning

  def orchestrator_level(:error), do: :critical
  def orchestrator_level(_phase), do: :degraded

  @doc """
  Marks every server tier `:inactive` while the orchestrator is `:inactive` (dormant).

  A dormant orchestrator starts no server (#2089), so configured servers that are not
  running are the configured state, not an outage: without this the essential tier read
  `:critical`, the overall level `:degraded`, and a "Restart failed essential servers"
  recommendation fired on every default node. The healthy/total counts are kept.
  """
  @spec server_tiers_for(map(), map()) :: map()
  def server_tiers_for(%{level: :inactive}, servers_health) do
    Map.new(servers_health, fn {tier, health} -> {tier, Map.put(health, :level, :inactive)} end)
  end

  def server_tiers_for(_orchestrator_health, servers_health), do: servers_health

  defp check_orchestrator_health do
    case Process.whereis(Prismatic.MCP.AutoBootOrchestrator) do
      nil ->
        %{status: :stopped, level: :critical, message: "AutoBootOrchestrator not running"}

      pid ->
        try do
          case GenServer.call(pid, :get_status, 5000) do
            %{phase: phase} = status ->
              %{status: :running, level: orchestrator_level(phase), phase: phase, details: status}

            _ ->
              %{status: :running, level: :degraded, message: "Status unavailable"}
          end
        rescue
          e in [RuntimeError, ArgumentError, ErlangError] ->
            %{
              status: :error,
              level: :unknown,
              message: "Health check failed: #{Exception.message(e)}"
            }
        catch
          :exit, _ ->
            %{status: :running, level: :degraded, message: "Health check timed out"}
        end
    end
  end

  defp check_all_servers_health do
    case Prismatic.MCP.ServerManager.list_servers() do
      servers when is_list(servers) ->
        # Group servers by priority
        essential_servers = Enum.filter(servers, &essential_server?(&1.name))
        important_servers = Enum.filter(servers, &important_server?(&1.name))
        optional_servers = Enum.filter(servers, &optional_server?(&1.name))

        %{
          essential: calculate_tier_health(essential_servers),
          important: calculate_tier_health(important_servers),
          optional: calculate_tier_health(optional_servers)
        }

      _ ->
        %{
          essential: %{healthy: 0, total: 0, level: :critical},
          important: %{healthy: 0, total: 0, level: :unknown},
          optional: %{healthy: 0, total: 0, level: :unknown}
        }
    end
  end

  defp calculate_tier_health(servers) do
    total = length(servers)
    healthy = Enum.count(servers, &(&1.status == :running))

    level =
      cond do
        total == 0 -> :unknown
        healthy == total -> :healthy
        healthy >= total * 0.8 -> :warning
        healthy >= total * 0.5 -> :degraded
        true -> :critical
      end

    %{
      healthy: healthy,
      total: total,
      level: level,
      ratio: if(total > 0, do: healthy / total, else: 0.0)
    }
  end

  defp essential_server?(server_name) do
    essential_servers = ["prismatic-mcp", "context7", "filesystem", "github"]
    server_name in essential_servers
  end

  defp important_server?(server_name) do
    important_servers = ["postgres", "redis", "docker", "prismatic-agents"]
    server_name in important_servers
  end

  defp optional_server?(server_name) do
    # If not essential or important, it's optional
    not essential_server?(server_name) and not important_server?(server_name)
  end

  defp check_system_health do
    cpu_result = get_cpu_usage()
    memory_usage = get_memory_usage()

    # Handle {:error, :cpu_unavailable} from get_cpu_usage/0
    cpu_usage =
      case cpu_result do
        {:error, _} -> 0.0
        value when is_number(value) -> value
      end

    level =
      cond do
        cpu_result == {:error, :cpu_unavailable} -> :degraded
        cpu_usage > @cpu_threshold or memory_usage > @memory_threshold -> :critical
        cpu_usage > @cpu_threshold * 0.8 or memory_usage > @memory_threshold * 0.8 -> :degraded
        cpu_usage > @cpu_threshold * 0.6 or memory_usage > @memory_threshold * 0.6 -> :warning
        true -> :healthy
      end

    %{
      cpu: cpu_usage,
      memory: memory_usage,
      level: level
    }
  end

  defp get_cpu_usage do
    if function_exported?(:cpu_sup, :avg1, 0) do
      case apply(:cpu_sup, :avg1, []) do
        load when is_number(load) ->
          # Convert load average to percentage (approximate)
          min(load * 100 / System.schedulers_online(), 100.0)

        _ ->
          0.0
      end
    else
      0.0
    end
  rescue
    e in [RuntimeError, ArgumentError, ErlangError, UndefinedFunctionError] ->
      Logger.debug("CPU usage unavailable: #{Exception.message(e)}")
      {:error, :cpu_unavailable}
  end

  defp get_memory_usage do
    if function_exported?(:memsup, :get_system_memory_data, 0) do
      memory_info = apply(:memsup, :get_system_memory_data, [])
      total = Keyword.get(memory_info, :total_memory, 1)
      free = Keyword.get(memory_info, :free_memory, 0)
      used = total - free
      used / total * 100
    else
      get_fallback_memory_usage()
    end
  rescue
    e in [RuntimeError, ArgumentError, ErlangError, UndefinedFunctionError] ->
      Logger.debug("Memory usage via memsup unavailable: #{Exception.message(e)}")
      get_fallback_memory_usage()
  end

  defp get_fallback_memory_usage do
    # Fallback calculation using erlang memory
    memory = :erlang.memory()
    total = Keyword.get(memory, :total, 1)
    processes = Keyword.get(memory, :processes, 0)
    system = Keyword.get(memory, :system, 0)
    used = processes + system
    used / total * 100
  end

  defp calculate_overall_health(orchestrator_health, servers_health, system_health) do
    # Weight different components
    orchestrator_weight = 0.3
    servers_weight = 0.5
    system_weight = 0.2

    # Convert health levels to scores (0-100)
    orchestrator_score = health_level_to_score(orchestrator_health.level)
    servers_score = calculate_servers_score(servers_health)
    system_score = health_level_to_score(system_health.level)

    # Calculate weighted average
    overall_score =
      orchestrator_score * orchestrator_weight +
        servers_score * servers_weight +
        system_score * system_weight

    # Convert score back to level
    overall_level = score_to_health_level(overall_score)

    %{
      score: round(overall_score),
      level: overall_level
    }
  end

  defp calculate_servers_score(servers_health) do
    essential_score = health_level_to_score(servers_health.essential.level)
    important_score = health_level_to_score(servers_health.important.level)
    optional_score = health_level_to_score(servers_health.optional.level)

    # Essential servers have the most weight
    essential_score * 0.6 + important_score * 0.3 + optional_score * 0.1
  end

  defp health_level_to_score(level) do
    case level do
      :healthy -> 100
      # A dormant orchestrator is configuration (opt-in auto-boot), not lost health.
      :inactive -> 100
      :warning -> 75
      :degraded -> 50
      :critical -> 25
      _ -> 0
    end
  end

  defp score_to_health_level(score) do
    cond do
      score >= 90 -> :healthy
      score >= 70 -> :warning
      score >= 50 -> :degraded
      score >= 25 -> :critical
      true -> :critical
    end
  end

  defp generate_recommendations(orchestrator_health, servers_health, system_health) do
    recommendations = []

    # Orchestrator recommendations
    recommendations =
      case orchestrator_health.level do
        :critical ->
          [
            %{
              priority: :critical,
              component: :orchestrator,
              issue: "AutoBootOrchestrator not running",
              action: "Start AutoBootOrchestrator process",
              command: "mix mcp.autoboot start"
            }
            | recommendations
          ]

        :degraded ->
          [
            %{
              priority: :high,
              component: :orchestrator,
              issue: "AutoBootOrchestrator in degraded state",
              action: "Check orchestrator logs and restart if necessary",
              command: "mix mcp.autoboot status --verbose"
            }
            | recommendations
          ]

        _ ->
          recommendations
      end

    # Servers recommendations
    recommendations = check_servers_recommendations(servers_health, recommendations)

    # System recommendations
    recommendations =
      case system_health.level do
        :critical ->
          [
            %{
              priority: :critical,
              component: :system,
              issue:
                "High resource usage (CPU: #{system_health.cpu}%, Memory: #{system_health.memory}%)",
              action: "Investigate resource usage and optimize processes",
              command: "htop / Activity Monitor"
            }
            | recommendations
          ]

        :degraded ->
          [
            %{
              priority: :medium,
              component: :system,
              issue: "Elevated resource usage",
              action: "Monitor system performance",
              command: "monitor system resources"
            }
            | recommendations
          ]

        _ ->
          recommendations
      end

    # Sort by priority
    Enum.sort_by(recommendations, fn rec ->
      case rec.priority do
        :critical -> 0
        :high -> 1
        :medium -> 2
        :low -> 3
      end
    end)
  end

  defp check_servers_recommendations(servers_health, recommendations) do
    recommendations =
      if servers_health.essential.level in [:critical, :degraded] do
        [
          %{
            priority: :critical,
            component: :servers,
            issue:
              "Essential servers unhealthy (#{servers_health.essential.healthy}/#{servers_health.essential.total})",
            action: "Restart failed essential servers",
            command: "mix mcp.autoboot recover --essential"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if servers_health.important.level in [:critical, :degraded] do
        [
          %{
            priority: :high,
            component: :servers,
            issue:
              "Important servers unhealthy (#{servers_health.important.healthy}/#{servers_health.important.total})",
            action: "Check and restart important servers",
            command: "mix mcp.autoboot recover"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations
  end

  defp perform_server_health_check(server_name, server_config) do
    case Prismatic.MCP.ServerManager.check_server_health(server_name) do
      {:ok, health_data} ->
        {:ok,
         Map.merge(health_data, %{
           server_name: server_name,
           status: server_config.status,
           uptime: server_config.uptime_seconds
         })}

      {:error, reason} ->
        {:error,
         %{
           server_name: server_name,
           status: :unhealthy,
           reason: reason
         }}
    end
  end
end
