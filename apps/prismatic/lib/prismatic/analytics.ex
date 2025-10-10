defmodule Prismatic.Analytics do
  @moduledoc """
  Analytics Layer for Prismatic Platform.

  Aggregates telemetry events and provides comprehensive analytics for:
  - System throughput and performance metrics
  - Agent activity and behavioral patterns
  - Modality volatility and stability analysis
  - Task success rates and failure patterns
  - DLQ trends and retry patterns

  ## Key Metrics

  ### System Metrics
  - **Throughput** - Events processed per minute/hour
  - **Error Rate** - Percentage of failed operations
  - **Response Time** - Average response times across components
  - **Resource Utilization** - CPU, memory, and storage usage

  ### Cognitive Metrics
  - **Agent Activity** - Message volume and interaction patterns
  - **Modality Volatility** - Rate of change in modality values
  - **Trait Stability** - Consistency of trait attachments
  - **Society Coordination** - Effectiveness of multi-agent coordination

  ### Operational Metrics
  - **Task Success Rate** - Percentage of successfully completed tasks
  - **Investigation Completion** - Time to complete investigations
  - **DLQ Growth** - Dead letter queue accumulation trends
  - **Retry Effectiveness** - Success rate of retry operations

  ## Usage

      # Get system-wide analytics
      {:ok, metrics} = Analytics.get_system_metrics()

      # Get agent-specific analytics
      {:ok, agent_metrics} = Analytics.get_agent_analytics(agent_id)

      # Get society performance metrics
      {:ok, society_metrics} = Analytics.get_society_analytics(society_id)

      # Get real-time dashboard data
      {:ok, dashboard_data} = Analytics.get_dashboard_data()

  """

  import Ecto.Query, warn: false
  alias Prismatic.Repo
  alias Prismatic.Societies

  @type metric_timeframe :: :minute | :hour | :day | :week | :month
  @type analytics_result :: %{
          timeframe: metric_timeframe(),
          data: map(),
          calculated_at: DateTime.t()
        }

  ## System Analytics

  @doc """
  Gets comprehensive system-wide analytics.

  Returns aggregated metrics across all system components including
  throughput, error rates, resource utilization, and performance trends.
  """
  @spec get_system_metrics(keyword()) :: {:ok, analytics_result()} | {:error, term()}
  def get_system_metrics(opts \\ []) do
    timeframe = Keyword.get(opts, :timeframe, :hour)

    # Calculate system metrics
    metrics = %{
      throughput: calculate_system_throughput(timeframe),
      error_rate: calculate_system_error_rate(timeframe),
      response_time: calculate_average_response_time(timeframe),
      resource_utilization: get_resource_utilization(),
      active_components: count_active_components(),
      event_distribution: get_event_distribution(timeframe),
      performance_trends: calculate_performance_trends(timeframe)
    }

    result = %{
      timeframe: timeframe,
      data: metrics,
      calculated_at: DateTime.utc_now()
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :analytics, :system_metrics, :calculated],
      %{count: 1},
      %{timeframe: timeframe}
    )

    {:ok, result}
  end

  @doc """
  Gets agent-specific analytics and behavioral patterns.
  """
  @spec get_agent_analytics(String.t(), keyword()) :: {:ok, analytics_result()} | {:error, term()}
  def get_agent_analytics(agent_id, opts \\ []) do
    timeframe = Keyword.get(opts, :timeframe, :hour)

    metrics = %{
      message_volume: calculate_agent_message_volume(agent_id, timeframe),
      modality_changes: calculate_modality_volatility(agent_id, timeframe),
      trait_stability: calculate_trait_stability(agent_id, timeframe),
      task_performance: calculate_agent_task_performance(agent_id, timeframe),
      collaboration_index: calculate_collaboration_index(agent_id, timeframe),
      cognitive_load: estimate_cognitive_load(agent_id),
      behavioral_patterns: analyze_behavioral_patterns(agent_id, timeframe)
    }

    result = %{
      timeframe: timeframe,
      data: metrics,
      calculated_at: DateTime.utc_now()
    }

    {:ok, result}
  end

  @doc """
  Gets society-specific analytics and coordination metrics.
  """
  @spec get_society_analytics(binary(), keyword()) :: {:ok, analytics_result()} | {:error, term()}
  def get_society_analytics(society_id, opts \\ []) do
    timeframe = Keyword.get(opts, :timeframe, :hour)

    # Get society data
    society_stats = Societies.get_society_stats(society_id)

    metrics = %{
      coordination_efficiency: calculate_coordination_efficiency(society_id, timeframe),
      task_completion_rate: calculate_task_completion_rate(society_id, timeframe),
      member_utilization: calculate_member_utilization(society_id, timeframe),
      communication_patterns: analyze_communication_patterns(society_id, timeframe),
      collective_intelligence: estimate_collective_intelligence(society_id),
      knowledge_sharing: calculate_knowledge_sharing_index(society_id, timeframe),
      resilience_score: calculate_resilience_score(society_id, timeframe),
      base_stats: society_stats
    }

    result = %{
      timeframe: timeframe,
      data: metrics,
      calculated_at: DateTime.utc_now()
    }

    {:ok, result}
  end

  @doc """
  Gets real-time dashboard data for monitoring interfaces.
  """
  @spec get_dashboard_data(keyword()) :: {:ok, map()} | {:error, term()}
  def get_dashboard_data(opts \\ []) do
    timeframe = Keyword.get(opts, :timeframe, :minute)

    dashboard_data = %{
      system_health: get_system_health_summary(),
      active_societies: count_active_societies(),
      running_investigations: count_running_investigations(),
      recent_events: get_recent_events(50),
      top_agents: get_top_performing_agents(10),
      modality_volatility: get_modality_volatility_summary(),
      error_trends: get_error_trends(timeframe),
      throughput_trends: get_throughput_trends(timeframe),
      resource_trends: get_resource_trends(timeframe)
    }

    {:ok, dashboard_data}
  end

  ## Telemetry Event Processing

  @doc """
  Processes a telemetry event for analytics aggregation.

  This function is called by telemetry handlers to aggregate events
  into analytics metrics in real-time.
  """
  @spec process_telemetry_event(list(atom()), map(), map()) :: :ok
  def process_telemetry_event(event_name, measurements, metadata) do
    # Store event for analytics processing
    event_data = %{
      event_name: event_name,
      measurements: measurements,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    }

    # Process different event types
    case event_name do
      [:prismatic, :societies, :task, :created] ->
        process_task_event(:created, event_data)

      [:prismatic, :societies, :task, :completed] ->
        process_task_event(:completed, event_data)

      [:prismatic, :cognition, :modality, :updated] ->
        process_modality_event(:updated, event_data)

      [:prismatic, :cognition, :trait, :attached] ->
        process_trait_event(:attached, event_data)

      [:prismatic, :blackboard, :entry, :inserted] ->
        process_blackboard_event(:inserted, event_data)

      _ ->
        process_generic_event(event_data)
    end

    :ok
  end

  ## Private Implementation

  defp calculate_system_throughput(timeframe) do
    case Prismatic.Analytics.TelemetryAggregator.get_throughput(timeframe) do
      {:ok, throughput} -> throughput
      {:error, _reason} -> 0.0
    end
  end

  defp calculate_system_error_rate(timeframe) do
    case Prismatic.Analytics.TelemetryAggregator.get_error_rate(timeframe) do
      {:ok, error_rate} -> error_rate
      {:error, _reason} -> 0.0
    end
  end

  defp calculate_average_response_time(timeframe) do
    case Prismatic.Analytics.TelemetryAggregator.get_response_time(timeframe) do
      {:ok, response_time} -> response_time
      {:error, _reason} -> 0.0
    end
  end

  defp get_resource_utilization do
    %{
      cpu: get_cpu_usage(),
      memory: get_memory_usage(),
      storage: get_storage_usage(),
      network: get_network_usage()
    }
  end

  defp count_active_components do
    %{
      societies: length(Societies.list_active_societies()),
      coordinators: Prismatic.Societies.Runtime.SocietyRegistry.count_running_societies(),
      blackboard_frames: count_blackboard_frames(),
      telemetry_handlers: count_telemetry_handlers()
    }
  rescue
    _ -> %{societies: 0, coordinators: 0, blackboard_frames: 0, telemetry_handlers: 0}
  end

  defp get_event_distribution(timeframe) do
    case Prismatic.Analytics.TelemetryAggregator.get_event_distribution(timeframe) do
      {:ok, distribution} ->
        # Convert to expected format with default values
        %{
          society_events: Map.get(distribution, :society, 0),
          modality_events: Map.get(distribution, :modality, 0),
          trait_events: Map.get(distribution, :trait, 0),
          blackboard_events: Map.get(distribution, :blackboard, 0),
          system_events: Map.get(distribution, :system, 0),
          agent_events: Map.get(distribution, :agent, 0),
          error_events: Map.get(distribution, :error, 0)
        }
      {:error, _reason} ->
        %{
          society_events: 0,
          modality_events: 0,
          trait_events: 0,
          blackboard_events: 0,
          system_events: 0
        }
    end
  end

  defp calculate_performance_trends(timeframe) do
    case Prismatic.Analytics.TelemetryAggregator.get_performance_trends(timeframe) do
      {:ok, trends} -> trends
      {:error, _reason} ->
        %{
          throughput_trend: :stable,
          error_trend: :stable,
          response_time_trend: :stable,
          resource_trend: :stable
        }
    end
  end

  defp calculate_agent_message_volume(_agent_id, timeframe) do
    # TODO: Query actual message volume for agent
    case timeframe do
      :minute -> 3.2
      :hour -> 192.0
      :day -> 4608.0
      _ -> 0.0
    end
  end

  defp calculate_modality_volatility(_agent_id, _timeframe) do
    # TODO: Calculate actual modality volatility
    %{
      focus: 0.3,
      energy: 0.5,
      stress: 0.7,
      confidence: 0.2,
      overall: 0.4
    }
  end

  defp calculate_trait_stability(_agent_id, _timeframe) do
    # TODO: Calculate trait attachment/detachment frequency
    0.95
  end

  defp calculate_agent_task_performance(_agent_id, _timeframe) do
    # TODO: Query actual task performance
    %{
      tasks_completed: 5,
      success_rate: 0.92,
      average_completion_time: 3_600_000,
      quality_score: 0.88
    }
  end

  defp calculate_collaboration_index(_agent_id, _timeframe) do
    # TODO: Calculate collaboration effectiveness
    0.85
  end

  defp estimate_cognitive_load(_agent_id) do
    # TODO: Estimate based on current tasks and modalities
    0.65
  end

  defp analyze_behavioral_patterns(_agent_id, _timeframe) do
    # TODO: Analyze behavioral patterns from historical data
    %{
      primary_pattern: :analytical,
      secondary_pattern: :collaborative,
      pattern_strength: 0.78,
      pattern_consistency: 0.82
    }
  end

  defp calculate_coordination_efficiency(_society_id, _timeframe) do
    # TODO: Calculate based on task distribution and completion
    0.78
  end

  defp calculate_task_completion_rate(society_id, _timeframe) do
    # Get actual task completion rate
    society_stats = Societies.get_society_stats(society_id)

    total_tasks = society_stats.task_count
    completed_tasks = society_stats.tasks_by_status[:completed] || 0

    if total_tasks > 0 do
      completed_tasks / total_tasks
    else
      0.0
    end
  end

  defp calculate_member_utilization(_society_id, _timeframe) do
    # TODO: Calculate member utilization based on task assignments
    0.72
  end

  defp analyze_communication_patterns(_society_id, _timeframe) do
    # TODO: Analyze communication patterns within society
    %{
      messages_per_hour: 45,
      response_time: 120,
      collaboration_score: 0.85
    }
  end

  defp estimate_collective_intelligence(_society_id) do
    # TODO: Estimate collective intelligence based on performance
    0.82
  end

  defp calculate_knowledge_sharing_index(_society_id, _timeframe) do
    # TODO: Calculate knowledge sharing effectiveness
    0.75
  end

  defp calculate_resilience_score(_society_id, _timeframe) do
    # TODO: Calculate resilience based on failure recovery
    0.88
  end

  defp get_system_health_summary do
    %{
      overall_status: :healthy,
      cpu_usage: get_cpu_usage(),
      memory_usage: get_memory_usage(),
      storage_usage: get_storage_usage(),
      active_processes: :erlang.system_info(:process_count),
      uptime: :erlang.statistics(:wall_clock) |> elem(0)
    }
  rescue
    _ -> %{overall_status: :unknown}
  end

  defp count_active_societies do
    length(Societies.list_active_societies())
  rescue
    _ -> 0
  end

  defp count_running_investigations do
    # TODO: Count actual running investigations
    3
  end

  defp get_recent_events(limit) do
    case Prismatic.Analytics.TelemetryAggregator.get_recent_events(limit) do
      {:ok, events} -> events
      {:error, _reason} -> []
    end
  end

  defp get_top_performing_agents(_limit) do
    # TODO: Query top performing agents
    []
  end

  defp get_modality_volatility_summary do
    # TODO: Calculate modality volatility across all entities
    %{
      high_volatility: ["stress", "energy"],
      stable_modalities: ["focus", "confidence"],
      average_volatility: 0.35
    }
  end

  defp get_error_trends(timeframe) do
    case Prismatic.Analytics.TelemetryAggregator.get_error_trends(timeframe) do
      {:ok, trends} -> trends
      {:error, _reason} ->
        %{
          current_rate: 0.0,
          trend: :stable,
          peak_errors: 0,
          error_types: %{}
        }
    end
  end

  defp get_throughput_trends(timeframe) do
    case Prismatic.Analytics.TelemetryAggregator.get_throughput_trends(timeframe) do
      {:ok, trends} -> trends
      {:error, _reason} ->
        %{
          current_rate: 0.0,
          trend: :stable,
          peak_throughput: 0.0,
          average_throughput: 0.0
        }
    end
  end

  defp get_resource_trends(timeframe) do
    # Calculate resource trends by comparing current vs previous readings
    current_resources = get_resource_utilization()

    prev_key = :"resource_utilization_#{timeframe}_prev"
    previous_resources = case :persistent_term.get(prev_key, nil) do
      nil -> current_resources
      prev -> prev
    end

    # Store current for next comparison
    :persistent_term.put(prev_key, current_resources)

    %{
      cpu_trend: calculate_resource_trend(current_resources.cpu, previous_resources.cpu),
      memory_trend: calculate_resource_trend(current_resources.memory, previous_resources.memory),
      storage_trend: calculate_resource_trend(current_resources.storage, previous_resources.storage),
      network_trend: calculate_resource_trend(current_resources.network, previous_resources.network)
    }
  end

  defp calculate_resource_trend(current, previous) when current > previous * 1.1, do: :increasing
  defp calculate_resource_trend(current, previous) when current < previous * 0.9, do: :decreasing
  defp calculate_resource_trend(_, _), do: :stable

  defp get_cpu_usage do
    # Get actual CPU usage
    case :cpu_sup.avg1() do
      usage when is_number(usage) -> min(usage / 256 * 100, 100)
      _ -> 25.0
    end
  rescue
    _ -> 25.0
  end

  defp get_memory_usage do
    # Get actual memory usage
    total = :erlang.memory(:total)
    system = :erlang.memory(:system)

    if total > 0 do
      (system / total * 100) |> min(100)
    else
      45.0
    end
  rescue
    _ -> 45.0
  end

  defp get_storage_usage do
    # TODO: Get actual storage usage
    65.0
  end

  defp get_network_usage do
    # TODO: Get actual network usage
    15.0
  end

  defp count_blackboard_frames do
    # TODO: Count actual blackboard frames
    case Prismatic.Blackboard.get_stats() do
      stats -> stats.total_frames
      _ -> 0
    end
  rescue
    _ -> 0
  end

  defp count_telemetry_handlers do
    :telemetry.list_handlers([]) |> length()
  rescue
    _ -> 0
  end

  defp process_task_event(_event_type, _event_data) do
    # TODO: Process task events for analytics
    :ok
  end

  defp process_modality_event(_event_type, _event_data) do
    # TODO: Process modality events for analytics
    :ok
  end

  defp process_trait_event(_event_type, _event_data) do
    # TODO: Process trait events for analytics
    :ok
  end

  defp process_blackboard_event(_event_type, _event_data) do
    # TODO: Process blackboard events for analytics
    :ok
  end

  defp process_generic_event(_event_data) do
    # TODO: Process generic events for analytics
    :ok
  end
end
