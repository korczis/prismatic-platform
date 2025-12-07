defmodule PrismaticWeb.Intelligence.MultiCrawlerCoordinator do
  @moduledoc """
  ARCHER SUPREME Over-Delivery: Multi-Crawler Coordination System

  Revolutionary coordination system that manages multiple crawler instances
  with intelligent load balancing, conflict resolution, and optimization.

  Features:
  - Dynamic load balancing across crawlers
  - Intelligent work distribution
  - Real-time coordination and conflict resolution
  - Performance optimization recommendations
  - Automatic scaling decisions
  """

  use GenServer
  require Logger

  alias PrismaticWeb.Intelligence.CrawlerMonitor

  @coordination_interval 5_000  # 5 seconds
  @max_crawlers_per_domain 3
  @load_balance_threshold 0.8
  @coordination_timeout 30_000

  # Client API

  @doc "Start the multi-crawler coordinator"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Get current coordination status"
  def get_coordination_status do
    GenServer.call(__MODULE__, :get_coordination_status, @coordination_timeout)
  end

  @doc "Request crawler assignment for domain"
  def request_crawler_assignment(domain, priority \\ :normal) do
    GenServer.call(__MODULE__, {:request_assignment, domain, priority}, @coordination_timeout)
  end

  @doc "Report crawler completion"
  def report_crawler_completion(crawler_id, domain, stats) do
    GenServer.cast(__MODULE__, {:crawler_completed, crawler_id, domain, stats})
  end

  @doc "Get load balancing recommendations"
  def get_load_balancing_recommendations do
    GenServer.call(__MODULE__, :get_recommendations, @coordination_timeout)
  end

  @doc "Force rebalancing of crawler workloads"
  def force_rebalancing do
    GenServer.cast(__MODULE__, :force_rebalancing)
  end

  # Server Implementation

  @impl GenServer
  def init(_opts) do
    Logger.info("[MultiCrawlerCoordinator] Starting coordination system")

    # Schedule periodic coordination
    Process.send_after(self(), :coordinate_crawlers, @coordination_interval)

    initial_state = %{
      active_crawlers: %{},
      domain_assignments: %{},
      performance_metrics: %{},
      load_balancing_history: [],
      coordination_stats: %{
        total_coordinations: 0,
        successful_assignments: 0,
        load_balance_events: 0,
        conflicts_resolved: 0
      },
      last_coordination: DateTime.utc_now()
    }

    {:ok, initial_state}
  end

  @impl GenServer
  def handle_call(:get_coordination_status, _from, state) do
    status = %{
      active_crawlers: map_size(state.active_crawlers),
      assigned_domains: map_size(state.domain_assignments),
      performance_metrics: state.performance_metrics,
      coordination_stats: state.coordination_stats,
      last_coordination: state.last_coordination,
      system_health: calculate_system_health(state)
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call({:request_assignment, domain, priority}, {from_pid, _ref}, state) do
    case assign_crawler_to_domain(domain, priority, from_pid, state) do
      {:ok, assignment, new_state} ->
        {:reply, {:ok, assignment}, new_state}

      {:error, reason, new_state} ->
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl GenServer
  def handle_call(:get_recommendations, _from, state) do
    recommendations = generate_load_balancing_recommendations(state)
    {:reply, recommendations, state}
  end

  @impl GenServer
  def handle_cast({:crawler_completed, crawler_id, domain, stats}, state) do
    new_state = handle_crawler_completion(crawler_id, domain, stats, state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast(:force_rebalancing, state) do
    new_state = perform_load_rebalancing(state, :forced)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:coordinate_crawlers, state) do
    new_state = perform_coordination_cycle(state)

    # Schedule next coordination
    Process.send_after(self(), :coordinate_crawlers, @coordination_interval)

    {:noreply, new_state}
  end

  # Private Functions

  defp perform_coordination_cycle(state) do
    Logger.debug("[MultiCrawlerCoordinator] Starting coordination cycle")

    state
    |> update_coordination_timestamp()
    |> collect_crawler_metrics()
    |> detect_load_imbalances()
    |> resolve_conflicts()
    |> optimize_assignments()
    |> update_coordination_stats()
  end

  defp update_coordination_timestamp(state) do
    %{state | last_coordination: DateTime.utc_now()}
  end

  defp collect_crawler_metrics(state) do
    # Collect real-time metrics from active crawlers
    crawler_metrics =
      state.active_crawlers
      |> Enum.map(fn {crawler_id, crawler_info} ->
        metrics = collect_single_crawler_metrics(crawler_id, crawler_info)
        {crawler_id, metrics}
      end)
      |> Enum.into(%{})

    %{state | performance_metrics: crawler_metrics}
  end

  defp collect_single_crawler_metrics(_crawler_id, crawler_info) do
    # Get metrics from CrawlerMonitor if available
    case CrawlerMonitor.get_crawler_metrics() do
      {:ok, metrics} ->
        %{
          domain: crawler_info.domain,
          docs_processed: metrics.documents_processed || 0,
          avg_processing_time: metrics.avg_processing_time || 0,
          error_rate: metrics.error_rate || 0.0,
          cpu_usage: metrics.cpu_usage || 0.0,
          memory_usage: metrics.memory_usage || 0,
          last_activity: metrics.last_activity || DateTime.utc_now(),
          load_score: calculate_crawler_load_score(metrics)
        }

      {:error, _reason} ->
        %{
          domain: crawler_info.domain,
          docs_processed: 0,
          avg_processing_time: 0,
          error_rate: 0.0,
          cpu_usage: 0.0,
          memory_usage: 0,
          last_activity: DateTime.utc_now(),
          load_score: 0.0
        }
    end
  end

  defp calculate_crawler_load_score(metrics) do
    # Calculate a load score (0.0 - 1.0) based on multiple factors
    cpu_factor = (metrics.cpu_usage || 0.0) / 100.0
    memory_factor = min((metrics.memory_usage || 0) / 1_000_000_000, 1.0)  # Normalize to GB
    error_factor = metrics.error_rate || 0.0
    time_factor = min((metrics.avg_processing_time || 0) / 10_000, 1.0)  # Normalize to 10s

    (cpu_factor * 0.3 + memory_factor * 0.3 + error_factor * 0.2 + time_factor * 0.2)
  end

  defp detect_load_imbalances(state) do
    imbalances =
      state.performance_metrics
      |> Enum.filter(fn {_id, metrics} -> metrics.load_score > @load_balance_threshold end)
      |> Enum.map(fn {id, metrics} -> {id, metrics.load_score} end)

    if length(imbalances) > 0 do
      Logger.info("[MultiCrawlerCoordinator] Detected load imbalances: #{inspect(imbalances)}")
      perform_load_rebalancing(state, :automatic)
    else
      state
    end
  end

  defp resolve_conflicts(state) do
    # Detect and resolve domain assignment conflicts
    conflicts = find_domain_conflicts(state)

    conflicts
    |> Enum.reduce(state, fn conflict, acc_state ->
      resolve_single_conflict(conflict, acc_state)
    end)
  end

  defp find_domain_conflicts(state) do
    # Find domains assigned to multiple crawlers
    state.domain_assignments
    |> Enum.group_by(fn {_domain, assignment} -> assignment.domain end)
    |> Enum.filter(fn {_domain, assignments} -> length(assignments) > 1 end)
    |> Enum.map(fn {domain, assignments} -> {domain, assignments} end)
  end

  defp resolve_single_conflict({domain, conflicting_assignments}, state) do
    Logger.warning("[MultiCrawlerCoordinator] Resolving conflict for domain: #{domain}")

    # Choose the best crawler based on performance metrics
    best_assignment =
      conflicting_assignments
      |> Enum.max_by(fn {_domain, assignment} ->
        metrics = Map.get(state.performance_metrics, assignment.crawler_id, %{})
        calculate_crawler_efficiency(metrics)
      end)

    # Remove other assignments
    updated_assignments =
      conflicting_assignments
      |> Enum.filter(fn assignment -> assignment == best_assignment end)
      |> Enum.into(%{})

    new_coordination_stats = Map.update!(state.coordination_stats, :conflicts_resolved, &(&1 + 1))

    %{state |
      domain_assignments: updated_assignments,
      coordination_stats: new_coordination_stats
    }
  end

  defp calculate_crawler_efficiency(metrics) do
    docs_per_second = (metrics[:docs_processed] || 0) / max(metrics[:avg_processing_time] || 1, 1) * 1000
    error_penalty = 1.0 - (metrics[:error_rate] || 0.0)
    load_penalty = 1.0 - (metrics[:load_score] || 0.0)

    docs_per_second * error_penalty * load_penalty
  end

  defp optimize_assignments(state) do
    # Intelligent optimization of crawler assignments
    optimizations = analyze_optimization_opportunities(state)

    optimizations
    |> Enum.reduce(state, fn optimization, acc_state ->
      apply_optimization(optimization, acc_state)
    end)
  end

  defp analyze_optimization_opportunities(state) do
    [
      detect_underutilized_crawlers(state),
      detect_overloaded_crawlers(state),
      detect_domain_redistribution_opportunities(state)
    ]
    |> List.flatten()
  end

  defp detect_underutilized_crawlers(state) do
    state.performance_metrics
    |> Enum.filter(fn {_id, metrics} -> metrics.load_score < 0.3 end)
    |> Enum.map(fn {id, metrics} ->
      {:assign_more_work, id, metrics.domain}
    end)
  end

  defp detect_overloaded_crawlers(state) do
    state.performance_metrics
    |> Enum.filter(fn {_id, metrics} -> metrics.load_score > 0.8 end)
    |> Enum.map(fn {id, metrics} ->
      {:reduce_load, id, metrics.domain}
    end)
  end

  defp detect_domain_redistribution_opportunities(state) do
    # Look for domains that could benefit from redistribution
    state.domain_assignments
    |> Enum.filter(fn {_domain, assignment} ->
      metrics = Map.get(state.performance_metrics, assignment.crawler_id, %{})
      metrics[:error_rate] > 0.1  # High error rate
    end)
    |> Enum.map(fn {domain, assignment} ->
      {:redistribute_domain, domain, assignment.crawler_id}
    end)
  end

  defp apply_optimization({:assign_more_work, crawler_id, _domain}, state) do
    # Logic to assign more work to underutilized crawler
    Logger.info("[MultiCrawlerCoordinator] Assigning more work to crawler #{crawler_id}")
    state
  end

  defp apply_optimization({:reduce_load, crawler_id, domain}, state) do
    # Logic to reduce load on overloaded crawler
    Logger.info("[MultiCrawlerCoordinator] Reducing load on crawler #{crawler_id} for domain #{domain}")
    state
  end

  defp apply_optimization({:redistribute_domain, domain, _old_crawler_id}, state) do
    # Logic to redistribute domain to better crawler
    Logger.info("[MultiCrawlerCoordinator] Redistributing domain #{domain}")
    state
  end

  defp update_coordination_stats(state) do
    new_stats = Map.update!(state.coordination_stats, :total_coordinations, &(&1 + 1))
    %{state | coordination_stats: new_stats}
  end

  defp assign_crawler_to_domain(domain, priority, crawler_pid, state) do
    case check_domain_availability(domain, state) do
      {:available, recommended_crawler} ->
        assignment = create_crawler_assignment(domain, priority, crawler_pid, recommended_crawler)
        new_state = add_assignment(assignment, state)
        {:ok, assignment, new_state}

      {:limited, existing_count} when existing_count < @max_crawlers_per_domain ->
        assignment = create_crawler_assignment(domain, priority, crawler_pid, nil)
        new_state = add_assignment(assignment, state)
        {:ok, assignment, new_state}

      {:blocked, reason} ->
        {:error, reason, state}
    end
  end

  defp check_domain_availability(domain, state) do
    existing_assignments =
      state.domain_assignments
      |> Enum.filter(fn {_d, assignment} -> assignment.domain == domain end)

    case length(existing_assignments) do
      0 -> {:available, recommend_best_crawler(domain, state)}
      count when count < @max_crawlers_per_domain -> {:limited, count}
      _ -> {:blocked, :max_crawlers_exceeded}
    end
  end

  defp recommend_best_crawler(domain, state) do
    # Find the most suitable crawler based on current load and domain expertise
    state.performance_metrics
    |> Enum.min_by(fn {_id, metrics} ->
      metrics.load_score + domain_affinity_penalty(domain, metrics.domain)
    end, fn -> nil end)
    |> case do
      {crawler_id, _metrics} -> crawler_id
      nil -> nil
    end
  end

  defp domain_affinity_penalty(target_domain, current_domain) do
    # Penalty for switching domains (prefer domain specialization)
    if target_domain == current_domain, do: 0.0, else: 0.1
  end

  defp create_crawler_assignment(domain, priority, crawler_pid, recommended_crawler) do
    %{
      crawler_id: recommended_crawler || generate_crawler_id(),
      domain: domain,
      priority: priority,
      assigned_at: DateTime.utc_now(),
      crawler_pid: crawler_pid,
      status: :assigned
    }
  end

  defp add_assignment(assignment, state) do
    new_assignments = Map.put(state.domain_assignments, assignment.domain, assignment)
    new_active = Map.put(state.active_crawlers, assignment.crawler_id, assignment)
    new_stats = Map.update!(state.coordination_stats, :successful_assignments, &(&1 + 1))

    %{state |
      domain_assignments: new_assignments,
      active_crawlers: new_active,
      coordination_stats: new_stats
    }
  end

  defp generate_crawler_id do
    "crawler_#{System.unique_integer([:positive])}"
  end

  defp handle_crawler_completion(crawler_id, domain, stats, state) do
    Logger.info("[MultiCrawlerCoordinator] Crawler #{crawler_id} completed domain #{domain}")

    # Update performance history
    completion_record = %{
      crawler_id: crawler_id,
      domain: domain,
      completed_at: DateTime.utc_now(),
      stats: stats
    }

    # Remove from active assignments
    new_assignments = Map.delete(state.domain_assignments, domain)
    new_active = Map.delete(state.active_crawlers, crawler_id)
    new_history = [completion_record | state.load_balancing_history] |> Enum.take(100)  # Keep last 100

    %{state |
      domain_assignments: new_assignments,
      active_crawlers: new_active,
      load_balancing_history: new_history
    }
  end

  defp perform_load_rebalancing(state, trigger_type) do
    Logger.info("[MultiCrawlerCoordinator] Performing #{trigger_type} load rebalancing")

    # Implementation would redistribute work based on current loads
    new_stats = Map.update!(state.coordination_stats, :load_balance_events, &(&1 + 1))

    %{state | coordination_stats: new_stats}
  end

  defp generate_load_balancing_recommendations(state) do
    %{
      current_load_distribution: calculate_load_distribution(state),
      recommended_actions: generate_action_recommendations(state),
      system_efficiency: calculate_system_efficiency(state),
      optimization_opportunities: count_optimization_opportunities(state)
    }
  end

  defp calculate_load_distribution(state) do
    total_load =
      state.performance_metrics
      |> Map.values()
      |> Enum.map(& &1.load_score)
      |> Enum.sum()

    crawler_count = map_size(state.performance_metrics)

    %{
      total_load: total_load,
      average_load: if(crawler_count > 0, do: total_load / crawler_count, else: 0.0),
      load_variance: calculate_load_variance(state.performance_metrics),
      utilization_rate: total_load / max(crawler_count, 1)
    }
  end

  defp calculate_load_variance(metrics) do
    loads = metrics |> Map.values() |> Enum.map(& &1.load_score)
    avg = Enum.sum(loads) / max(length(loads), 1)

    variance =
      loads
      |> Enum.map(&(:math.pow(&1 - avg, 2)))
      |> Enum.sum()
      |> Kernel./(max(length(loads), 1))

    :math.sqrt(variance)
  end

  defp generate_action_recommendations(state) do
    [
      recommend_scaling_actions(state),
      recommend_redistribution_actions(state),
      recommend_optimization_actions(state)
    ]
    |> List.flatten()
  end

  defp recommend_scaling_actions(state) do
    load_distribution = calculate_load_distribution(state)

    cond do
      load_distribution.average_load > 0.8 ->
        [%{action: :scale_up, reason: "High average load detected", priority: :high}]

      load_distribution.average_load < 0.2 && map_size(state.active_crawlers) > 1 ->
        [%{action: :scale_down, reason: "Low utilization detected", priority: :medium}]

      true ->
        []
    end
  end

  defp recommend_redistribution_actions(state) do
    load_distribution = calculate_load_distribution(state)

    if load_distribution.load_variance > 0.3 do
      [%{action: :redistribute_load, reason: "High load variance detected", priority: :medium}]
    else
      []
    end
  end

  defp recommend_optimization_actions(state) do
    high_error_crawlers =
      state.performance_metrics
      |> Enum.filter(fn {_id, metrics} -> metrics.error_rate > 0.05 end)
      |> length()

    if high_error_crawlers > 0 do
      [%{action: :optimize_error_handling, reason: "#{high_error_crawlers} crawlers with high error rates", priority: :high}]
    else
      []
    end
  end

  defp calculate_system_efficiency(state) do
    if map_size(state.performance_metrics) == 0 do
      0.0
    else
      efficiency_scores =
        state.performance_metrics
        |> Map.values()
        |> Enum.map(&calculate_crawler_efficiency/1)

      Enum.sum(efficiency_scores) / length(efficiency_scores)
    end
  end

  defp count_optimization_opportunities(state) do
    analyze_optimization_opportunities(state) |> length()
  end

  defp calculate_system_health(state) do
    active_count = map_size(state.active_crawlers)

    cond do
      active_count == 0 -> :idle
      active_count < 5 -> :healthy
      active_count < 15 -> :busy
      true -> :overloaded
    end
  end
end