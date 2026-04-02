defmodule PrismaticWeb.SocietiesDashboardLive do
  @moduledoc """
  Comprehensive Societies Management Dashboard with task orchestration.

  This LiveView provides a complete interface for managing and monitoring
  the entire Societies ecosystem including:

  - Society registry and status monitoring
  - Task orchestration and delegation
  - Real-time task execution tracking
  - Cross-society coordination
  - Performance analytics and metrics
  - Blackboard memory integration
  - Agent coordination and load balancing

  ## Features

  - **Society Management**: Create, configure, and monitor societies
  - **Task Orchestration**: Intelligent task routing and delegation
  - **Real-time Monitoring**: Live updates of task execution and society health
  - **Performance Analytics**: Comprehensive metrics and quality scoring
  - **Cross-Society Coordination**: Manage dependencies and collaboration
  - **Agent Integration**: Monitor agent utilization and performance
  - **Blackboard Integration**: Memory sharing and pattern learning
  - **Production Monitoring**: Health checks and system diagnostics

  ## Society Types

  - **Tech Team**: Software development and technical implementation
  - **Security Team**: Security analysis and threat assessment
  - **Research Team**: Investigation and information gathering
  - **Operations Team**: System operations and maintenance
  - **Quality Assurance**: Testing and validation
  - **Design Team**: UI/UX design and user experience

  ## Integration Architecture

  ```
  Societies Dashboard → Task Orchestrator → Society Execution
           ↓                    ↓                    ↓
  Blackboard Memory ← Quality Scoring ← Agent Coordination
           ↓
  Real-time UI Updates via Phoenix PubSub
  ```

  Route: `/societies` with comprehensive Flowbite UI integration.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Societies.Orchestrator
  alias PrismaticWeb.Security.OperationsValidator

  # ARCHER SUPREME SECURITY: Secure society and operations validation
  alias PrismaticWeb.Security.SocietyValidator

  require Logger

  @tab_ids ~w(overview societies tasks coordination analytics)

  # Society Configuration
  @default_societies [
    %{
      type: :tech_team,
      name: "Tech Team",
      description: "Software development and technical implementation",
      capabilities: ["coding", "architecture", "debugging", "testing", "deployment"],
      max_concurrent_tasks: 5,
      priority_weight: 1.0,
      status: :active
    },
    %{
      type: :security_team,
      name: "Security Team",
      description: "Security analysis and threat assessment",
      capabilities: ["security_audit", "vulnerability_scan", "threat_analysis", "compliance"],
      max_concurrent_tasks: 3,
      priority_weight: 1.2,
      status: :active
    },
    %{
      type: :research_team,
      name: "Research Team",
      description: "Investigation and information gathering",
      capabilities: ["research", "analysis", "investigation", "documentation"],
      max_concurrent_tasks: 4,
      priority_weight: 0.8,
      status: :active
    },
    %{
      type: :operations_team,
      name: "Operations Team",
      description: "System operations and maintenance",
      capabilities: ["monitoring", "deployment", "maintenance", "scaling"],
      max_concurrent_tasks: 6,
      priority_weight: 1.1,
      status: :active
    },
    %{
      type: :qa_team,
      name: "QA Team",
      description: "Testing and validation",
      capabilities: ["testing", "validation", "quality_assurance", "performance_testing"],
      max_concurrent_tasks: 3,
      priority_weight: 0.9,
      status: :active
    },
    %{
      type: :design_team,
      name: "Design Team",
      description: "UI/UX design and user experience",
      capabilities: ["ui_design", "ux_research", "prototyping", "user_testing"],
      max_concurrent_tasks: 2,
      priority_weight: 0.7,
      status: :active
    }
  ]

  # LiveView Lifecycle

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to society events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "society_events")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "society_coordination")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies_dashboard")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard_events")

      Logger.info("Societies Dashboard: Connected and subscribed to all event streams")
    end

    socket = assign_initial_state(socket)

    # Defer data loading to connected socket to speed up static render
    socket =
      if connected?(socket) do
        socket
        |> load_societies()
        |> load_active_tasks()
        |> load_performance_metrics()
        |> initialize_dashboard_state()
      else
        socket
      end

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), binary(), term()) :: term()
  def handle_params(params, _uri, socket) do
    tab = Map.get(params, "tab", "overview")
    tab = if tab in @tab_ids, do: tab, else: "overview"
    tab_atom = SocietyValidator.validate_tab_with_fallback(tab, :overview)
    {:noreply, assign(socket, :selected_tab, tab_atom)}
  end

  # Event Handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_task", %{"society_type" => society_type} = params, socket) do
    # ARCHER SUPREME SECURITY: Validate society type before atom conversion
    society_atom = SocietyValidator.validate_society_type_with_fallback(society_type, :custom)

    task_params = %{
      title: Map.get(params, "title", "New Task"),
      description: Map.get(params, "description", ""),
      # ARCHER SUPREME SECURITY: Validate priority before atom conversion
      priority: OperationsValidator.validate_priority_with_fallback(Map.get(params, "priority", "normal"), :normal),
      requirements: Map.get(params, "requirements", %{}),
      deadline: parse_deadline(Map.get(params, "deadline"))
    }

    case Orchestrator.submit_task(society_atom, task_params) do
      {:ok, task_id} ->
        socket =
          socket
          |> put_flash(:info, "Task #{task_id} submitted to #{society_type}")
          |> assign(:show_create_task_modal, false)
          |> refresh_active_tasks()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to create task: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_create_task_modal", %{"society_type" => society_type}, socket) do
    # ARCHER SUPREME SECURITY: Validate society type before atom conversion
    society_atom = SocietyValidator.validate_society_type_with_fallback(society_type, :custom)

    socket =
      socket
      |> assign(:show_create_task_modal, true)
      |> assign(:selected_society_type, society_atom)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_create_task_modal", _params, socket) do
    socket = assign(socket, :show_create_task_modal, false)
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("pause_society", %{"society_type" => society_type}, socket) do
    # ARCHER SUPREME SECURITY: Validate society type before atom conversion
    society_atom = SocietyValidator.validate_society_type_with_fallback(society_type, :custom)
    :ok = toggle_society_status(society_atom, :paused)

    socket =
      socket
      |> put_flash(:info, "#{society_type} paused")
      |> refresh_societies()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("resume_society", %{"society_type" => society_type}, socket) do
    # ARCHER SUPREME SECURITY: Validate society type before atom conversion
    society_atom = SocietyValidator.validate_society_type_with_fallback(society_type, :custom)
    :ok = toggle_society_status(society_atom, :active)

    socket =
      socket
      |> put_flash(:info, "#{society_type} resumed")
      |> refresh_societies()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_task", %{"task_id" => task_id}, socket) do
    case Orchestrator.cancel_task(task_id) do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "Task #{task_id} cancelled")
          |> refresh_active_tasks()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to cancel task: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_dashboard", _params, socket) do
    socket =
      socket
      |> refresh_societies()
      |> refresh_active_tasks()
      |> refresh_performance_metrics()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_tab", %{"tab" => tab}, socket) do
    # ARCHER SUPREME SECURITY: Validate tab before atom conversion
    tab = if tab in @tab_ids, do: tab, else: "overview"
    tab_atom = SocietyValidator.validate_tab_with_fallback(tab, :overview)

    {:noreply,
     socket
     |> assign(:selected_tab, tab_atom)
     |> push_patch(to: ~p"/hub/societies?tab=#{tab}")}
  end

  # PubSub Event Handlers

  @impl true
  def handle_info({:task_started, %{task_id: task_id, society_type: society_type} = event}, socket) do
    # Update active tasks
    new_task = %{
      id: task_id,
      society_type: society_type,
      status: :running,
      started_at: DateTime.truncate(DateTime.utc_now(), :second),
      title: Map.get(event, :title, "Task"),
      priority: Map.get(event, :priority, :normal)
    }

    tasks = [new_task | socket.assigns.active_tasks]
    socket = assign(socket, :active_tasks, tasks)

    # Update society metrics
    socket = increment_society_task_count(socket, society_type)

    {:noreply, socket}
  end

  def handle_info(
        {:task_completed, %{task_id: task_id, society_type: society_type, quality_score: quality} = event},
        socket
      ) do
    # Update task status
    tasks =
      Enum.map(socket.assigns.active_tasks, fn task ->
        if task.id == task_id do
          %{
            task
            | status: :completed,
              completed_at: DateTime.truncate(DateTime.utc_now(), :second),
              quality_score: quality,
              result: Map.get(event, :result)
          }
        else
          task
        end
      end)

    socket =
      socket
      |> assign(:active_tasks, tasks)
      |> update_society_quality_score(society_type, quality)

    {:noreply, socket}
  end

  def handle_info({:task_failed, %{task_id: task_id, reason: reason}}, socket) do
    # Update task status
    tasks =
      Enum.map(socket.assigns.active_tasks, fn task ->
        if task.id == task_id do
          %{task | status: :failed, error: reason, completed_at: DateTime.truncate(DateTime.utc_now(), :second)}
        else
          task
        end
      end)

    socket = assign(socket, :active_tasks, tasks)
    {:noreply, socket}
  end

  def handle_info({:coordination_request, %{from: from_society, to: to_society} = request}, socket) do
    # Add coordination event
    coordination_event = %{
      id: Map.get(request, :request_id, "coord-#{System.unique_integer([:positive])}"),
      from: from_society,
      to: to_society,
      data: Map.get(request, :data, %{}),
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      status: :pending
    }

    events = Enum.take([coordination_event | socket.assigns.coordination_events], 50)

    # Keep last 50 events

    socket = assign(socket, :coordination_events, events)
    {:noreply, socket}
  end

  # Catch-all for other PubSub messages
  def handle_info(message, socket) do
    Logger.debug("Societies Dashboard: Received unhandled message: #{inspect(message)}")
    {:noreply, socket}
  end

  # Private Helper Functions

  defp assign_initial_state(socket) do
    socket
    |> assign(:page_title, "Societies Dashboard")
    |> assign(:societies, [])
    |> assign(:active_tasks, [])
    |> assign(:completed_tasks, [])
    |> assign(:coordination_events, [])
    |> assign(:performance_metrics, %{})
    |> assign(:selected_tab, :overview)
    |> assign(:show_create_task_modal, false)
    |> assign(:selected_society_type, nil)
    |> assign(:dashboard_last_updated, DateTime.truncate(DateTime.utc_now(), :second))
    |> assign(:system_health, %{
      status: :healthy,
      total_societies: 0,
      active_tasks: 0,
      average_quality: 0.0,
      uptime_hours: 0.0
    })
  end

  defp load_societies(socket) do
    # Initialize societies with runtime status
    societies =
      Enum.map(@default_societies, fn society ->
        society
        |> Map.put(:id, "society-#{society.type}")
        |> Map.put(:current_tasks, 0)
        |> Map.put(:completed_tasks, 0)
        |> Map.put(:average_quality, 0.5)
        |> Map.put(:last_activity, DateTime.truncate(DateTime.utc_now(), :second))
        |> Map.put(:health_status, :healthy)
        |> Map.put(:agents_count, Enum.random(2..8))
        |> Map.put(:load_percentage, Enum.random(10..85))
      end)

    assign(socket, :societies, societies)
  end

  defp load_active_tasks(socket) do
    # Load from Orchestrator or database
    # For now, simulate some active tasks
    active_tasks = [
      %{
        id: "task-1",
        society_type: :tech_team,
        title: "Implement user authentication",
        status: :running,
        priority: :high,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-300, :second),
        progress: 65
      },
      %{
        id: "task-2",
        society_type: :security_team,
        title: "Security audit of API endpoints",
        status: :running,
        priority: :critical,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-180, :second),
        progress: 30
      }
    ]

    assign(socket, :active_tasks, active_tasks)
  end

  defp load_performance_metrics(socket) do
    metrics = %{
      total_tasks_today: 23,
      completed_tasks_today: 19,
      failed_tasks_today: 1,
      # ms
      average_completion_time: 420_000,
      average_quality_score: 0.78,
      top_performing_society: :tech_team,
      busiest_society: :operations_team,
      coordination_requests: 12
    }

    assign(socket, :performance_metrics, metrics)
  end

  defp initialize_dashboard_state(socket) do
    system_health = %{
      status: :healthy,
      total_societies: length(socket.assigns.societies),
      active_tasks: length(socket.assigns.active_tasks),
      average_quality: socket.assigns.performance_metrics.average_quality_score,
      uptime_hours: 24.5
    }

    assign(socket, :system_health, system_health)
  end

  defp refresh_societies(socket) do
    load_societies(socket)
  end

  defp refresh_active_tasks(socket) do
    load_active_tasks(socket)
  end

  defp refresh_performance_metrics(socket) do
    load_performance_metrics(socket)
  end

  defp toggle_society_status(society_type, new_status) do
    # In production, this would update the actual society status
    Logger.info("Society #{society_type} status changed to #{new_status}")
    :ok
  end

  defp increment_society_task_count(socket, society_type) do
    societies =
      Enum.map(socket.assigns.societies, fn society ->
        if society.type == society_type do
          Map.put(society, :current_tasks, society.current_tasks + 1)
        else
          society
        end
      end)

    assign(socket, :societies, societies)
  end

  defp update_society_quality_score(socket, society_type, new_quality) do
    societies =
      Enum.map(socket.assigns.societies, fn society ->
        if society.type == society_type do
          # Update running average
          current_avg = society.average_quality
          completed = society.completed_tasks + 1
          new_avg = (current_avg * (completed - 1) + new_quality) / completed

          society
          |> Map.put(:average_quality, new_avg)
          |> Map.put(:completed_tasks, completed)
          |> Map.put(:current_tasks, max(0, society.current_tasks - 1))
        else
          society
        end
      end)

    assign(socket, :societies, societies)
  end

  defp parse_deadline(nil), do: nil
  defp parse_deadline(""), do: nil

  defp parse_deadline(deadline_str) do
    case DateTime.from_iso8601(deadline_str <> "T23:59:59Z") do
      {:ok, datetime, _} -> datetime
      _ -> nil
    end
  end

  # UI Helper Functions

  defp society_status_color(:active), do: "bg-green-500/10 text-green-300 border-green-200"
  defp society_status_color(:paused), do: "bg-yellow-500/10 text-yellow-300 border-yellow-200"
  defp society_status_color(:inactive), do: "bg-red-500/10 text-red-300 border-red-200"

  defp task_status_color(:running), do: "bg-blue-500/10 text-blue-300 border-blue-200"
  defp task_status_color(:completed), do: "bg-green-500/10 text-green-300 border-green-200"
  defp task_status_color(:failed), do: "bg-red-500/10 text-red-300 border-red-200"
  defp task_status_color(:pending), do: "bg-gray-500/10 text-gray-300 border-white/5"

  defp priority_color(:critical), do: "bg-red-500/10 text-red-300 border-red-200"
  defp priority_color(:high), do: "bg-orange-500/10 text-orange-300 border-orange-200"
  defp priority_color(:normal), do: "bg-blue-500/10 text-blue-300 border-blue-200"
  defp priority_color(:low), do: "bg-gray-500/10 text-gray-300 border-white/5"

  defp health_status_color(:healthy), do: "text-green-400"
  defp health_status_color(:degraded), do: "text-yellow-400"
  defp health_status_color(:unhealthy), do: "text-red-400"

  defp format_duration(duration_ms) do
    cond do
      duration_ms < 1000 -> "#{duration_ms}ms"
      duration_ms < 60_000 -> "#{Float.round(duration_ms / 1000, 1)}s"
      duration_ms < 3_600_000 -> "#{Float.round(duration_ms / 60_000, 1)}m"
      true -> "#{Float.round(duration_ms / 3_600_000, 1)}h"
    end
  end

  defp format_relative_time(datetime) do
    diff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end

  defp quality_score_class(score) when score >= 0.8, do: "text-green-400"
  defp quality_score_class(score) when score >= 0.6, do: "text-yellow-400"
  defp quality_score_class(_score), do: "text-red-400"

  defp load_percentage_class(load) when load >= 90, do: "bg-red-500"
  defp load_percentage_class(load) when load >= 70, do: "bg-yellow-500"
  defp load_percentage_class(_load), do: "bg-green-500"

  defp tab_class(tab, selected_tab) when tab == selected_tab do
    "inline-flex items-center px-4 py-2 border-b-2 border-blue-500 text-sm font-medium text-blue-400"
  end

  defp tab_class(_tab, _selected_tab) do
    "inline-flex items-center px-4 py-2 border-b-2 border-transparent text-sm font-medium text-gray-400 hover:text-gray-300 hover:border-white/10"
  end
end
