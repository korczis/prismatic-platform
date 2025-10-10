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

  require Logger
  alias Prismatic.Agents.Registry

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
    try do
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
        if length(response_times) > 0 do
          Enum.sum(response_times) / length(response_times)
        else
          nil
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
        timestamp: DateTime.utc_now()
      }

      {:ok, metrics}
    rescue
      error ->
        Logger.error("Failed to collect agent metrics: #{inspect(error)}")
        {:error, {:collection_failed, error}}
    end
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
    rescue
      error ->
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
    try do
      case Registry.get_agent(agent_id) do
        {:ok, agent_spec} ->
          health = perform_health_check(agent_spec)
          {:ok, health}

        {:error, :not_found} ->
          {:error, :agent_not_found}
      end
    rescue
      error ->
        Logger.error("Failed to check agent health for #{agent_id}: #{inspect(error)}")
        {:error, {:health_check_failed, error}}
    end
  end

  # Private functions

  defp get_registry_stats do
    try do
      # Get memory usage of agent registry
      registry_info = Process.info(Process.whereis(Prismatic.Agents.Registry) || self())

      memory_bytes = if registry_info, do: registry_info[:memory] || 0, else: 0

      %{
        memory_mb: Float.round(memory_bytes / 1_048_576, 2),
        process_count: count_agent_processes()
      }
    rescue
      _ ->
        %{memory_mb: 0.0, process_count: 0}
    end
  end

  defp count_agent_processes do
    Process.list()
    |> Enum.count(fn pid ->
      case Process.info(pid, :dictionary) do
        {:dictionary, dict} ->
          case Keyword.get(dict, :"$initial_call") do
            {Prismatic.Agents.Agent, _, _} -> true
            _ -> false
          end
        _ -> false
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
    try do
      # Try to get from agent state
      case GenServer.call(pid, :get_last_activity, 1000) do
        {:ok, timestamp} -> timestamp
        _ -> DateTime.utc_now()
      end
    rescue
      _ ->
        # Fallback to process start time
        case Process.info(pid, :start_time) do
          {:_start_time, _start_time} ->
            # Convert Erlang timestamp to DateTime (rough approximation)
            DateTime.utc_now()
          _ ->
            nil
        end
    end
  end

  defp get_last_seen(_agent_id, _pid), do: nil

  defp determine_health_status(:online, process_info, last_seen) do
    cond do
      is_nil(last_seen) -> :unhealthy
      DateTime.diff(DateTime.utc_now(), last_seen) > 300 -> :degraded  # 5 minutes
      get_message_queue_len(process_info) > 100 -> :degraded
      true -> :healthy
    end
  end

  defp determine_health_status(:offline, _process_info, _last_seen), do: :unhealthy
  defp determine_health_status(:error, _process_info, _last_seen), do: :unhealthy

  defp get_agent_capabilities(module) when is_atom(module) do
    try do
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
    rescue
      _ -> [:unknown]
    end
  end

  defp get_response_time(pid) when is_pid(pid) do
    try do
      start_time = :erlang.monotonic_time(:microsecond)
      case GenServer.call(pid, :ping, 1000) do
        :pong ->
          end_time = :erlang.monotonic_time(:microsecond)
          div(end_time - start_time, 1000)  # Convert to milliseconds
        _ ->
          nil
      end
    rescue
      _ -> nil
    end
  end

  defp get_response_time(_pid), do: nil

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
      last_check: DateTime.utc_now(),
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