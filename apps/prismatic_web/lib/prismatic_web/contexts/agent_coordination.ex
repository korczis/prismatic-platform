# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Agent coordination demo data — randomness drives synthetic agent state.
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Agent coordination demo data — Enum.random selects synthetic test agents.
defmodule PrismaticWeb.AgentCoordination do
  @moduledoc """
  Agent Coordination Context - Backend support for Agent Coordination Visualizer

  Provides functions for managing agent states, network topology, coordination events,
  and task execution monitoring for the Agent Coordination Visualizer (Deliverable 3).
  """

  alias Phoenix.PubSub

  require Logger

  # Mock data for demo purposes - in production this would connect to actual agent systems
  @agent_types [
    "osint_specialist",
    "data_analyst",
    "security_auditor",
    "performance_optimizer",
    "storage_coordinator",
    "network_monitor",
    "task_executor",
    "intelligence_operative",
    "consolidation_architect",
    "migration_specialist",
    "ui_coordinator",
    "database_specialist"
  ]

  @agent_capabilities [
    "data_processing",
    "network_analysis",
    "security_scanning",
    "performance_monitoring",
    "task_coordination",
    "intelligence_gathering",
    "data_migration",
    "ui_optimization",
    "system_monitoring",
    "real_time_analysis",
    "threat_detection",
    "compliance_checking"
  ]

  @coordination_event_types [
    "task_started",
    "task_completed",
    "task_failed",
    "agent_connected",
    "agent_disconnected",
    "coordination_request",
    "resource_allocation",
    "performance_alert",
    "security_event",
    "system_update"
  ]

  # Public API

  @doc """
  Get all agent states with current status and metadata
  """
  @spec get_all_agent_states() :: {:ok, term()} | {:error, term()}
  def get_all_agent_states do
    # In production, this would query actual agent registry
    generate_mock_agent_states(180)
  end

  @doc """
  Get network topology including nodes, edges, and clusters
  """
  @spec get_network_topology() :: {:ok, term()} | {:error, term()}
  def get_network_topology do
    agents = get_all_agent_states()

    nodes =
      Enum.map(agents, fn {id, state} ->
        %{
          id: id,
          label: truncate_id(id),
          type: state.metadata.type,
          status: state.status,
          x: :rand.uniform(800),
          y: :rand.uniform(600),
          size: calculate_node_size(state),
          color: get_status_color(state.status),
          metadata: state.metadata
        }
      end)

    edges = generate_network_edges(nodes)
    clusters = identify_clusters(nodes, edges)

    %{
      nodes: nodes,
      edges: edges,
      clusters: clusters
    }
  end

  @doc """
  Get recent coordination events for the event log
  """
  @spec get_recent_coordination_events(term()) :: {:ok, term()} | {:error, term()}
  def get_recent_coordination_events(limit \\ 100) do
    # In production, this would query event store
    generate_mock_coordination_events(limit)
  end

  @doc """
  Get currently active tasks across all agents
  """
  @spec get_active_tasks() :: {:ok, term()} | {:error, term()}
  def get_active_tasks do
    # In production, this would query task management system
    generate_mock_active_tasks(25)
  end

  @doc """
  Get detailed information about a specific agent
  """
  @spec get_agent_details(term()) :: {:ok, term()} | {:error, term()}
  def get_agent_details(agent_id) do
    agent_states = get_all_agent_states()

    case Map.get(agent_states, agent_id) do
      nil ->
        %{
          id: agent_id,
          status: "unknown",
          type: "unknown",
          capabilities: [],
          current_task: nil,
          performance_metrics: %{},
          last_seen: nil
        }

      state ->
        %{
          id: agent_id,
          status: state.status,
          type: state.metadata.type,
          capabilities: state.metadata.capabilities,
          current_task: state.metadata.current_task,
          performance_metrics: state.metadata.performance_metrics,
          last_seen: state.updated_at,
          uptime: calculate_uptime(state.metadata.started_at),
          total_tasks_completed: state.metadata.total_tasks_completed || 0,
          success_rate: state.metadata.success_rate || 100.0
        }
    end
  end

  @doc """
  Calculate coordination metrics from current state
  """
  @spec calculate_coordination_metrics(term(), term(), term()) :: term()
  def calculate_coordination_metrics(agent_states, active_tasks, coordination_events) do
    total_agents = map_size(agent_states)

    agent_status_counts = count_agents_by_status(agent_states)
    task_status_counts = count_tasks_by_status(active_tasks)

    events_per_minute = calculate_events_per_minute(coordination_events)
    avg_task_duration = calculate_average_task_duration(active_tasks)

    %{
      total_agents: total_agents,
      active_agents: agent_status_counts["active"] || 0,
      idle_agents: agent_status_counts["idle"] || 0,
      failed_agents: agent_status_counts["failed"] || 0,
      total_tasks: map_size(active_tasks),
      running_tasks: task_status_counts["running"] || 0,
      completed_tasks: task_status_counts["completed"] || 0,
      failed_tasks: task_status_counts["failed"] || 0,
      coordination_events_per_minute: events_per_minute,
      average_task_duration: avg_task_duration
    }
  end

  @doc """
  Calculate task statistics for monitoring
  """
  @spec calculate_task_statistics(term()) :: term()
  def calculate_task_statistics(active_tasks) do
    by_status =
      active_tasks
      |> Enum.group_by(fn {_id, task} -> task.status end)
      |> Map.new(fn {status, tasks} -> {status, length(tasks)} end)

    by_agent_type =
      active_tasks
      |> Enum.group_by(fn {_id, task} ->
        # Extract agent type from agent_id or metadata
        task.agent_id |> String.split("_") |> List.first()
      end)
      |> Map.new(fn {type, tasks} -> {type, length(tasks)} end)

    recent_completions =
      generate_mock_recent_completions(10)

    %{
      by_status: by_status,
      by_agent_type: by_agent_type,
      recent_completions: recent_completions
    }
  end

  @doc """
  Pause a running task
  """
  @spec pause_task(term()) :: term()
  def pause_task(task_id) do
    # In production, this would send pause command to task management system
    Logger.info("Pausing task: #{task_id}")

    # Simulate success/failure
    if :rand.uniform() > 0.1 do
      broadcast_task_event(task_id, "paused", "system", %{reason: "user_request"})
      {:ok, %{id: task_id, status: "paused"}}
    else
      {:error, "Task not found or already completed"}
    end
  end

  @doc """
  Resume a paused task
  """
  @spec resume_task(term()) :: term()
  def resume_task(task_id) do
    # In production, this would send resume command to task management system
    Logger.info("Resuming task: #{task_id}")

    # Simulate success/failure
    if :rand.uniform() > 0.1 do
      broadcast_task_event(task_id, "resumed", "system", %{reason: "user_request"})
      {:ok, %{id: task_id, status: "running"}}
    else
      {:error, "Task not found or cannot be resumed"}
    end
  end

  # Private Functions

  defp generate_mock_agent_states(count) do
    Enum.reduce(1..count, %{}, fn _i, acc ->
      agent_id = "agent_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"

      # Bias toward active
      status = Enum.random(["active", "active", "active", "idle", "idle", "failed"])
      type = Enum.random(@agent_types)
      capabilities = Enum.take_random(@agent_capabilities, :rand.uniform(4) + 1)

      state = %{
        status: status,
        metadata: %{
          type: type,
          capabilities: capabilities,
          current_task: if(status == "active", do: "task_#{:rand.uniform(1000)}"),
          started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-:rand.uniform(86_400), :second),
          performance_metrics: %{
            cpu_usage: :rand.uniform(100),
            memory_usage: :rand.uniform(100),
            tasks_per_hour: :rand.uniform(50),
            success_rate: 85.0 + :rand.uniform() * 15.0
          },
          total_tasks_completed: :rand.uniform(500),
          success_rate: 85.0 + :rand.uniform() * 15.0
        },
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-:rand.uniform(300), :second)
      }

      Map.put(acc, agent_id, state)
    end)
  end

  defp generate_network_edges(nodes) do
    # Generate edges based on agent types and capabilities
    node_count = length(nodes)
    # Limit edges for performance
    edge_count = min(node_count * 2, 300)

    1..edge_count
    |> Enum.reduce([], fn _i, acc ->
      source = Enum.random(nodes)
      target = Enum.random(nodes)

      # Don't create self-loops
      if source.id == target.id do
        acc
      else
        edge = %{
          id: "edge_#{source.id}_#{target.id}",
          source: source.id,
          target: target.id,
          strength: calculate_edge_strength(source, target),
          type: determine_edge_type(source, target)
        }

        [edge | acc]
      end
    end)
    |> Enum.uniq_by(fn edge -> {edge.source, edge.target} end)
  end

  defp identify_clusters(nodes, _edges) do
    # Simple clustering based on agent types
    nodes
    |> Enum.group_by(fn node -> node.type end)
    |> Enum.map(fn {type, cluster_nodes} ->
      %{
        id: "cluster_#{type}",
        label: type |> String.replace("_", " ") |> String.capitalize(),
        nodes: Enum.map(cluster_nodes, & &1.id),
        color: get_cluster_color(type)
      }
    end)
  end

  defp generate_mock_coordination_events(limit) do
    1..limit
    |> Enum.map(fn _i ->
      event_type = Enum.random(@coordination_event_types)

      %{
        id: "event_#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}",
        type: event_type,
        message: generate_event_message(event_type),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-:rand.uniform(3600), :second),
        agent_id: "agent_#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}",
        metadata: %{
          priority: Enum.random(["low", "medium", "high"]),
          source: Enum.random(["system", "user", "agent", "scheduler"])
        }
      }
    end)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
  end

  defp generate_mock_active_tasks(count) do
    Enum.reduce(1..count, %{}, fn _i, acc ->
      task_id = "task_#{6 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
      agent_id = "agent_#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"

      task = %{
        id: task_id,
        agent_id: agent_id,
        # Bias toward running
        status: Enum.random(["running", "running", "paused"]),
        data: %{
          "description" => generate_task_description(),
          "priority" => Enum.random(["low", "medium", "high"]),
          "progress" => :rand.uniform(100)
        },
        started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-:rand.uniform(7200), :second)
      }

      Map.put(acc, task_id, task)
    end)
  end

  defp generate_mock_recent_completions(count) do
    1..count
    |> Enum.map(fn _i ->
      %{
        task_id: "task_#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}",
        agent_id: "agent_#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}",
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-:rand.uniform(1800), :second),
        duration_seconds: :rand.uniform(300) + 10,
        # Bias toward success
        status: Enum.random(["completed", "completed", "completed", "failed"])
      }
    end)
    |> Enum.sort_by(& &1.completed_at, {:desc, DateTime})
  end

  defp count_agents_by_status(agent_states) do
    agent_states
    |> Enum.group_by(fn {_id, state} -> state.status end)
    |> Map.new(fn {status, agents} -> {status, length(agents)} end)
  end

  defp count_tasks_by_status(active_tasks) do
    active_tasks
    |> Enum.group_by(fn {_id, task} -> task.status end)
    |> Map.new(fn {status, tasks} -> {status, length(tasks)} end)
  end

  defp calculate_events_per_minute(coordination_events) do
    if Enum.empty?(coordination_events) do
      0.0
    else
      now = DateTime.truncate(DateTime.utc_now(), :second)
      one_minute_ago = DateTime.add(now, -60, :second)

      recent_events =
        Enum.filter(coordination_events, fn event ->
          DateTime.after?(event.timestamp, one_minute_ago)
        end)

      length(recent_events) * 1.0
    end
  end

  defp calculate_average_task_duration(active_tasks) do
    if active_tasks == %{} do
      0.0
    else
      now = DateTime.truncate(DateTime.utc_now(), :second)

      durations =
        Enum.map(active_tasks, fn {_id, task} ->
          DateTime.diff(now, task.started_at, :second)
        end)

      Enum.sum(durations) / length(durations)
    end
  end

  defp calculate_uptime(started_at) do
    if started_at do
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(started_at, :second)
    else
      0
    end
  end

  defp calculate_node_size(state) do
    # Base size with adjustments based on performance
    base_size = 10

    performance_bonus =
      case state.metadata.performance_metrics do
        %{tasks_per_hour: tph} when tph > 30 -> 5
        %{tasks_per_hour: tph} when tph > 15 -> 2
        _ -> 0
      end

    status_modifier =
      case state.status do
        "active" -> 3
        "idle" -> 0
        "failed" -> -2
        _ -> 0
      end

    max(base_size + performance_bonus + status_modifier, 5)
  end

  defp get_status_color(status) do
    case status do
      # green-500
      "active" -> "#10b981"
      # yellow-500
      "idle" -> "#f59e0b"
      # red-500
      "failed" -> "#ef4444"
      # gray-500
      _ -> "#6b7280"
    end
  end

  defp get_cluster_color(type) do
    # Generate consistent colors based on type hash
    hash = :erlang.phash2(type, 360)
    "hsl(#{hash}, 70%, 50%)"
  end

  defp calculate_edge_strength(source, target) do
    # Calculate connection strength based on shared capabilities
    shared_capabilities =
      MapSet.intersection(
        MapSet.new(source.metadata.capabilities || []),
        MapSet.new(target.metadata.capabilities || [])
      )

    base_strength = 0.3
    shared_bonus = MapSet.size(shared_capabilities) * 0.2

    type_bonus = if source.type == target.type, do: 0.3, else: 0.0

    min(base_strength + shared_bonus + type_bonus, 1.0)
  end

  defp determine_edge_type(source, target) do
    cond do
      source.type == target.type ->
        "collaboration"

      MapSet.size(
        MapSet.intersection(
          MapSet.new(source.metadata.capabilities || []),
          MapSet.new(target.metadata.capabilities || [])
        )
      ) > 0 ->
        "coordination"

      true ->
        "communication"
    end
  end

  defp generate_event_message(event_type) do
    case event_type do
      "task_started" -> "New task execution initiated"
      "task_completed" -> "Task completed successfully"
      "task_failed" -> "Task execution failed"
      "agent_connected" -> "Agent connected to coordination network"
      "agent_disconnected" -> "Agent disconnected from network"
      "coordination_request" -> "Inter-agent coordination requested"
      "resource_allocation" -> "Resources allocated for task execution"
      "performance_alert" -> "Performance threshold exceeded"
      "security_event" -> "Security event detected"
      "system_update" -> "System configuration updated"
      _ -> "Coordination event occurred"
    end
  end

  defp generate_task_description do
    actions = ["Processing", "Analyzing", "Scanning", "Monitoring", "Optimizing", "Coordinating"]
    subjects = ["data", "network", "security", "performance", "storage", "intelligence"]
    contexts = ["for compliance", "in real-time", "with high priority", "for optimization", "with encryption"]

    action = Enum.random(actions)
    subject = Enum.random(subjects)
    context = Enum.random(contexts)

    "#{action} #{subject} #{context}"
  end

  defp truncate_id(id) do
    String.slice(id, 0, 8) <> "..."
  end

  defp broadcast_task_event(task_id, event_type, agent_id, data) do
    PubSub.broadcast(Prismatic.PubSub, "agents:tasks", {
      :task_event,
      task_id,
      event_type,
      agent_id,
      data
    })
  end
end
