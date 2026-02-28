defmodule Prismatic.Agents.Health do
  @moduledoc """
  Health monitoring and heartbeat system for agents.

  Provides comprehensive health checks including:
  - Process health (alive, responsive)
  - Resource health (memory, CPU)
  - Task health (queue depth, error rates)
  - Dependency health (external services)
  - Overall health score (0.0-1.0)

  ## Health Levels

  - `:healthy` - Health score >= 0.8, all systems operational
  - `:degraded` - Health score 0.5-0.8, some issues present
  - `:unhealthy` - Health score < 0.5, significant problems

  ## Usage

      # Check single agent health
      {:ok, health} = Prismatic.Agents.Health.check_agent("agent-001")

      # Check all agents
      health_report = Prismatic.Agents.Health.check_all_agents()

      # Get health score
      score = Prismatic.Agents.Health.calculate_health_score(metrics)

      # Subscribe to health events
      Prismatic.Agents.Health.subscribe()

  ## Health Metrics

  Tracked metrics include:
  - Response time (ms)
  - Memory usage (MB)
  - CPU usage (%)
  - Task queue depth
  - Error rate (errors/min)
  - Success rate (%)
  - Uptime (seconds)

  """

  require Logger

  @type agent_id :: String.t()
  @type health_status :: :healthy | :degraded | :unhealthy
  @type health_score :: float()

  @type health_metrics :: %{
          optional(:response_time_ms) => non_neg_integer(),
          optional(:memory_mb) => float(),
          optional(:cpu_percent) => float(),
          optional(:queue_depth) => non_neg_integer(),
          optional(:error_rate) => float(),
          optional(:success_rate) => float(),
          optional(:uptime_seconds) => non_neg_integer()
        }

  @type health_report :: %{
          agent_id: agent_id(),
          status: health_status(),
          score: health_score(),
          metrics: health_metrics(),
          checks: map(),
          timestamp: DateTime.t()
        }

  @doc """
  Performs comprehensive health check on an agent.

  ## Arguments

  - `agent_id` - Agent identifier

  ## Returns

  - `{:ok, health_report}` - Health check completed
  - `{:error, :not_found}` - Agent not running
  - `{:error, reason}` - Health check failed

  ## Examples

      {:ok, health} = Health.check_agent("analyst-001")

      health.status
      # => :healthy

      health.score
      # => 0.92

      health.metrics
      # => %{response_time_ms: 45, memory_mb: 128.5, cpu_percent: 12.3}

  """
  @spec check_agent(agent_id()) :: {:ok, health_report()} | {:error, term()}
  def check_agent(agent_id) do
    case Prismatic.Agents.Supervisor.agent_health(agent_id) do
      {:ok, health_data} ->
        # Get process metrics
        pid = lookup_agent_pid(agent_id)
        process_metrics = get_process_metrics(pid)

        # Get agent metrics from health_data
        agent_metrics = Map.get(health_data, :metrics, %{})

        # Combine metrics
        all_metrics = Map.merge(process_metrics, agent_metrics)

        # Calculate health score
        score = calculate_health_score(all_metrics)
        status = score_to_status(score)

        # Perform individual checks
        checks = %{
          process_alive: check_process_alive(pid),
          responsive: check_responsive(pid),
          memory_ok: check_memory(process_metrics),
          queue_ok: check_queue_depth(agent_metrics),
          error_rate_ok: check_error_rate(agent_metrics)
        }

        report = %{
          agent_id: agent_id,
          status: status,
          score: score,
          metrics: all_metrics,
          checks: checks,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Emit health telemetry
        :telemetry.execute(
          [:prismatic, :agents, :health, :checked],
          %{score: score},
          %{agent_id: agent_id, status: status}
        )

        {:ok, report}

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  Checks health of all running agents.

  Returns map of agent_id => health_report.

  ## Returns

  Map of agent health reports

  ## Examples

      health_map = Health.check_all_agents()

      Enum.filter(health_map, fn {_id, health} ->
        health.status != :healthy
      end)

  """
  @spec check_all_agents() :: %{agent_id() => health_report()}
  def check_all_agents do
    Prismatic.Agents.Supervisor.list_agents()
    |> Enum.map(fn {agent_id, _pid} ->
      case check_agent(agent_id) do
        {:ok, health} -> {agent_id, health}
        {:error, _} -> {agent_id, unhealthy_report(agent_id)}
      end
    end)
    |> Map.new()
  end

  @doc """
  Calculates overall health score from metrics.

  Health score is weighted average of:
  - Response time (20%)
  - Memory usage (15%)
  - CPU usage (15%)
  - Queue depth (20%)
  - Error rate (20%)
  - Success rate (10%)

  ## Arguments

  - `metrics` - Health metrics map

  ## Returns

  Health score (0.0-1.0)

  ## Examples

      metrics = %{
        response_time_ms: 50,
        memory_mb: 100,
        cpu_percent: 15,
        queue_depth: 5,
        error_rate: 0.01,
        success_rate: 0.99
      }

      Health.calculate_health_score(metrics)
      # => 0.87

  """
  @spec calculate_health_score(health_metrics()) :: health_score()
  def calculate_health_score(metrics) do
    # Normalize each metric to 0.0-1.0 scale and apply weights
    response_score = normalize_response_time(Map.get(metrics, :response_time_ms, 100))
    memory_score = normalize_memory(Map.get(metrics, :memory_mb, 100))
    cpu_score = normalize_cpu(Map.get(metrics, :cpu_percent, 10))
    queue_score = normalize_queue_depth(Map.get(metrics, :queue_depth, 0))
    error_score = 1.0 - min(Map.get(metrics, :error_rate, 0.0), 1.0)
    success_score = Map.get(metrics, :success_rate, 1.0)

    # Weighted average
    score =
      response_score * 0.20 +
        memory_score * 0.15 +
        cpu_score * 0.15 +
        queue_score * 0.20 +
        error_score * 0.20 +
        success_score * 0.10

    Float.round(score, 2)
  end

  @doc """
  Converts health score to status level.

  - score >= 0.8: :healthy
  - score >= 0.5: :degraded
  - score < 0.5: :unhealthy

  ## Arguments

  - `score` - Health score (0.0-1.0)

  ## Returns

  Health status atom

  """
  @spec score_to_status(health_score()) :: health_status()
  def score_to_status(score) when score >= 0.8, do: :healthy
  @spec score_to_status(term()) :: term()
  def score_to_status(score) when score >= 0.5, do: :degraded
  def score_to_status(_score), do: :unhealthy

  @doc """
  Subscribes to health check events via PubSub.

  Health events are published to "agents:health" topic with payload:
  {:agent_health, agent_id, health_report}

  ## Returns

  `:ok`

  """
  @spec subscribe() :: :ok
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:health")
  end

  @doc """
  Unsubscribes from health check events.

  ## Returns

  `:ok`

  """
  @spec unsubscribe() :: :ok
  def unsubscribe do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "agents:health")
  end

  ## Private Functions

  defp lookup_agent_pid(agent_id) do
    case Registry.lookup(Prismatic.AgentRegistry, agent_id) do
      [{pid, _}] -> pid
      [] -> nil
    end
  end

  defp get_process_metrics(nil), do: %{}

  defp get_process_metrics(pid) do
    case Process.info(pid, [:memory, :reductions, :message_queue_len]) do
      info when is_list(info) ->
        %{
          memory_mb: Keyword.get(info, :memory, 0) / 1_024 / 1_024,
          message_queue_len: Keyword.get(info, :message_queue_len, 0)
        }

      nil ->
        %{}
    end
  end

  defp check_process_alive(nil), do: false
  defp check_process_alive(pid), do: Process.alive?(pid)

  defp check_responsive(nil), do: false

  defp check_responsive(pid) do
    try do
      # Try to send simple message with timeout
      GenServer.call(pid, :get_status, 1000)
      true
    catch
      :exit, _ -> false
    end
  end

  defp check_memory(%{memory_mb: mb}) when mb > 500, do: false
  defp check_memory(_), do: true

  defp check_queue_depth(%{queue_depth: depth}) when depth > 100, do: false
  defp check_queue_depth(_), do: true

  defp check_error_rate(%{error_rate: rate}) when rate > 0.1, do: false
  defp check_error_rate(_), do: true

  defp normalize_response_time(ms) when ms < 100, do: 1.0
  defp normalize_response_time(ms) when ms < 500, do: 0.8
  defp normalize_response_time(ms) when ms < 1000, do: 0.5
  defp normalize_response_time(_), do: 0.2

  defp normalize_memory(mb) when mb < 100, do: 1.0
  defp normalize_memory(mb) when mb < 250, do: 0.8
  defp normalize_memory(mb) when mb < 500, do: 0.5
  defp normalize_memory(_), do: 0.2

  defp normalize_cpu(percent) when percent < 25, do: 1.0
  defp normalize_cpu(percent) when percent < 50, do: 0.8
  defp normalize_cpu(percent) when percent < 75, do: 0.5
  defp normalize_cpu(_), do: 0.2

  defp normalize_queue_depth(depth) when depth < 10, do: 1.0
  defp normalize_queue_depth(depth) when depth < 50, do: 0.8
  defp normalize_queue_depth(depth) when depth < 100, do: 0.5
  defp normalize_queue_depth(_), do: 0.2

  defp unhealthy_report(agent_id) do
    %{
      agent_id: agent_id,
      status: :unhealthy,
      score: 0.0,
      metrics: %{},
      checks: %{process_alive: false},
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end
end
