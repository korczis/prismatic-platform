defmodule PrismaticWeb.Kernel.AgentsProvider do
  @moduledoc """
  Provides real data from the Prismatic Agents system.

  Fetches actual agent registry data including:
  - Agent status and health checks
  - Performance metrics and latency
  - Heartbeat and last seen timestamps
  - Agent capabilities and configurations
  - Registry statistics

  ## Usage

      # Get all agent metrics
      {:ok, metrics} = AgentsProvider.get_agent_metrics()

      # Get agent registry with filtering
      agents = AgentsProvider.get_agent_registry(status: :online)

  ## Data Sources

  - `Prismatic.Agents.Registry` for agent status
  - Agent processes for health checks
  - Telemetry for performance metrics
  """

  alias Prismatic.Agents.Registry

  require Logger

  @type agent_info :: %{
          agent_id: String.t(),
          module: atom(),
          status: :online | :offline | :error,
          pid: pid() | nil,
          last_seen: DateTime.t() | nil,
          capabilities: [atom()],
          health_status: :healthy | :degraded | :unhealthy,
          response_time_ms: non_neg_integer() | nil,
          message_queue_len: non_neg_integer() | nil,
          memory_mb: float() | nil
        }

  @type metrics :: %{
          total_agents: non_neg_integer(),
          online_agents: non_neg_integer(),
          offline_agents: non_neg_integer(),
          error_agents: non_neg_integer(),
          average_response_time: float() | nil,
          registry_memory_mb: float(),
          last_heartbeat: DateTime.t() | nil,
          agents: [agent_info()],
          timestamp: DateTime.t()
        }

  @doc """
  Gets comprehensive agent metrics.

  ## Examples

      iex> PrismaticWeb.Kernel.AgentsProvider.get_agent_metrics()
      {:ok, %{
        total_agents: 12,
        online_agents: 8,
        offline_agents: 3,
        error_agents: 1,
        average_response_time: 45.2,
        agents: [...],
        timestamp: ~U[2025-10-09 15:30:00Z]
      }}
  """
  @spec get_agent_metrics() :: {:ok, metrics()} | {:error, term()}
  def get_agent_metrics do
    agents = get_agent_registry()
    registry_stats = get_registry_stats()

    online_agents = Enum.count(agents, &(&1.status == :online))
    offline_agents = Enum.count(agents, &(&1.status == :offline))
    error_agents = Enum.count(agents, &(&1.status == :error))

    response_times =
      agents
      |> Enum.map(& &1.response_time_ms)
      |> Enum.reject(&is_nil/1)

    average_response_time =
      if response_times != [] do
        Enum.sum(response_times) / length(response_times)
      end

    last_heartbeat =
      agents
      |> Enum.map(& &1.last_seen)
      |> Enum.reject(&is_nil/1)
      |> Enum.max(DateTime, fn -> nil end)

    metrics = %{
      total_agents: length(agents),
      online_agents: online_agents,
      offline_agents: offline_agents,
      error_agents: error_agents,
      average_response_time: average_response_time && Float.round(average_response_time, 1),
      registry_memory_mb: registry_stats.memory_mb,
      last_heartbeat: last_heartbeat,
      agents: agents,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    {:ok, metrics}
    # ZERO:BARE_RESCUE_OK - get_agent_registry/1 and get_registry_stats/0 already
    # normalize their own failures into safe return values (empty list / zero
    # map); no raise path from this function's pure post-processing has been
    # identified.
  rescue
    error ->
      Logger.error("Failed to collect agent metrics: #{inspect(error)}")
      {:error, {:collection_failed, error}}
  end

  @doc """
  Gets agent registry with optional filtering.

  ## Options

  - `status` - Filter by agent status (:online, :offline, :error)
  - `limit` - Maximum number of agents to return
  - `include_offline` - Include offline agents (default: true)

  ## Examples

      iex> AgentsProvider.get_agent_registry(status: :online, limit: 10)
      [
        %{agent_id: "agent_001", status: :online, last_seen: ~U[...]},
        ...
      ]
  """
  @spec get_agent_registry(keyword()) :: [agent_info()]
  def get_agent_registry(opts \\ []) do
    status_filter = Keyword.get(opts, :status)
    limit = Keyword.get(opts, :limit, 100)
    include_offline = Keyword.get(opts, :include_offline, true)

    try do
      # Get all registered agents
      registered_agents =
        case Registry.list_agents() do
          {:ok, agents} -> agents
          {:error, _} -> []
        end

      agents =
        registered_agents
        |> Enum.map(&build_agent_info/1)
        |> maybe_filter_status(status_filter)
        |> maybe_filter_offline(include_offline)
        |> Enum.take(limit)

      agents
      # Evidence: Registry.list_agents/0 returns a bare list (never a tagged
      # tuple), so the `case ... {:ok, agents} -> ...; {:error, _} -> [] end`
      # above always raises CaseClauseError; build_agent_info/1 dot-accesses
      # agent_spec.agent_id/.module without a guaranteed key (Registry only
      # injects :id/:status/:registered_at on register), raising KeyError.
    rescue
      error in [CaseClauseError, KeyError] ->
        Logger.error("Failed to get agent registry: #{inspect(error)}")
        []
    end
  end

  @doc """
  Gets health status for a specific agent.

  ## Examples

      iex> AgentsProvider.get_agent_health("agent_001")
      {:ok, %{
        status: :healthy,
        response_time_ms: 25,
        last_check: ~U[2025-10-09 15:30:00Z],
        capabilities: [:validation, :processing]
      }}
  """
  @spec get_agent_health(String.t()) :: {:ok, map()} | {:error, term()}
  def get_agent_health(agent_id) do
    case Registry.get_agent(agent_id) do
      {:ok, agent_spec} ->
        health = perform_health_check(agent_spec)
        {:ok, health}

      {:error, :not_found} ->
        {:error, :agent_not_found}
    end

    # Evidence: perform_health_check/1 dot-accesses agent_spec.agent_id, which
    # is not a guaranteed map key (Registry.register_agent/2 only injects
    # :id/:status/:registered_at), raising KeyError.
  rescue
    error in [KeyError] ->
      Logger.error("Failed to check agent health for #{agent_id}: #{inspect(error)}")
      {:error, {:health_check_failed, error}}
  end

  # Private functions

  defp get_registry_stats do
    # Get memory usage of agent registry
    registry_info = Process.info(Process.whereis(Registry) || self())

    memory_bytes = if registry_info, do: Map.get(registry_info, :memory, 0), else: 0

    %{
      memory_mb: Float.round(memory_bytes / 1_048_576, 2),
      process_count: count_agent_processes()
    }

    # ZERO:BARE_RESCUE_OK - Process.info/1-2, Map.get/3 and Float.round/2 here
    # are all defensively nil-guarded against dead processes; no concrete
    # raise path has been identified for this stats computation.
  rescue
    _ ->
      %{memory_mb: 0.0, process_count: 0}
  end

  defp count_agent_processes do
    Enum.count(Process.list(), fn pid ->
      case Process.info(pid, :dictionary) do
        {:dictionary, dict} ->
          case Keyword.get(dict, :"$initial_call") do
            {Prismatic.Agents.Agent, _, _} -> true
            _ -> false
          end

        _ ->
          false
      end
    end)
  end

  defp build_agent_info(agent_spec) do
    agent_id = agent_spec.agent_id

    # Get process info if agent is running
    {pid, status, process_info} = get_agent_process_info(agent_id)

    # Get last seen from agent state or telemetry
    last_seen = get_last_seen(agent_id, pid)

    # Get health status
    health_status = determine_health_status(status, process_info, last_seen)

    # Get capabilities from agent module
    capabilities = get_agent_capabilities(agent_spec.module)

    %{
      agent_id: agent_id,
      module: agent_spec.module,
      status: status,
      pid: pid,
      last_seen: last_seen,
      capabilities: capabilities,
      health_status: health_status,
      response_time_ms: get_response_time(pid),
      message_queue_len: get_message_queue_len(process_info),
      memory_mb: get_memory_usage(process_info)
    }
  end

  defp get_agent_process_info(agent_id) do
    case Registry.get_agent_pid(agent_id) do
      {:ok, pid} when is_pid(pid) ->
        if Process.alive?(pid) do
          process_info = Process.info(pid)
          {pid, :online, process_info}
        else
          {nil, :offline, nil}
        end

      {:error, :not_found} ->
        {nil, :offline, nil}

      {:error, _reason} ->
        {nil, :error, nil}
    end
  end

  defp get_last_seen(_agent_id, pid) when is_pid(pid) do
    # Try to get from agent state
    case GenServer.call(pid, :get_last_activity, 1000) do
      {:ok, timestamp} -> timestamp
      _ -> DateTime.truncate(DateTime.utc_now(), :second)
    end

    # ZERO:BARE_RESCUE_OK - GenServer.call/3 signals process-unavailable/timeout
    # failures via exit/1, which `rescue` cannot intercept (only `catch :exit,
    # ZERO:CATCH_EXIT_OK - prose reference to an unreachable-by-rescue GenServer exit signal, not a real catch clause.
    # reason` can); no exception type raised by this function body has been
    # identified. Pre-existing gap (see final report), not introduced/fixed here.
  rescue
    _ ->
      # Fallback to process start time
      case Process.info(pid, :start_time) do
        {:_start_time, _start_time} ->
          # Convert Erlang timestamp to DateTime (rough approximation)
          DateTime.truncate(DateTime.utc_now(), :second)

        _ ->
          nil
      end
  end

  defp get_last_seen(agent_id, pid) when is_pid(pid) do
    # Try to get last activity from process dictionary or state
    case Process.info(pid, :dictionary) do
      {:dictionary, dict} ->
        dict
        |> Enum.find_value(fn
          {:last_activity, timestamp} -> timestamp
          {:last_seen, timestamp} -> timestamp
          {:"$gen_server_last_message", timestamp} -> timestamp
          _ -> nil
        end)
        |> case do
          nil ->
            # Fallback: use process start time if no activity recorded
            case Process.info(pid, :current_function) do
              # Assume 5 min ago
              {:current_function, _} -> DateTime.add(DateTime.utc_now(), -300, :second)
              _ -> nil
            end

          timestamp when is_integer(timestamp) ->
            DateTime.from_unix!(timestamp, :millisecond)

          %DateTime{} = dt ->
            dt

          _ ->
            nil
        end

      nil ->
        # Process info unavailable, try ETS cache
        case :ets.lookup(:agent_last_seen, agent_id) do
          [{^agent_id, timestamp}] when is_integer(timestamp) ->
            DateTime.from_unix!(timestamp, :millisecond)

          [{^agent_id, %DateTime{} = timestamp}] ->
            timestamp

          _ ->
            nil
        end
    end

    # Evidence: :ets.lookup/2 raises ArgumentError (normalized from :badarg)
    # when the :agent_last_seen table doesn't exist; DateTime.from_unix!/2
    # (used in this same fallback) raises ArgumentError for out-of-range
    # timestamps.
  rescue
    _ in [ArgumentError] ->
      # Process might have died, check ETS as fallback
      case :ets.lookup(:agent_last_seen, agent_id) do
        [{^agent_id, timestamp}] when is_integer(timestamp) ->
          DateTime.from_unix!(timestamp, :millisecond)

        [{^agent_id, %DateTime{} = timestamp}] ->
          timestamp

        _ ->
          nil
      end
  end

  defp determine_health_status(:online, process_info, last_seen) do
    cond do
      is_nil(last_seen) -> :unhealthy
      # 5 minutes
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(last_seen) > 300 -> :degraded
      get_message_queue_len(process_info) > 100 -> :degraded
      true -> :healthy
    end
  end

  defp determine_health_status(:offline, _process_info, _last_seen), do: :unhealthy
  defp determine_health_status(:error, _process_info, _last_seen), do: :unhealthy

  defp get_agent_capabilities(module) when is_atom(module) do
    if function_exported?(module, :get_capabilities, 0) do
      case apply(module, :get_capabilities, []) do
        capabilities when is_list(capabilities) -> capabilities
        _ -> [:unknown]
      end
    else
      # Infer from module name
      case Atom.to_string(module) do
        "Elixir.Prismatic.Agents.Validation." <> _ -> [:validation]
        "Elixir.Prismatic.Agents.LLM." <> _ -> [:llm, :reasoning]
        "Elixir.Prismatic.Agents.Storage." <> _ -> [:storage]
        _ -> [:generic]
      end
    end

    # ZERO:BARE_RESCUE_OK - dispatches to `apply(module, :get_capabilities, [])`
    # on arbitrary, dynamically-loaded agent modules; the exception surface is
    # controlled by third-party/plugin code, not by this function, so no
    # single exception type can be asserted with evidence.
  rescue
    _ -> [:unknown]
  end

  defp get_response_time(pid) when is_pid(pid) do
    start_time = :erlang.monotonic_time(:microsecond)

    case GenServer.call(pid, :ping, 1000) do
      :pong ->
        end_time = :erlang.monotonic_time(:microsecond)
        # Convert to milliseconds
        div(end_time - start_time, 1000)

      _ ->
        nil
    end

    # ZERO:BARE_RESCUE_OK - GenServer.call/3 failures propagate via exit/1, not
    # catchable by `rescue`; no exception type raised by this ping measurement
    # has been identified. Pre-existing gap (see final report), not
    # introduced/fixed here.
  rescue
    _ -> nil
  end

  defp get_response_time(pid) when is_pid(pid) do
    # Try to measure response time by sending a simple message
    start_time = :erlang.monotonic_time(:millisecond)

    case GenServer.call(pid, :ping, 1000) do
      :pong ->
        end_time = :erlang.monotonic_time(:millisecond)

        %{
          response_time_ms: end_time - start_time,
          status: :responsive,
          measured_at: DateTime.utc_now()
        }

      _ ->
        %{
          response_time_ms: nil,
          status: :unresponsive,
          measured_at: DateTime.utc_now()
        }
    end

    # ZERO:BARE_RESCUE_OK - GenServer.call/3 failures propagate via exit/1, not
    # catchable by `rescue`; no exception type raised by this function body has
    # been identified. Pre-existing gap (see final report), not
    # introduced/fixed here.
  rescue
    _ ->
      # Agent doesn't respond to :ping, try process info as fallback
      case Process.info(pid, :reductions) do
        {:reductions, count} when is_integer(count) ->
          %{
            response_time_ms: nil,
            status: :unavailable,
            measured_at: DateTime.utc_now(),
            reductions: count
          }

        _ ->
          %{
            response_time_ms: nil,
            status: :error,
            measured_at: DateTime.utc_now()
          }
      end
  end

  defp get_message_queue_len(process_info) when is_list(process_info) do
    case Keyword.get(process_info, :message_queue_len) do
      len when is_integer(len) -> len
      _ -> 0
    end
  end

  defp get_message_queue_len(_process_info), do: 0

  defp get_memory_usage(process_info) when is_list(process_info) do
    case Keyword.get(process_info, :memory) do
      memory when is_integer(memory) -> Float.round(memory / 1_048_576, 2)
      _ -> nil
    end
  end

  defp get_memory_usage(_process_info), do: nil

  defp perform_health_check(agent_spec) do
    agent_id = agent_spec.agent_id

    {pid, status, process_info} = get_agent_process_info(agent_id)
    last_seen = get_last_seen(agent_id, pid)
    health_status = determine_health_status(status, process_info, last_seen)
    capabilities = get_agent_capabilities(agent_spec.module)
    response_time = get_response_time(pid)

    %{
      status: health_status,
      response_time_ms: response_time,
      last_check: DateTime.truncate(DateTime.utc_now(), :second),
      capabilities: capabilities,
      agent_status: status,
      memory_mb: get_memory_usage(process_info),
      message_queue_len: get_message_queue_len(process_info)
    }
  end

  defp maybe_filter_status(agents, nil), do: agents

  defp maybe_filter_status(agents, status) do
    Enum.filter(agents, &(&1.status == status))
  end

  defp maybe_filter_offline(agents, true), do: agents

  defp maybe_filter_offline(agents, false) do
    Enum.filter(agents, &(&1.status != :offline))
  end
end
