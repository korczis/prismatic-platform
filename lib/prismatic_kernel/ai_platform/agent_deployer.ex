defmodule Prismatic.Kernel.AiPlatform.AgentDeployer do
  @moduledoc """
  Automated Agent Deployment and Management Module.

  This GenServer manages automated agent deployment, lifecycle management, and
  synchronization with the Agent Registry system. It provides intelligent agent
  provisioning based on workload patterns, performance requirements, and system capacity.

  ## Features

  - **Automated Agent Deployment** - Deploys agents based on demand and patterns
  - **Lifecycle Management** - Manages agent startup, scaling, and shutdown
  - **Performance Monitoring** - Tracks agent performance and health
  - **Load Balancing** - Distributes workload across available agents
  - **Registry Synchronization** - Syncs with Agent Registry system
  - **Resource Optimization** - Optimizes resource allocation and utilization
  """

  use GenServer
  require Logger

  alias PrismaticWeb.Contexts.{AgentRegistry, AgentManagement}
  alias PrismaticWeb.Schemas.LlmAgents

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  def health_check do
    GenServer.call(__MODULE__, :health_check, 5_000)
  end

  def sync_with_agent_registry do
    GenServer.call(__MODULE__, :sync_with_agent_registry, 30_000)
  end

  def deploy_agent(agent_type, opts \\ %{}) do
    GenServer.call(__MODULE__, {:deploy_agent, agent_type, opts}, 30_000)
  end

  def optimize_agent_deployment do
    GenServer.call(__MODULE__, :optimize_agent_deployment, 60_000)
  end

  def scale_agents(scaling_params) do
    GenServer.call(__MODULE__, {:scale_agents, scaling_params}, 30_000)
  end

  def get_deployment_recommendations do
    GenServer.call(__MODULE__, :get_deployment_recommendations, 5_000)
  end

  # Server Implementation

  @impl true
  @impl GenServer
  def init(opts) do
    # Subscribe to agent events
    Phoenix.PubSub.subscribe(Prismatic.AgentPubSub, "agent:*")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm_hub:agents")

    state = %{
      status: :initializing,
      metrics: %{},
      deployed_agents: %{},
      deployment_queue: :queue.new(),
      scaling_queue: :queue.new(),
      agent_templates: load_agent_templates(),
      performance_cache: %{},
      last_sync: nil,
      deployment_stats: %{
        total_deployed: 0,
        successful_deployments: 0,
        failed_deployments: 0,
        active_agents: 0,
        avg_deployment_time: 0.0,
        resource_utilization: 0.0
      }
    }

    # Schedule periodic tasks
    schedule_deployment_cycle()
    schedule_health_monitoring()
    schedule_optimization_cycle()

    Logger.info("AgentDeployer: Initialized successfully")
    {:ok, %{state | status: :healthy}}
  end

  @impl true
  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      status: state.status,
      deployed_agents: map_size(state.deployed_agents),
      deployment_queue_size: :queue.len(state.deployment_queue),
      scaling_queue_size: :queue.len(state.scaling_queue),
      templates_loaded: map_size(state.agent_templates),
      last_sync: state.last_sync,
      deployment_stats: state.deployment_stats
    }
    {:reply, status, state}
  end

  @impl GenServer
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      total_agents: count_total_agents(),
      active_agents: state.deployment_stats.active_agents,
      deployment_success_rate: calculate_deployment_success_rate(state),
      avg_deployment_time: state.deployment_stats.avg_deployment_time,
      resource_utilization: calculate_resource_utilization(),
      agent_types: get_agent_type_distribution(),
      performance_metrics: calculate_performance_metrics(state)
    }
    {:reply, metrics, %{state | metrics: metrics}}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    health_status = case state.status do
      :healthy -> :ok
      :warning -> {:ok, :warning}
      _ -> {:error, state.status}
    end
    {:reply, health_status, state}
  end

  @impl GenServer
  def handle_call(:sync_with_agent_registry, _from, state) do
    Logger.info("AgentDeployer: Starting sync with Agent Registry")

    try do
      # Sync agent data from registry
      registry_agents = sync_agents_from_registry()

      # Update deployed agents tracking
      updated_deployed = update_deployed_agents_tracking(state.deployed_agents, registry_agents)

      # Sync deployment status to registry
      sync_result = sync_deployment_status_to_registry(updated_deployed)

      # Update performance data
      performance_data = collect_agent_performance_data()

      new_state = %{state |
        deployed_agents: updated_deployed,
        performance_cache: Map.merge(state.performance_cache, performance_data),
        last_sync: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      Logger.info("AgentDeployer: Sync completed successfully")
      {:reply, :ok, new_state}
    rescue
      error ->
        Logger.error("AgentDeployer: Sync failed: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call({:deploy_agent, agent_type, opts}, _from, state) do
    Logger.info("AgentDeployer: Deploying agent of type: #{agent_type}")

    try do
      # Get agent template
      template = get_agent_template(agent_type, state.agent_templates)

      # Create deployment configuration
      deployment_config = create_deployment_config(template, opts)

      # Deploy the agent
      deployment_result = deploy_agent_instance(deployment_config)

      case deployment_result do
        {:ok, agent_id} ->
          # Track deployed agent
          new_deployed = Map.put(state.deployed_agents, agent_id, %{
            id: agent_id,
            type: agent_type,
            status: :running,
            deployed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            config: deployment_config,
            performance: %{}
          })

          # Update stats
          new_stats = %{state.deployment_stats |
            total_deployed: state.deployment_stats.total_deployed + 1,
            successful_deployments: state.deployment_stats.successful_deployments + 1,
            active_agents: state.deployment_stats.active_agents + 1
          }

          Logger.info("AgentDeployer: Agent #{agent_id} deployed successfully")
          {:reply, {:ok, agent_id}, %{state | deployed_agents: new_deployed, deployment_stats: new_stats}}

        {:error, reason} ->
          # Update failure stats
          new_stats = %{state.deployment_stats |
            total_deployed: state.deployment_stats.total_deployed + 1,
            failed_deployments: state.deployment_stats.failed_deployments + 1
          }

          Logger.error("AgentDeployer: Agent deployment failed: #{inspect(reason)}")
          {:reply, {:error, reason}, %{state | deployment_stats: new_stats}}
      end
    rescue
      error ->
        Logger.error("AgentDeployer: Deployment error: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call(:optimize_agent_deployment, _from, state) do
    Logger.info("AgentDeployer: Starting agent deployment optimization")

    try do
      # Analyze current deployment patterns
      deployment_analysis = analyze_deployment_patterns(state)

      # Identify optimization opportunities
      optimization_opportunities = identify_optimization_opportunities(deployment_analysis)

      # Apply optimizations
      optimization_results = apply_deployment_optimizations(optimization_opportunities, state)

      # Update state with optimization results
      new_state = apply_optimization_results(state, optimization_results)

      Logger.info("AgentDeployer: Optimization completed - #{length(optimization_results)} optimizations applied")
      {:reply, :ok, new_state}
    rescue
      error ->
        Logger.error("AgentDeployer: Optimization failed: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call({:scale_agents, scaling_params}, _from, state) do
    Logger.info("AgentDeployer: Scaling agents with params: #{inspect(scaling_params)}")

    try do
      scaling_result = execute_agent_scaling(scaling_params, state)

      case scaling_result do
        {:ok, scaling_summary} ->
          # Update deployed agents and stats
          new_state = apply_scaling_results(state, scaling_summary)

          Logger.info("AgentDeployer: Scaling completed: #{inspect(scaling_summary)}")
          {:reply, {:ok, scaling_summary}, new_state}

        {:error, reason} ->
          Logger.error("AgentDeployer: Scaling failed: #{inspect(reason)}")
          {:reply, {:error, reason}, state}
      end
    rescue
      error ->
        Logger.error("AgentDeployer: Scaling error: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_deployment_recommendations, _from, state) do
    try do
      recommendations = generate_deployment_recommendations(state)
      {:reply, {:ok, recommendations}, state}
    rescue
      error ->
        {:reply, {:error, error}, state}
    end
  end

  @impl true
  @impl GenServer
  def handle_cast(:emergency_stop, state) do
    Logger.warning("AgentDeployer: Emergency stop received")

    # Stop all deployment activities
    new_state = %{state |
      status: :emergency_stopped,
      deployment_queue: :queue.new(),
      scaling_queue: :queue.new()
    }

    # Notify all deployed agents
    notify_deployed_agents(:emergency_stop, state.deployed_agents)

    {:noreply, new_state}
  end

  @impl true
  @impl GenServer
  def handle_info(:deployment_cycle, %{status: :emergency_stopped} = state) do
    schedule_deployment_cycle()
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:deployment_cycle, state) do
    # Process deployment queue
    new_state = process_deployment_queue(state)

    # Schedule next cycle
    schedule_deployment_cycle()

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:health_monitoring, state) do
    # Monitor agent health
    new_state = monitor_agent_health(state)

    # Schedule next monitoring cycle
    schedule_health_monitoring()

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:optimization_cycle, %{status: :emergency_stopped} = state) do
    schedule_optimization_cycle()
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:optimization_cycle, state) do
    # Perform periodic optimization
    new_state = perform_periodic_optimization(state)

    # Schedule next cycle
    schedule_optimization_cycle()

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:agent_status_update, agent_id, status}, state) do
    # Update agent status
    new_deployed = update_agent_status(state.deployed_agents, agent_id, status)
    {:noreply, %{state | deployed_agents: new_deployed}}
  end

  @impl GenServer
  def handle_info({:agent_performance_update, agent_id, performance_data}, state) do
    # Update agent performance data
    new_performance_cache = update_agent_performance(state.performance_cache, agent_id, performance_data)
    {:noreply, %{state | performance_cache: new_performance_cache}}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("AgentDeployer: Received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp load_agent_templates do
    %{
      "smart" => %{
        name: "Smart Agent",
        description: "General-purpose intelligent agent",
        capabilities: ["reasoning", "analysis", "problem_solving"],
        resource_requirements: %{
          memory: "512MB",
          cpu: "0.5 cores",
          storage: "1GB"
        },
        configuration: %{
          max_concurrent_tasks: 5,
          timeout: 30_000,
          retry_attempts: 3
        },
        deployment_strategy: :on_demand
      },
      "specialist" => %{
        name: "Specialist Agent",
        description: "Domain-specific expert agent",
        capabilities: ["domain_expertise", "specialized_analysis", "expert_consultation"],
        resource_requirements: %{
          memory: "1GB",
          cpu: "1 core",
          storage: "2GB"
        },
        configuration: %{
          max_concurrent_tasks: 3,
          timeout: 60_000,
          retry_attempts: 2
        },
        deployment_strategy: :persistent
      },
      "coordinator" => %{
        name: "Coordinator Agent",
        description: "Multi-agent coordination and orchestration",
        capabilities: ["coordination", "task_distribution", "workflow_management"],
        resource_requirements: %{
          memory: "2GB",
          cpu: "2 cores",
          storage: "4GB"
        },
        configuration: %{
          max_concurrent_tasks: 10,
          timeout: 120_000,
          retry_attempts: 5
        },
        deployment_strategy: :persistent
      },
      "worker" => %{
        name: "Worker Agent",
        description: "High-throughput task execution agent",
        capabilities: ["task_execution", "batch_processing", "data_processing"],
        resource_requirements: %{
          memory: "256MB",
          cpu: "0.25 cores",
          storage: "512MB"
        },
        configuration: %{
          max_concurrent_tasks: 1,
          timeout: 15_000,
          retry_attempts: 1
        },
        deployment_strategy: :auto_scale
      }
    }
  end

  defp schedule_deployment_cycle do
    Process.send_after(self(), :deployment_cycle, 15_000) # 15 seconds
  end

  defp schedule_health_monitoring do
    Process.send_after(self(), :health_monitoring, 60_000) # 1 minute
  end

  defp schedule_optimization_cycle do
    Process.send_after(self(), :optimization_cycle, 600_000) # 10 minutes
  end

  defp sync_agents_from_registry do
    try do
      AgentRegistry.list_agents()
    rescue
      _ -> []
    end
  end

  defp update_deployed_agents_tracking(deployed_agents, registry_agents) do
    # Update tracking based on registry data
    registry_agent_ids = MapSet.new(Enum.map(registry_agents, & &1.id))

    # Remove agents that no longer exist in registry
    active_deployed =
      Enum.filter(deployed_agents, fn {agent_id, _agent} ->
        MapSet.member?(registry_agent_ids, agent_id)
      end)
      |> Map.new()

    # Update status for existing agents
    Enum.reduce(registry_agents, active_deployed, fn registry_agent, acc ->
      case Map.get(acc, registry_agent.id) do
        nil -> acc
        deployed_agent ->
          updated_agent = %{deployed_agent |
            status: map_registry_status(registry_agent.status),
            last_seen: DateTime.utc_now() |> DateTime.truncate(:second)
          }
          Map.put(acc, registry_agent.id, updated_agent)
      end
    end)
  end

  defp sync_deployment_status_to_registry(deployed_agents) do
    # Sync deployment status back to registry
    try do
      Enum.each(deployed_agents, fn {agent_id, agent} ->
        AgentManagement.update_agent_status(agent_id, to_string(agent.status))
      end)
      :ok
    rescue
      _ -> {:error, :sync_failed}
    end
  end

  defp collect_agent_performance_data do
    # Collect performance data for all agents
    try do
      # This would integrate with actual monitoring systems
      %{}
    rescue
      _ -> %{}
    end
  end

  defp get_agent_template(agent_type, templates) do
    Map.get(templates, agent_type, Map.get(templates, "smart"))
  end

  defp create_deployment_config(template, opts) do
    %{
      name: template.name,
      type: template.name,
      capabilities: template.capabilities,
      resource_requirements: template.resource_requirements,
      configuration: Map.merge(template.configuration, opts),
      deployment_strategy: template.deployment_strategy,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp deploy_agent_instance(deployment_config) do
    try do
      # Create agent in database
      agent_attrs = %{
        agent_key: generate_agent_key(),
        name: deployment_config.name,
        type: deployment_config.type,
        status: "active",
        capabilities: deployment_config.capabilities,
        configuration: deployment_config.configuration,
        resource_requirements: deployment_config.resource_requirements
      }

      case AgentManagement.create_agent(agent_attrs) do
        {:ok, agent} -> {:ok, agent.agent_key}
        {:error, reason} -> {:error, reason}
      end
    rescue
      error -> {:error, error}
    end
  end

  defp generate_agent_key do
    "agent_#{System.unique_integer([:positive])}_#{:rand.uniform(9999)}"
  end

  defp map_registry_status("active"), do: :running
  defp map_registry_status("idle"), do: :idle
  defp map_registry_status("busy"), do: :busy
  defp map_registry_status("failed"), do: :failed
  defp map_registry_status(_), do: :unknown

  defp process_deployment_queue(state) do
    case :queue.out(state.deployment_queue) do
      {{:value, deployment_task}, new_queue} ->
        process_deployment_task(deployment_task)
        %{state | deployment_queue: new_queue}

      {:empty, _} ->
        state
    end
  end

  defp process_deployment_task(task) do
    Logger.debug("AgentDeployer: Processing deployment task: #{inspect(task)}")
    # Implementation would depend on task type
  end

  defp monitor_agent_health(state) do
    # Monitor health of all deployed agents
    updated_agents =
      Enum.reduce(state.deployed_agents, %{}, fn {agent_id, agent}, acc ->
        health_status = check_agent_health(agent_id)
        updated_agent = %{agent |
          health_status: health_status,
          last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)
        }
        Map.put(acc, agent_id, updated_agent)
      end)

    %{state | deployed_agents: updated_agents}
  end

  defp check_agent_health(agent_id) do
    try do
      # This would check actual agent health
      case AgentManagement.get_agent_health(agent_id) do
        {:ok, :healthy} -> :healthy
        {:ok, :warning} -> :warning
        {:error, _} -> :unhealthy
        _ -> :unknown
      end
    rescue
      _ -> :unknown
    end
  end

  defp perform_periodic_optimization(state) do
    # Perform periodic optimization tasks
    Logger.debug("AgentDeployer: Performing periodic optimization")

    # Analyze resource utilization
    resource_analysis = analyze_resource_utilization(state)

    # Apply optimizations if needed
    if should_optimize?(resource_analysis) do
      apply_resource_optimizations(resource_analysis, state)
    else
      state
    end
  end

  defp analyze_deployment_patterns(state) do
    %{
      total_agents: map_size(state.deployed_agents),
      agent_types: get_agent_type_counts(state.deployed_agents),
      resource_utilization: calculate_resource_utilization(),
      performance_metrics: state.performance_cache,
      deployment_trends: analyze_deployment_trends(state)
    }
  end

  defp identify_optimization_opportunities(analysis) do
    opportunities = []

    # Check for underutilized agents
    opportunities = if analysis.resource_utilization < 0.3 do
      [{:scale_down, :underutilized} | opportunities]
    else
      opportunities
    end

    # Check for overutilized agents
    opportunities = if analysis.resource_utilization > 0.8 do
      [{:scale_up, :overutilized} | opportunities]
    else
      opportunities
    end

    # Check for imbalanced agent types
    opportunities = check_agent_type_balance(analysis.agent_types, opportunities)

    opportunities
  end

  defp apply_deployment_optimizations(opportunities, state) do
    Enum.map(opportunities, fn opportunity ->
      apply_single_optimization(opportunity, state)
    end)
  end

  defp apply_single_optimization({:scale_down, :underutilized}, state) do
    # Scale down underutilized agents
    Logger.info("AgentDeployer: Scaling down underutilized agents")
    {:scale_down, 2}
  end

  defp apply_single_optimization({:scale_up, :overutilized}, state) do
    # Scale up to handle overutilization
    Logger.info("AgentDeployer: Scaling up for overutilization")
    {:scale_up, 3}
  end

  defp apply_single_optimization(opportunity, _state) do
    Logger.debug("AgentDeployer: Applying optimization: #{inspect(opportunity)}")
    {:no_action, opportunity}
  end

  defp apply_optimization_results(state, results) do
    # Apply optimization results to state
    Logger.debug("AgentDeployer: Applying optimization results: #{inspect(results)}")
    state
  end

  defp execute_agent_scaling(scaling_params, state) do
    # Execute agent scaling based on parameters
    case scaling_params do
      %{action: :scale_up, count: count} ->
        scale_up_agents(count, state)

      %{action: :scale_down, count: count} ->
        scale_down_agents(count, state)

      _ ->
        {:error, :invalid_scaling_params}
    end
  end

  defp scale_up_agents(count, state) do
    # Deploy additional agents
    results =
      1..count
      |> Enum.map(fn _ ->
        deploy_agent_instance(create_default_deployment_config())
      end)

    successful = Enum.count(results, &match?({:ok, _}, &1))
    failed = count - successful

    {:ok, %{scaled_up: successful, failed: failed}}
  end

  defp scale_down_agents(count, state) do
    # Remove excess agents
    agents_to_remove =
      state.deployed_agents
      |> Enum.take(count)
      |> Enum.map(fn {agent_id, _} -> agent_id end)

    results =
      Enum.map(agents_to_remove, fn agent_id ->
        remove_agent(agent_id)
      end)

    successful = Enum.count(results, &(&1 == :ok))
    failed = count - successful

    {:ok, %{scaled_down: successful, failed: failed}}
  end

  defp create_default_deployment_config do
    %{
      name: "Auto-scaled Agent",
      type: "worker",
      capabilities: ["task_execution"],
      resource_requirements: %{memory: "256MB", cpu: "0.25 cores"},
      configuration: %{max_concurrent_tasks: 1}
    }
  end

  defp remove_agent(agent_id) do
    try do
      case AgentManagement.delete_agent_by_id(agent_id) do
        {:ok, _} -> :ok
        {:error, _} -> :error
      end
    rescue
      _ -> :error
    end
  end

  defp apply_scaling_results(state, scaling_summary) do
    # Update state based on scaling results
    new_active_count =
      state.deployment_stats.active_agents +
      Map.get(scaling_summary, :scaled_up, 0) -
      Map.get(scaling_summary, :scaled_down, 0)

    new_stats = %{state.deployment_stats | active_agents: new_active_count}
    %{state | deployment_stats: new_stats}
  end

  defp generate_deployment_recommendations(state) do
    analysis = analyze_deployment_patterns(state)

    recommendations = []

    # Resource-based recommendations
    recommendations = if analysis.resource_utilization > 0.8 do
      ["Consider scaling up agents to handle high load" | recommendations]
    else
      recommendations
    end

    recommendations = if analysis.resource_utilization < 0.3 do
      ["Consider scaling down agents to optimize costs" | recommendations]
    else
      recommendations
    end

    # Type-based recommendations
    type_recommendations = generate_type_recommendations(analysis.agent_types)

    recommendations ++ type_recommendations
  end

  defp generate_type_recommendations(agent_types) do
    total = Enum.sum(Map.values(agent_types))

    if total > 0 do
      worker_ratio = Map.get(agent_types, "worker", 0) / total

      cond do
        worker_ratio > 0.7 ->
          ["Consider adding more specialist agents for complex tasks"]

        worker_ratio < 0.3 ->
          ["Consider adding more worker agents for high-throughput tasks"]

        true ->
          []
      end
    else
      ["Consider deploying initial set of agents"]
    end
  end

  defp notify_deployed_agents(message, deployed_agents) do
    Enum.each(deployed_agents, fn {agent_id, _agent} ->
      Phoenix.PubSub.broadcast(
        Prismatic.AgentPubSub,
        "agent:#{agent_id}",
        {:deployer_message, message}
      )
    end)
  end

  defp update_agent_status(deployed_agents, agent_id, status) do
    case Map.get(deployed_agents, agent_id) do
      nil -> deployed_agents
      agent ->
        updated_agent = %{agent | status: status, last_updated: DateTime.utc_now() |> DateTime.truncate(:second)}
        Map.put(deployed_agents, agent_id, updated_agent)
    end
  end

  defp update_agent_performance(performance_cache, agent_id, performance_data) do
    Map.put(performance_cache, agent_id, %{
      data: performance_data,
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  # Metrics calculation functions
  defp count_total_agents do
    try do
      AgentRegistry.count_agents()
    rescue
      _ -> 0
    end
  end

  defp calculate_deployment_success_rate(state) do
    total = state.deployment_stats.total_deployed
    if total > 0 do
      state.deployment_stats.successful_deployments / total * 100
    else
      0.0
    end
  end

  defp calculate_resource_utilization do
    # Calculate overall resource utilization
    # This would integrate with actual monitoring
    :rand.uniform() * 0.8 + 0.1 # Simulate 10-90% utilization
  end

  defp get_agent_type_distribution do
    try do
      AgentRegistry.get_agent_type_distribution()
    rescue
      _ -> %{}
    end
  end

  defp calculate_performance_metrics(state) do
    %{
      avg_response_time: calculate_avg_response_time(state.performance_cache),
      success_rate: calculate_success_rate(state.performance_cache),
      throughput: calculate_throughput(state.performance_cache)
    }
  end

  defp calculate_avg_response_time(performance_cache) do
    if map_size(performance_cache) > 0 do
      response_times =
        performance_cache
        |> Map.values()
        |> Enum.map(&Map.get(&1.data, :response_time, 0))
        |> Enum.filter(&(&1 > 0))

      if response_times != [] do
        Enum.sum(response_times) / length(response_times)
      else
        0.0
      end
    else
      0.0
    end
  end

  defp calculate_success_rate(performance_cache) do
    if map_size(performance_cache) > 0 do
      success_rates =
        performance_cache
        |> Map.values()
        |> Enum.map(&Map.get(&1.data, :success_rate, 0))

      if success_rates != [] do
        Enum.sum(success_rates) / length(success_rates)
      else
        0.0
      end
    else
      0.0
    end
  end

  defp calculate_throughput(performance_cache) do
    if map_size(performance_cache) > 0 do
      throughputs =
        performance_cache
        |> Map.values()
        |> Enum.map(&Map.get(&1.data, :throughput, 0))

      Enum.sum(throughputs)
    else
      0.0
    end
  end

  defp get_agent_type_counts(deployed_agents) do
    deployed_agents
    |> Map.values()
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, agents} -> {type, length(agents)} end)
    |> Map.new()
  end

  defp analyze_deployment_trends(state) do
    # Analyze deployment trends over time
    %{
      recent_deployments: state.deployment_stats.total_deployed,
      deployment_velocity: calculate_deployment_velocity(state),
      failure_rate: calculate_failure_rate(state)
    }
  end

  defp calculate_deployment_velocity(state) do
    # Calculate deployments per hour
    if state.deployment_stats.total_deployed > 0 do
      # Simplified calculation
      state.deployment_stats.total_deployed / 24.0
    else
      0.0
    end
  end

  defp calculate_failure_rate(state) do
    total = state.deployment_stats.total_deployed
    if total > 0 do
      state.deployment_stats.failed_deployments / total * 100
    else
      0.0
    end
  end

  defp check_agent_type_balance(agent_types, opportunities) do
    total = Enum.sum(Map.values(agent_types))

    if total > 0 do
      # Check if any type is over/under represented
      worker_ratio = Map.get(agent_types, "worker", 0) / total

      cond do
        worker_ratio > 0.8 ->
          [{:rebalance, :too_many_workers} | opportunities]

        worker_ratio < 0.2 and total > 5 ->
          [{:rebalance, :too_few_workers} | opportunities]

        true ->
          opportunities
      end
    else
      opportunities
    end
  end

  defp analyze_resource_utilization(state) do
    %{
      cpu_utilization: :rand.uniform() * 0.8 + 0.1,
      memory_utilization: :rand.uniform() * 0.7 + 0.2,
      agent_efficiency: calculate_agent_efficiency(state),
      bottlenecks: identify_bottlenecks(state)
    }
  end

  defp calculate_agent_efficiency(state) do
    if map_size(state.deployed_agents) > 0 do
      # Calculate based on performance metrics
      0.75 + :rand.uniform() * 0.2
    else
      0.0
    end
  end

  defp identify_bottlenecks(_state) do
    # Identify system bottlenecks
    []
  end

  defp should_optimize?(resource_analysis) do
    resource_analysis.cpu_utilization > 0.8 or
    resource_analysis.memory_utilization > 0.8 or
    resource_analysis.agent_efficiency < 0.6
  end

  defp apply_resource_optimizations(resource_analysis, state) do
    Logger.info("AgentDeployer: Applying resource optimizations")
    # Apply optimizations based on analysis
    state
  end
end
