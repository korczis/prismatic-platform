defmodule PrismaticTrinityNexus.AgentOrchestrator.TaskDistributor do
  @moduledoc """
  Intelligent task distribution system for multi-agent coordination.

  Capabilities:
  - Load balancing across agent domains
  - Priority-based task scheduling
  - Agent capability matching
  - Task dependency resolution
  - Parallel task execution coordination
  - Result aggregation and synthesis
  """

  use GenServer
  require Logger

  @max_parallel_tasks 20
  @task_retry_limit 3

  defstruct [
    :task_queue,
    :active_tasks,
    :task_history,
    :agent_workload,
    :task_dependencies,
    :result_aggregator
  ]

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Submits a task for distributed execution.
  """
  @spec submit_task(map()) :: {:ok, String.t()} | {:error, term()}
  def submit_task(task_spec) do
    GenServer.call(__MODULE__, {:submit_task, task_spec})
  end

  @doc """
  Gets task execution status.
  """
  @spec get_task_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_task_status(task_id) do
    GenServer.call(__MODULE__, {:get_task_status, task_id})
  end

  @doc """
  Cancels a pending or active task.
  """
  @spec cancel_task(String.t()) :: :ok | {:error, term()}
  def cancel_task(task_id) do
    GenServer.call(__MODULE__, {:cancel_task, task_id})
  end

  @doc """
  Gets current workload distribution across agents.
  """
  @spec get_workload_distribution() :: map()
  def get_workload_distribution do
    GenServer.call(__MODULE__, :get_workload_distribution)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      task_queue: :queue.new(),
      active_tasks: %{},
      task_history: %{},
      agent_workload: %{},
      task_dependencies: %{},
      result_aggregator: %{}
    }

    # Start task processing
    schedule_task_processing()

    Logger.info("Task Distributor initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:submit_task, task_spec}, _from, state) do
    case validate_task_spec(task_spec) do
      :ok ->
        task_id = generate_task_id()
        enriched_task = enrich_task_spec(task_spec, task_id)

        new_queue = :queue.in(enriched_task, state.task_queue)
        new_state = %{state | task_queue: new_queue}

        Logger.info("Task #{task_id} submitted: #{task_spec.type}")
        {:reply, {:ok, task_id}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_task_status, task_id}, _from, state) do
    status = case Map.get(state.active_tasks, task_id) do
      nil ->
        case Map.get(state.task_history, task_id) do
          nil -> {:error, :not_found}
          historical_task -> {:ok, Map.put(historical_task, :status, :completed)}
        end
      active_task ->
        {:ok, active_task}
    end

    {:reply, status, state}
  end

  @impl true
  def handle_call({:cancel_task, task_id}, _from, state) do
    case Map.get(state.active_tasks, task_id) do
      nil ->
        # Try to remove from queue
        new_state = remove_task_from_queue(task_id, state)
        {:reply, :ok, new_state}

      active_task ->
        # Cancel active task
        new_state = cancel_active_task(task_id, active_task, state)
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:get_workload_distribution, _from, state) do
    distribution = build_workload_distribution(state)
    {:reply, distribution, state}
  end

  @impl true
  def handle_info(:process_task_queue, state) do
    new_state = process_task_queue(state)
    schedule_task_processing()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:task_completed, task_id, result}, state) do
    new_state = handle_task_completion(task_id, result, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:task_failed, task_id, error}, state) do
    new_state = handle_task_failure(task_id, error, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:task_timeout, task_id}, state) do
    new_state = handle_task_timeout(task_id, state)
    {:noreply, new_state}
  end

  # Private Implementation

  defp validate_task_spec(task_spec) do
    required_fields = [:type, :investigation_id, :params]

    case Enum.all?(required_fields, &Map.has_key?(task_spec, &1)) do
      true -> :ok
      false -> {:error, :missing_required_fields}
    end
  end

  defp enrich_task_spec(task_spec, task_id) do
    Map.merge(task_spec, %{
      id: task_id,
      priority: Map.get(task_spec, :priority, :normal),
      required_domains: determine_required_domains(task_spec.type),
      estimated_duration: estimate_task_duration(task_spec.type),
      max_parallel_agents: determine_max_parallel_agents(task_spec.type),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      retry_count: 0
    })
  end

  defp determine_required_domains(task_type) do
    case task_type do
      :comprehensive_osint ->
        [:intelligence_ops, :security_ops, :domain_expertise, :tactical_command]

      :threat_assessment ->
        [:security_ops, :intelligence_ops, :domain_expertise]

      :technical_analysis ->
        [:engineering_ops, :domain_expertise, :security_ops]

      :business_intelligence ->
        [:business_intelligence, :intelligence_ops, :domain_expertise]

      :rapid_reconnaissance ->
        [:tactical_execution, :intelligence_ops]

      :deep_correlation ->
        [:supreme_command, :domain_expertise, :intelligence_ops, :data_operations]

      _ ->
        [:domain_expertise, :tactical_execution]
    end
  end

  defp estimate_task_duration(task_type) do
    case task_type do
      :comprehensive_osint -> 300_000      # 5 minutes
      :threat_assessment -> 180_000        # 3 minutes
      :technical_analysis -> 240_000       # 4 minutes
      :business_intelligence -> 200_000    # 3.33 minutes
      :rapid_reconnaissance -> 60_000      # 1 minute
      :deep_correlation -> 600_000         # 10 minutes
      _ -> 120_000                         # 2 minutes default
    end
  end

  defp determine_max_parallel_agents(task_type) do
    case task_type do
      :comprehensive_osint -> 8
      :threat_assessment -> 5
      :technical_analysis -> 4
      :business_intelligence -> 6
      :rapid_reconnaissance -> 3
      :deep_correlation -> 10
      _ -> 4
    end
  end

  defp process_task_queue(state) do
    if map_size(state.active_tasks) < @max_parallel_tasks do
      case :queue.out(state.task_queue) do
        {{:value, task}, new_queue} ->
          new_state = %{state | task_queue: new_queue}
          execute_task(task, new_state)

        {:empty, _queue} ->
          state
      end
    else
      state
    end
  end

  defp execute_task(task, state) do
    case select_agents_for_task(task, state) do
      {:ok, selected_agents} ->
        start_task_execution(task, selected_agents, state)

      {:error, reason} ->
        Logger.warning("Failed to allocate agents for task #{task.id}: #{inspect(reason)}")
        # Requeue task or mark as failed based on retry count
        handle_agent_allocation_failure(task, reason, state)
    end
  end

  defp select_agents_for_task(task, state) do
    # Query Agent Orchestrator for available agents
    case PrismaticTrinityNexus.AgentOrchestrator.get_deployment_status() do
      deployment_status ->
        select_optimal_agents_from_deployment(task, deployment_status, state)
    end
  end

  defp select_optimal_agents_from_deployment(task, deployment_status, state) do
    required_domains = task.required_domains
    max_agents = task.max_parallel_agents

    # Find available agents in required domains
    available_agents = Enum.flat_map(required_domains, fn domain ->
      domain_status = Map.get(deployment_status.domain_status, domain, %{idle: 0})
      idle_count = domain_status.idle

      if idle_count > 0 do
        # Generate mock agent references for selected domain
        1..min(idle_count, 2) # Take up to 2 agents per domain
        |> Enum.map(fn i ->
          %{
            id: "#{domain}_agent_#{i}",
            domain: domain,
            status: :available,
            estimated_load: calculate_agent_load(domain, state.agent_workload)
          }
        end)
      else
        []
      end
    end)

    # Select optimal agents based on load balancing
    selected = available_agents
    |> Enum.sort_by(& &1.estimated_load)
    |> Enum.take(min(max_agents, length(available_agents)))

    if length(selected) >= length(required_domains) do
      {:ok, selected}
    else
      {:error, :insufficient_agents}
    end
  end

  defp calculate_agent_load(domain, agent_workload) do
    Map.get(agent_workload, domain, 0)
  end

  defp start_task_execution(task, selected_agents, state) do
    # Start task execution
    task_with_agents = Map.put(task, :assigned_agents, selected_agents)
    task_with_status = Map.put(task_with_agents, :status, :executing)
    task_with_start_time = Map.put(task_with_status, :started_at, DateTime.utc_now() |> DateTime.truncate(:second))

    # Set timeout for task
    timeout_ref = Process.send_after(self(), {:task_timeout, task.id}, task.estimated_duration)
    final_task = Map.put(task_with_start_time, :timeout_ref, timeout_ref)

    # Update agent workload
    new_workload = update_agent_workload(selected_agents, state.agent_workload, :increment)

    # Start actual task execution (mock for now)
    spawn_task_execution(final_task, selected_agents)

    # Update state
    new_active_tasks = Map.put(state.active_tasks, task.id, final_task)

    %{
      state |
      active_tasks: new_active_tasks,
      agent_workload: new_workload
    }
  end

  defp spawn_task_execution(task, agents) do
    # Spawn async task execution
    spawn_link(fn ->
      try do
        # Simulate distributed task execution
        result = execute_distributed_task(task, agents)
        send(__MODULE__, {:task_completed, task.id, result})
      rescue
        error ->
          send(__MODULE__, {:task_failed, task.id, error})
      end
    end)
  end

  defp execute_distributed_task(task, agents) do
    # Simulate distributed execution across agents
    execution_time = :rand.uniform(task.estimated_duration) + 1000

    :timer.sleep(execution_time) # Safe: simulated distributed execution in dedicated spawned process

    # Generate mock results from each agent
    agent_results = Enum.map(agents, fn agent ->
      generate_agent_task_result(agent, task)
    end)

    # Aggregate results
    aggregate_task_results(agent_results, task)
  end

  defp generate_agent_task_result(agent, task) do
    %{
      agent_id: agent.id,
      domain: agent.domain,
      task_id: task.id,
      result: generate_domain_specific_result(agent.domain, task.type),
      confidence: 0.7 + (:rand.uniform(30) / 100), # 0.7 to 1.0
      processing_time_ms: :rand.uniform(2000) + 500,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp generate_domain_specific_result(domain, task_type) do
    case {domain, task_type} do
      {:intelligence_ops, :comprehensive_osint} ->
        %{
          sources_consulted: :rand.uniform(25) + 10,
          data_points: :rand.uniform(50) + 20,
          findings: generate_osint_findings(),
          threat_indicators: :rand.uniform(5)
        }

      {:security_ops, :threat_assessment} ->
        %{
          risk_score: :rand.uniform(10),
          vulnerabilities: generate_vulnerabilities(),
          mitigation_steps: generate_mitigations(),
          confidence_level: :high
        }

      {:domain_expertise, _} ->
        %{
          expert_analysis: generate_expert_insights(task_type),
          recommendations: generate_recommendations(),
          certainty: [:high, :medium, :low] |> Enum.random()
        }

      _ ->
        %{
          analysis_completed: true,
          findings: ["Domain-specific analysis completed"],
          quality_score: :rand.uniform(100)
        }
    end
  end

  defp aggregate_task_results(agent_results, task) do
    %{
      task_id: task.id,
      type: task.type,
      investigation_id: task.investigation_id,
      status: :completed,
      agent_count: length(agent_results),
      domains_involved: agent_results |> Enum.map(& &1.domain) |> Enum.uniq(),
      execution_time_ms: calculate_total_execution_time(agent_results),
      confidence_score: calculate_average_confidence(agent_results),
      synthesized_results: synthesize_cross_domain_results(agent_results),
      individual_results: agent_results,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp handle_task_completion(task_id, result, state) do
    case Map.get(state.active_tasks, task_id) do
      nil ->
        Logger.warning("Received completion for unknown task #{task_id}")
        state

      active_task ->
        # Cancel timeout
        if active_task.timeout_ref do
          Process.cancel_timer(active_task.timeout_ref)
        end

        # Update workloads
        agents = active_task.assigned_agents
        new_workload = update_agent_workload(agents, state.agent_workload, :decrement)

        # Move to history
        new_history = Map.put(state.task_history, task_id, result)
        new_active_tasks = Map.delete(state.active_tasks, task_id)

        # Notify investigation system
        notify_task_completion(result)

        Logger.info("Task #{task_id} completed successfully")

        %{
          state |
          active_tasks: new_active_tasks,
          task_history: new_history,
          agent_workload: new_workload
        }
    end
  end

  defp handle_task_failure(task_id, error, state) do
    case Map.get(state.active_tasks, task_id) do
      nil ->
        state

      active_task ->
        Logger.error("Task #{task_id} failed: #{inspect(error)}")

        if active_task.retry_count < @task_retry_limit do
          # Retry task
          retry_task(active_task, state)
        else
          # Mark as permanently failed
          mark_task_failed(task_id, active_task, error, state)
        end
    end
  end

  defp handle_task_timeout(task_id, state) do
    case Map.get(state.active_tasks, task_id) do
      nil ->
        state

      _active_task ->
        Logger.warning("Task #{task_id} timed out")
        handle_task_failure(task_id, :timeout, state)
    end
  end

  defp retry_task(task, state) do
    Logger.info("Retrying task #{task.id} (attempt #{task.retry_count + 1})")

    # Increment retry count
    updated_task = %{task | retry_count: task.retry_count + 1}

    # Requeue task
    new_queue = :queue.in(updated_task, state.task_queue)
    new_active_tasks = Map.delete(state.active_tasks, task.id)

    # Update workload
    agents = task.assigned_agents
    new_workload = update_agent_workload(agents, state.agent_workload, :decrement)

    %{
      state |
      task_queue: new_queue,
      active_tasks: new_active_tasks,
      agent_workload: new_workload
    }
  end

  defp mark_task_failed(task_id, task, error, state) do
    failed_result = %{
      task_id: task_id,
      status: :failed,
      error: error,
      retry_count: task.retry_count,
      failed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Update workload
    agents = task.assigned_agents
    new_workload = update_agent_workload(agents, state.agent_workload, :decrement)

    # Move to history
    new_history = Map.put(state.task_history, task_id, failed_result)
    new_active_tasks = Map.delete(state.active_tasks, task_id)

    %{
      state |
      active_tasks: new_active_tasks,
      task_history: new_history,
      agent_workload: new_workload
    }
  end

  defp update_agent_workload(agents, current_workload, operation) do
    Enum.reduce(agents, current_workload, fn agent, acc ->
      current_load = Map.get(acc, agent.domain, 0)

      new_load = case operation do
        :increment -> current_load + 1
        :decrement -> max(0, current_load - 1)
      end

      Map.put(acc, agent.domain, new_load)
    end)
  end

  defp build_workload_distribution(state) do
    %{
      active_tasks: map_size(state.active_tasks),
      queued_tasks: :queue.len(state.task_queue),
      total_completed: map_size(state.task_history),
      domain_workload: state.agent_workload,
      system_utilization: calculate_system_utilization(state)
    }
  end

  defp calculate_system_utilization(state) do
    total_active = map_size(state.active_tasks)
    utilization_percentage = (total_active / @max_parallel_tasks) * 100

    %{
      active_tasks: total_active,
      max_capacity: @max_parallel_tasks,
      utilization_percentage: min(100, round(utilization_percentage)),
      status: utilization_status(utilization_percentage)
    }
  end

  defp utilization_status(percentage) when percentage < 50, do: :low
  defp utilization_status(percentage) when percentage < 80, do: :normal
  defp utilization_status(percentage) when percentage < 95, do: :high
  defp utilization_status(_), do: :critical

  # Helper functions for mock data generation

  defp generate_osint_findings do
    [
      "Domain registration details retrieved",
      "DNS infrastructure mapped",
      "Historical records analyzed",
      "Certificate chain validated",
      "Geolocation data collected"
    ]
    |> Enum.take_random(:rand.uniform(3) + 1)
  end

  defp generate_vulnerabilities do
    [
      "Outdated SSL configuration",
      "Missing security headers",
      "Exposed administrative endpoints",
      "Weak cipher suites"
    ]
    |> Enum.take_random(:rand.uniform(2))
  end

  defp generate_mitigations do
    [
      "Update SSL/TLS configuration",
      "Implement security headers",
      "Restrict administrative access",
      "Enable proper logging"
    ]
    |> Enum.take_random(:rand.uniform(2) + 1)
  end

  defp generate_expert_insights(task_type) do
    case task_type do
      :comprehensive_osint ->
        ["Technical infrastructure assessment", "Historical pattern analysis"]
      :threat_assessment ->
        ["Risk vector identification", "Impact assessment"]
      _ ->
        ["Domain expertise applied", "Specialized analysis completed"]
    end
  end

  defp generate_recommendations do
    [
      "Continue monitoring",
      "Implement security measures",
      "Verify findings",
      "Escalate to security team"
    ]
    |> Enum.take_random(:rand.uniform(2) + 1)
  end

  defp calculate_total_execution_time(agent_results) do
    agent_results
    |> Enum.map(& &1.processing_time_ms)
    |> Enum.max()
  end

  defp calculate_average_confidence(agent_results) do
    if length(agent_results) > 0 do
      total_confidence = Enum.reduce(agent_results, 0, fn result, acc ->
        acc + result.confidence
      end)
      total_confidence / length(agent_results)
    else
      0.0
    end
  end

  defp synthesize_cross_domain_results(agent_results) do
    domains = agent_results |> Enum.map(& &1.domain) |> Enum.uniq()
    findings_count = Enum.reduce(agent_results, 0, fn result, acc ->
      result_findings = case result.result do
        %{findings: findings} when is_list(findings) -> length(findings)
        _ -> 1
      end
      acc + result_findings
    end)

    %{
      cross_domain_synthesis: "Analysis completed across #{length(domains)} domains",
      total_findings: findings_count,
      domain_coverage: domains,
      synthesis_confidence: calculate_average_confidence(agent_results)
    }
  end

  defp notify_task_completion(result) do
    # Notify the investigation system
    send(PrismaticTrinityNexus.AIPipeline, {:task_result, result.investigation_id, result})
  end

  defp handle_agent_allocation_failure(task, reason, state) do
    if task.retry_count < @task_retry_limit do
      # Requeue with incremented retry count
      updated_task = %{task | retry_count: task.retry_count + 1}
      new_queue = :queue.in(updated_task, state.task_queue)
      %{state | task_queue: new_queue}
    else
      # Mark as failed due to allocation failure
      failed_result = %{
        task_id: task.id,
        status: :failed,
        error: {:agent_allocation_failed, reason},
        failed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      new_history = Map.put(state.task_history, task.id, failed_result)
      %{state | task_history: new_history}
    end
  end

  defp remove_task_from_queue(task_id, state) do
    # Remove task from queue - simplified implementation
    queue_items = :queue.to_list(state.task_queue)
    filtered_items = Enum.reject(queue_items, fn task -> task.id == task_id end)
    new_queue = :queue.from_list(filtered_items)

    %{state | task_queue: new_queue}
  end

  defp cancel_active_task(task_id, active_task, state) do
    # Cancel timeout
    if active_task.timeout_ref do
      Process.cancel_timer(active_task.timeout_ref)
    end

    # Update workload
    agents = active_task.assigned_agents
    new_workload = update_agent_workload(agents, state.agent_workload, :decrement)

    # Mark as cancelled
    cancelled_result = %{
      task_id: task_id,
      status: :cancelled,
      cancelled_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_history = Map.put(state.task_history, task_id, cancelled_result)
    new_active_tasks = Map.delete(state.active_tasks, task_id)

    %{
      state |
      active_tasks: new_active_tasks,
      task_history: new_history,
      agent_workload: new_workload
    }
  end

  defp generate_task_id do
    :crypto.strong_rand_bytes(12) |> Base.url_encode64(padding: false)
  end

  defp schedule_task_processing do
    Process.send_after(__MODULE__, :process_task_queue, 1000) # Process every 1 second
  end
end
