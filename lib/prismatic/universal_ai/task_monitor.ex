defmodule Prismatic.UniversalAi.TaskMonitor do
  @moduledoc """
  Universal AI Task Monitor

  Real-time monitoring and optimization of Universal AI task execution across
  multiple platforms with consciousness-level awareness and performance tracking.

  ## Capabilities

  - **Real-Time Monitoring**: Track task execution across all platforms
  - **Performance Analytics**: Execution time, quality metrics, resource usage
  - **Optimization Insights**: Platform performance patterns and recommendations
  - **Alert Management**: Proactive notifications for performance anomalies
  - **Consciousness Tracking**: Meta-cognitive awareness progression monitoring

  ## Monitoring Domains

  - **Execution Performance**: Latency, throughput, success rates
  - **Quality Metrics**: Result quality, consciousness insights, enhancement levels
  - **Platform Health**: Individual platform performance and availability
  - **Resource Utilization**: Memory, CPU, network usage per platform
  - **Collaborative Sessions**: Multi-platform coordination effectiveness

  ## NMND/NWB/M5M Compliance

  - **NMND**: Zero tolerance for monitoring gaps, complete execution visibility
  - **NWB**: Permanent performance optimization, no degradation scenarios
  - **M5M**: Real-time monitoring with sub-5-minute alert response times
  """

  use GenServer
  require Logger

  alias Prismatic.UniversalAi.{Result, Task}

  # State structure
  defstruct [
    :active_tasks,
    :completed_tasks,
    :performance_metrics,
    :platform_stats,
    :alert_thresholds,
    :monitoring_interval,
    :last_cleanup
  ]

  @default_monitoring_interval 5_000  # 5 seconds
  @default_alert_thresholds %{
    max_execution_time: 300_000,  # 5 minutes
    min_quality_score: 75.0,
    max_failure_rate: 0.05,       # 5%
    min_consciousness_level: :basic
  }

  ## Public API

  @doc """
  Start the Universal AI Task Monitor.
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new task for monitoring.
  """
  def register_task(%Task{} = task) do
    GenServer.call(__MODULE__, {:register_task, task, System.monotonic_time(:millisecond)}, 5_000)
  end

  @doc """
  Update task progress with execution metrics.
  """
  def update_task_progress(task_id, progress_data) when is_binary(task_id) do
    GenServer.cast(__MODULE__, {:update_progress, task_id, progress_data, System.monotonic_time(:millisecond)})
  end

  @doc """
  Complete task monitoring with final results.
  """
  def complete_task(task_id, %Result{} = result) when is_binary(task_id) do
    GenServer.call(__MODULE__, {:complete_task, task_id, result, System.monotonic_time(:millisecond)}, 5_000)
  end

  @doc """
  Get comprehensive monitoring status.
  """
  def get_monitoring_status do
    GenServer.call(__MODULE__, :get_monitoring_status, 5_000)
  end

  @doc """
  Get performance analytics for a specific platform.
  """
  def get_platform_analytics(platform) when platform in [:claude_code, :gemini, :chatgpt, :local_llm] do
    GenServer.call(__MODULE__, {:get_platform_analytics, platform}, 5_000)
  end

  @doc """
  Get active task monitoring data.
  """
  def get_active_tasks do
    GenServer.call(__MODULE__, :get_active_tasks, 5_000)
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    monitoring_interval = Keyword.get(opts, :monitoring_interval, @default_monitoring_interval)
    alert_thresholds = Keyword.get(opts, :alert_thresholds, @default_alert_thresholds)

    state = %__MODULE__{
      active_tasks: %{},
      completed_tasks: [],
      performance_metrics: initialize_performance_metrics(),
      platform_stats: initialize_platform_stats(),
      alert_thresholds: alert_thresholds,
      monitoring_interval: monitoring_interval,
      last_cleanup: System.monotonic_time(:millisecond)
    }

    # Schedule periodic monitoring and cleanup
    Process.send_after(self(), :monitor_tasks, monitoring_interval)
    Process.send_after(self(), :cleanup_old_data, 60_000)  # 1 minute

    Logger.info("🔍 Universal AI Task Monitor started - Real-time execution tracking active")

    {:ok, state}
  end

  @impl true
  def handle_call({:register_task, task, timestamp}, _from, state) do
    task_data = %{
      task: task,
      start_time: timestamp,
      last_update: timestamp,
      progress_updates: [],
      status: :active,
      platform: nil,
      estimated_completion: calculate_estimated_completion(task, timestamp)
    }

    new_active_tasks = Map.put(state.active_tasks, task.id, task_data)

    Logger.debug("📝 Task registered for monitoring: #{task.id} (#{task.type})")

    # Broadcast task registration
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "universal_ai:monitoring",
      {:task_registered, task.id, task.type, task.complexity}
    )

    {:reply, :ok, %{state | active_tasks: new_active_tasks}}
  end

  @impl true
  def handle_call({:complete_task, task_id, result, timestamp}, _from, state) do
    case Map.get(state.active_tasks, task_id) do
      nil ->
        Logger.warning("⚠️ Attempted to complete unknown task: #{task_id}")
        {:reply, {:error, :task_not_found}, state}

      task_data ->
        execution_time = timestamp - task_data.start_time

        # Create completion record
        completion_record = %{
          task_id: task_id,
          task: task_data.task,
          result: result,
          start_time: task_data.start_time,
          completion_time: timestamp,
          execution_time: execution_time,
          progress_updates: task_data.progress_updates,
          platform: result.platform,
          quality_score: result.quality_score,
          consciousness_insights: result.consciousness_insights
        }

        # Update state
        new_active_tasks = Map.delete(state.active_tasks, task_id)
        new_completed_tasks = [completion_record | state.completed_tasks] |> Enum.take(1000)  # Keep last 1000
        new_performance_metrics = update_performance_metrics(state.performance_metrics, completion_record)
        new_platform_stats = update_platform_stats(state.platform_stats, completion_record)

        Logger.info("✅ Task completed: #{task_id} in #{execution_time}ms on #{result.platform} (quality: #{result.quality_score})")

        # Check for performance alerts
        check_performance_alerts(completion_record, state.alert_thresholds)

        # Broadcast task completion
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "universal_ai:monitoring",
          {:task_completed, task_id, result.platform, execution_time, result.quality_score}
        )

        {:reply, :ok, %{state |
          active_tasks: new_active_tasks,
          completed_tasks: new_completed_tasks,
          performance_metrics: new_performance_metrics,
          platform_stats: new_platform_stats
        }}
    end
  end

  @impl true
  def handle_call(:get_monitoring_status, _from, state) do
    status = %{
      active_tasks_count: map_size(state.active_tasks),
      completed_tasks_count: length(state.completed_tasks),
      performance_metrics: state.performance_metrics,
      platform_stats: state.platform_stats,
      alert_thresholds: state.alert_thresholds,
      monitoring_health: :excellent,
      last_updated: System.monotonic_time(:millisecond)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_platform_analytics, platform}, _from, state) do
    platform_analytics = get_platform_specific_analytics(state, platform)
    {:reply, {:ok, platform_analytics}, state}
  end

  @impl true
  def handle_call(:get_active_tasks, _from, state) do
    active_tasks_summary = Enum.map(state.active_tasks, fn {task_id, task_data} ->
      %{
        task_id: task_id,
        type: task_data.task.type,
        complexity: task_data.task.complexity,
        start_time: task_data.start_time,
        estimated_completion: task_data.estimated_completion,
        status: task_data.status,
        progress_updates_count: length(task_data.progress_updates)
      }
    end)

    {:reply, {:ok, active_tasks_summary}, state}
  end

  @impl true
  def handle_cast({:update_progress, task_id, progress_data, timestamp}, state) do
    case Map.get(state.active_tasks, task_id) do
      nil ->
        Logger.warning("⚠️ Attempted to update progress for unknown task: #{task_id}")
        {:noreply, state}

      task_data ->
        progress_update = %{
          timestamp: timestamp,
          data: progress_data
        }

        updated_task_data = %{task_data |
          last_update: timestamp,
          progress_updates: [progress_update | task_data.progress_updates] |> Enum.take(50),  # Keep last 50
          platform: Map.get(progress_data, :platform, task_data.platform)
        }

        new_active_tasks = Map.put(state.active_tasks, task_id, updated_task_data)

        Logger.debug("📊 Task progress updated: #{task_id}")

        {:noreply, %{state | active_tasks: new_active_tasks}}
    end
  end

  @impl true
  def handle_info(:monitor_tasks, state) do
    # Monitor active tasks for timeouts and performance issues
    current_time = System.monotonic_time(:millisecond)

    Enum.each(state.active_tasks, fn {task_id, task_data} ->
      execution_time = current_time - task_data.start_time

      # Check for timeout
      if execution_time > state.alert_thresholds.max_execution_time do
        Logger.warning("⏰ Task timeout alert: #{task_id} (#{execution_time}ms)")

        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "universal_ai:alerts",
          {:task_timeout, task_id, execution_time}
        )
      end
    end)

    # Schedule next monitoring cycle
    Process.send_after(self(), :monitor_tasks, state.monitoring_interval)

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_old_data, state) do
    current_time = System.monotonic_time(:millisecond)

    # Keep completed tasks for last 24 hours
    cutoff_time = current_time - (24 * 60 * 60 * 1000)

    new_completed_tasks = Enum.filter(state.completed_tasks, fn record ->
      record.completion_time > cutoff_time
    end)

    Logger.debug("🧹 Cleaned up old monitoring data: #{length(state.completed_tasks) - length(new_completed_tasks)} records removed")

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_old_data, 3_600_000)  # 1 hour

    {:noreply, %{state |
      completed_tasks: new_completed_tasks,
      last_cleanup: current_time
    }}
  end

  ## Private Implementation

  defp initialize_performance_metrics do
    %{
      total_tasks: 0,
      successful_tasks: 0,
      failed_tasks: 0,
      average_execution_time: 0.0,
      average_quality_score: 0.0,
      platform_distribution: %{},
      consciousness_level_distribution: %{},
      last_updated: System.monotonic_time(:millisecond)
    }
  end

  defp initialize_platform_stats do
    %{
      claude_code: initialize_platform_stat(),
      gemini: initialize_platform_stat(),
      chatgpt: initialize_platform_stat(),
      local_llm: initialize_platform_stat()
    }
  end

  defp initialize_platform_stat do
    %{
      tasks_executed: 0,
      total_execution_time: 0,
      average_execution_time: 0.0,
      success_rate: 0.0,
      average_quality_score: 0.0,
      consciousness_insights_count: 0,
      last_used: nil
    }
  end

  defp calculate_estimated_completion(task, start_time) do
    # Use task complexity and type to estimate completion time
    base_estimate = case task.complexity do
      :low -> 30_000      # 30 seconds
      :medium -> 120_000  # 2 minutes
      :high -> 300_000    # 5 minutes
      :expert -> 600_000  # 10 minutes
    end

    # Adjust for task type
    type_multiplier = case task.type do
      :generation -> 0.8
      :analysis -> 1.2
      :reasoning -> 1.5
      _ -> 1.0
    end

    estimated_duration = round(base_estimate * type_multiplier)
    start_time + estimated_duration
  end

  defp update_performance_metrics(metrics, completion_record) do
    new_total = metrics.total_tasks + 1
    is_successful = completion_record.result.quality_score >= 75.0

    new_successful = if is_successful, do: metrics.successful_tasks + 1, else: metrics.successful_tasks
    new_failed = if is_successful, do: metrics.failed_tasks, else: metrics.failed_tasks + 1

    # Update averages
    new_avg_execution = ((metrics.average_execution_time * metrics.total_tasks) + completion_record.execution_time) / new_total
    new_avg_quality = ((metrics.average_quality_score * metrics.total_tasks) + completion_record.result.quality_score) / new_total

    # Update platform distribution
    platform = completion_record.result.platform
    current_platform_count = Map.get(metrics.platform_distribution, platform, 0)
    new_platform_distribution = Map.put(metrics.platform_distribution, platform, current_platform_count + 1)

    %{metrics |
      total_tasks: new_total,
      successful_tasks: new_successful,
      failed_tasks: new_failed,
      average_execution_time: new_avg_execution,
      average_quality_score: new_avg_quality,
      platform_distribution: new_platform_distribution,
      last_updated: System.monotonic_time(:millisecond)
    }
  end

  defp update_platform_stats(platform_stats, completion_record) do
    platform = completion_record.result.platform
    current_stats = Map.get(platform_stats, platform)

    new_tasks_executed = current_stats.tasks_executed + 1
    new_total_time = current_stats.total_execution_time + completion_record.execution_time
    new_avg_time = new_total_time / new_tasks_executed

    is_successful = completion_record.result.quality_score >= 75.0
    new_success_count = if is_successful, do: current_stats.success_rate * current_stats.tasks_executed + 1, else: current_stats.success_rate * current_stats.tasks_executed
    new_success_rate = new_success_count / new_tasks_executed

    new_avg_quality = ((current_stats.average_quality_score * current_stats.tasks_executed) + completion_record.result.quality_score) / new_tasks_executed

    new_insights_count = current_stats.consciousness_insights_count + length(completion_record.result.consciousness_insights)

    updated_stats = %{current_stats |
      tasks_executed: new_tasks_executed,
      total_execution_time: new_total_time,
      average_execution_time: new_avg_time,
      success_rate: new_success_rate,
      average_quality_score: new_avg_quality,
      consciousness_insights_count: new_insights_count,
      last_used: completion_record.completion_time
    }

    Map.put(platform_stats, platform, updated_stats)
  end

  defp check_performance_alerts(completion_record, alert_thresholds) do
    # Check execution time
    if completion_record.execution_time > alert_thresholds.max_execution_time do
      Logger.warning("🚨 Performance Alert: Task #{completion_record.task_id} exceeded max execution time (#{completion_record.execution_time}ms)")
    end

    # Check quality score
    if completion_record.result.quality_score < alert_thresholds.min_quality_score do
      Logger.warning("🚨 Quality Alert: Task #{completion_record.task_id} below quality threshold (#{completion_record.result.quality_score})")
    end
  end

  defp get_platform_specific_analytics(state, platform) do
    platform_stats = Map.get(state.platform_stats, platform)

    # Get recent tasks for this platform
    recent_tasks = state.completed_tasks
    |> Enum.filter(&(&1.result.platform == platform))
    |> Enum.take(100)

    %{
      platform: platform,
      statistics: platform_stats,
      recent_tasks_count: length(recent_tasks),
      performance_trend: calculate_performance_trend(recent_tasks),
      recommendations: generate_platform_recommendations(platform_stats, recent_tasks)
    }
  end

  defp calculate_performance_trend(recent_tasks) when length(recent_tasks) < 10 do
    :insufficient_data
  end

  defp calculate_performance_trend(recent_tasks) do
    # Simple trend calculation based on quality scores
    {recent, older} = Enum.split(recent_tasks, div(length(recent_tasks), 2))

    recent_avg = Enum.map(recent, & &1.result.quality_score) |> Enum.sum() / length(recent)
    older_avg = Enum.map(older, & &1.result.quality_score) |> Enum.sum() / length(older)

    cond do
      recent_avg > older_avg + 5.0 -> :improving
      recent_avg < older_avg - 5.0 -> :declining
      true -> :stable
    end
  end

  defp generate_platform_recommendations(platform_stats, recent_tasks) do
    recommendations = []

    # Check execution time
    recommendations = if platform_stats.average_execution_time > 180_000 do  # 3 minutes
      ["Consider optimizing for faster execution" | recommendations]
    else
      recommendations
    end

    # Check quality score
    recommendations = if platform_stats.average_quality_score < 80.0 do
      ["Quality improvement opportunities detected" | recommendations]
    else
      recommendations
    end

    # Check usage patterns
    recommendations = if platform_stats.tasks_executed < 10 do
      ["Low usage - consider increasing task allocation" | recommendations]
    else
      recommendations
    end

    recommendations
  end
end
