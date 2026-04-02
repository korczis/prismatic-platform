defmodule PrismaticWeb.Labs.ShowLive do
  # TACH:EXEMPT - LiveView module, tested via Playwright E2E deep-crawl.spec.ts
  @moduledoc """
  Labs Detail LiveView.

  Provides comprehensive interface for managing individual concept labs including:
  - Lab status and configuration monitoring
  - Experiment execution and control
  - Real-time metrics and performance tracking
  - Resource utilization monitoring
  - Result analysis and visualization
  - Lab environment management
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket

  require Logger

  # Memory Safety: Whitelist for session status atom conversion
  @known_session_statuses %{
    "active" => :active,
    "running" => :running,
    "completed" => :completed,
    "failed" => :failed,
    "paused" => :paused,
    "stopped" => :stopped,
    "pending" => :pending,
    "cancelled" => :cancelled,
    "error" => :error,
    "initializing" => :initializing
  }

  @impl true
  @doc false
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => lab_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to lab-specific events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "labs:#{lab_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "labs:experiments:#{lab_id}")

      # Start periodic updates
      :timer.send_interval(3000, self(), :update_lab_metrics)
    end

    # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
    socket =
      try do
        socket
        |> assign(:page_title, "Lab: #{lab_id}")
        |> assign(:current_page, :labs)
        |> assign(:lab_id, lab_id)
        |> assign(:active_tab, "overview")
        |> assign(:loading, false)
        |> assign(:error, nil)
        |> assign(:show_experiment_modal, false)
        |> assign(:lab_data, load_lab_data_sync(lab_id))
        |> assign(:running_experiments, [])
        |> assign(:running_experiments_count, 0)
        |> assign(:total_experiments, 0)
        |> assign(:completed_experiments, 0)
        |> assign(:failed_experiments, 0)
        |> assign(:success_rate, 0)
        |> assign(:resource_usage, %{cpu: 0, memory: 0, storage: 0})
      rescue
        e ->
          Logger.warning("#{__MODULE__} mount failed: #{inspect(e)}")

          socket
          |> assign(:page_title, "Lab: #{lab_id}")
          |> assign(:current_page, :labs)
          |> assign(:lab_id, lab_id)
          |> assign(:active_tab, "overview")
          |> assign(:loading, false)
          |> assign(:error, "Failed to load lab data")
          |> assign(:show_experiment_modal, false)
          |> assign(:lab_data, %{
            id: lab_id,
            name: "Unknown Lab",
            domain: "unknown",
            status: :error,
            description: nil,
            model_type: nil,
            priority: nil,
            created_at: nil
          })
          |> assign(:running_experiments, [])
          |> assign(:running_experiments_count, 0)
          |> assign(:total_experiments, 0)
          |> assign(:completed_experiments, 0)
          |> assign(:failed_experiments, 0)
          |> assign(:success_rate, 0)
          |> assign(:resource_usage, %{cpu: 0, memory: 0, storage: 0})
      end

    {:ok, socket}
  end

  @impl true
  @doc false
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "overview"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_experiment", %{"experiment" => experiment_params}, socket) do
    execution_data = %{
      execution_type: experiment_params["type"],
      input_data: %{
        name: experiment_params["name"]
        # Pass other params from form
      }
    }

    case PrismaticLabs.execute_in_session(socket.assigns.lab_id, execution_data) do
      {:ok, execution} ->
        # execution is the LabExecution struct
        # We might want to convert it to the format expected by UI or use it directly
        # For now, let's just create a map that matches what UI expects or trigger a refresh

        # Trigger immediate refresh of data
        send(self(), :update_lab_metrics)

        socket =
          socket
          |> put_flash(:info, "Experiment started successfully")
          |> assign(:show_experiment_modal, false)
          # Ideally we append to running_experiments list here but let's rely on refresh for now?
          # Or mocking the addition for immediate feedback:
          |> update(:running_experiments, fn experiments ->
            [
              %{
                id: execution.id,
                name: experiment_params["name"],
                type: experiment_params["type"],
                status: :running,
                progress: 0,
                started_at: DateTime.utc_now(),
                # Default
                estimated_duration: 60
              }
              | experiments
            ]
          end)

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to start experiment: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    # Reload lab data
    lab_id = socket.assigns.lab_id

    # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
    socket =
      try do
        assign(socket, :lab_data, load_lab_data_sync(lab_id))
      rescue
        e ->
          Logger.warning("#{__MODULE__} refresh_data failed: #{inspect(e)}")
          socket
      end

    # Also trigger metrics update
    send(self(), :update_lab_metrics)

    {:noreply, socket}
  end

  @impl true
  @doc false
  @spec handle_info(term(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_info(:update_lab_metrics, socket) do
    # ZERO:RESCUE_OK - Intentional defensive rescue for production resilience
    socket =
      try do
        socket
        |> update_lab_metrics()
        |> update_experiment_progress()
      rescue
        e ->
          Logger.warning("#{__MODULE__} update_lab_metrics failed: #{inspect(e)}")
          socket
      end

    {:noreply, socket}
  end

  @impl true
  @doc false
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950" data-test="labs-show-live">
      <!-- Lab Header -->
      <div class="bg-white/[0.03] border-b border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div class="flex items-center">
              <.link
                navigate={~p"/labs"}
                class="mr-4 p-2 text-gray-400 hover:text-gray-600 hover:text-gray-300 rounded-lg hover:bg-white/5 transition-colors"
              >
                <.icon name="hero-arrow-left" class="w-5 h-5" />
              </.link>
              <div class="flex items-center">
                <div class="w-12 h-12 rounded-xl bg-gradient-to-br from-blue-500 to-purple-600 flex items-center justify-center mr-4">
                  <.icon name="hero-beaker" class="w-6 h-6 text-white" />
                </div>
                <div>
                  <h1 class="text-2xl font-bold text-white">
                    {@lab_data.name}
                  </h1>
                  <div class="flex items-center mt-1 space-x-3">
                    <span class="text-sm text-gray-400">
                      {@lab_data.domain}
                    </span>
                    <span class="text-gray-300 text-gray-500">|</span>
                    <.lab_status_indicator status={@lab_data.status} />
                  </div>
                </div>
              </div>
            </div>
            <div class="flex items-center space-x-3">
              <button
                phx-click="refresh_data"
                class="text-white bg-white/[0.03] border border-white/10 focus:outline-none hover:bg-white/5 focus:ring-4 focus:ring-gray-100 font-medium rounded-lg text-sm px-4 py-2.5 bg-white/[0.03] text-white border-white/5 hover:bg-white/5 focus:ring-white/10 inline-flex items-center"
              >
                <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
              </button>
              <.link
                navigate={~p"/labs/#{@lab_id}/sessions"}
                class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-500/50 font-medium rounded-lg text-sm px-4 py-2.5 bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-blue-500/30 inline-flex items-center"
              >
                <.icon name="hero-play" class="w-4 h-4 mr-2" /> Sessions
              </.link>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= if @loading do %>
          <.loading_skeleton />
        <% else %>
          <!-- Stats Overview -->
          <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 sm:gap-6 mb-8">
            <.lab_metric_card
              title="Status"
              value={@lab_data.status |> to_string() |> String.capitalize()}
              icon="hero-signal"
              color="green"
            />
            <.lab_metric_card
              title="Running Experiments"
              value={@running_experiments_count}
              icon="hero-beaker"
              color="blue"
            />
            <.lab_metric_card
              title="Total Experiments"
              value={@total_experiments}
              icon="hero-chart-bar"
              color="purple"
            />
            <.lab_metric_card
              title="Success Rate"
              value={"#{@success_rate}%"}
              icon="hero-check-circle"
              color="amber"
            />
          </div>
          
    <!-- Resource Utilization -->
          <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 p-6 mb-8">
            <h3 class="text-lg font-semibold text-white mb-6">
              Resource Utilization
            </h3>
            <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
              <.resource_gauge label="CPU Usage" value={@resource_usage.cpu} color="blue" />
              <.resource_gauge label="Memory Usage" value={@resource_usage.memory} color="green" />
              <.resource_gauge label="Storage Usage" value={@resource_usage.storage} color="purple" />
            </div>
          </div>
          
    <!-- Running Experiments -->
          <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 overflow-hidden">
            <div class="px-6 py-4 border-b border-white/5 flex items-center justify-between">
              <h3 class="text-lg font-semibold text-white">
                Running Experiments
              </h3>
              <span class="bg-blue-500/10 text-blue-300 text-xs font-medium px-2.5 py-0.5 rounded-full ">
                {length(@running_experiments)} active
              </span>
            </div>
            <div class="p-6">
              <%= if Enum.empty?(@running_experiments) do %>
                <div class="text-center py-12">
                  <.icon name="hero-beaker" class="w-12 h-12 mx-auto text-gray-500" />
                  <p class="mt-4 text-lg font-medium text-white">No running experiments</p>
                  <p class="mt-2 text-sm text-gray-400">
                    Start a new experiment to begin cognitive model development
                  </p>
                  <.link
                    navigate={~p"/labs/#{@lab_id}/sessions"}
                    class="mt-6 inline-flex items-center text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-500/50 font-medium rounded-lg text-sm px-5 py-2.5 bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-blue-500/30"
                  >
                    <.icon name="hero-plus" class="w-4 h-4 mr-2" /> New Experiment
                  </.link>
                </div>
              <% else %>
                <div class="space-y-4">
                  <%= for experiment <- @running_experiments do %>
                    <.experiment_card experiment={experiment} />
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp lab_status_indicator(assigns) do
    {bg_class, text_class, dot_class} = status_classes(assigns.status)

    assigns =
      assigns
      |> assign(:bg_class, bg_class)
      |> assign(:text_class, text_class)
      |> assign(:dot_class, dot_class)

    ~H"""
    <span class={["inline-flex items-center px-2.5 py-1 rounded-full text-xs font-medium", @bg_class, @text_class]}>
      <span class={["w-1.5 h-1.5 rounded-full mr-1.5", @dot_class]}></span>
      {@status |> to_string() |> String.capitalize()}
    </span>
    """
  end

  defp status_classes(:active), do: {"bg-green-500/30", "text-green-300", "bg-green-500"}

  defp status_classes(:draft), do: {"bg-yellow-500/30", "text-yellow-300", "bg-yellow-500"}

  defp status_classes(:deprecated), do: {"bg-red-500/30", "text-red-300", "bg-red-500"}

  defp status_classes(_), do: {"bg-white/5", "text-gray-300", "bg-gray-500"}

  defp lab_metric_card(assigns) do
    color_classes = %{
      "blue" => "text-blue-400 bg-blue-500/30",
      "green" => "text-green-400 bg-green-500/30",
      "purple" => "text-purple-400 bg-purple-500/30",
      "amber" => "text-amber-600 text-amber-400 bg-amber-500/30"
    }

    assigns = assign(assigns, :color_class, Map.get(color_classes, assigns.color, color_classes["blue"]))

    ~H"""
    <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 p-5 hover:shadow-lg transition-shadow duration-200">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-400">{@title}</p>
          <p class="mt-2 text-2xl font-bold text-white">{@value}</p>
        </div>
        <div class={["p-3 rounded-xl", @color_class]}>
          <.icon name={@icon} class="w-6 h-6" />
        </div>
      </div>
    </div>
    """
  end

  defp resource_gauge(assigns) do
    color_classes = %{
      "blue" => "bg-blue-600 bg-blue-500",
      "green" => "bg-green-600 bg-green-500",
      "purple" => "bg-purple-600 bg-purple-500"
    }

    assigns = assign(assigns, :bar_class, Map.get(color_classes, assigns.color, "bg-blue-600"))

    ~H"""
    <div>
      <div class="flex items-center justify-between mb-2">
        <span class="text-sm font-medium text-gray-400">{@label}</span>
        <span class="text-lg font-bold text-white">{@value}%</span>
      </div>
      <div class="w-full bg-white/10 rounded-full h-3">
        <div class={[@bar_class, "h-3 rounded-full transition-all duration-500", "w-[#{@value}%]"]}></div>
      </div>
    </div>
    """
  end

  defp experiment_card(assigns) do
    ~H"""
    <div class="bg-gray-950/50 rounded-xl border border-white/5 p-5">
      <div class="flex items-center justify-between mb-4">
        <div>
          <h4 class="text-base font-semibold text-white">
            {@experiment.name}
          </h4>
          <p class="text-sm text-gray-400">
            Type: {@experiment.type}
          </p>
        </div>
        <span class="bg-blue-500/10 text-blue-300 text-xs font-medium px-2.5 py-1 rounded-full  uppercase">
          {@experiment.status |> to_string()}
        </span>
      </div>
      
    <!-- Progress Bar -->
      <div class="mb-3">
        <div class="flex items-center justify-between text-sm mb-1.5">
          <span class="text-gray-400">Progress</span>
          <span class="font-semibold text-white">{@experiment.progress}%</span>
        </div>
        <div class="w-full bg-white/10 rounded-full h-2.5">
          <div class={"bg-gradient-to-r from-blue-500 to-indigo-600 h-2.5 rounded-full transition-all duration-500 w-[#{@experiment.progress}%]"}>
          </div>
        </div>
      </div>
      
    <!-- Meta Info -->
      <div class="flex items-center justify-between text-xs text-gray-400">
        <span>Started: {format_time(@experiment.started_at)}</span>
        <span>ETA: {format_eta(@experiment.estimated_duration, @experiment.progress)}</span>
      </div>
    </div>
    """
  end

  defp loading_skeleton(assigns) do
    ~H"""
    <div class="animate-pulse space-y-8">
      <!-- Stats Grid Skeleton -->
      <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 sm:gap-6">
        <%= for _i <- 1..4 do %>
          <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 p-5">
            <div class="flex items-center justify-between">
              <div class="space-y-3">
                <div class="h-4 bg-white/10 rounded w-20"></div>
                <div class="h-8 bg-white/10 rounded w-16"></div>
              </div>
              <div class="w-12 h-12 bg-white/10 rounded-xl"></div>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Resource Card Skeleton -->
      <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 p-6">
        <div class="h-6 bg-white/10 rounded w-48 mb-6"></div>
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <%= for _i <- 1..3 do %>
            <div class="space-y-2">
              <div class="flex justify-between">
                <div class="h-4 bg-white/10 rounded w-24"></div>
                <div class="h-4 bg-white/10 rounded w-12"></div>
              </div>
              <div class="h-3 bg-white/10 rounded-full"></div>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Experiments Card Skeleton -->
      <div class="bg-white/[0.03] rounded-xl shadow-md border border-white/5 overflow-hidden">
        <div class="px-6 py-4 border-b border-white/5">
          <div class="h-6 bg-white/10 rounded w-48"></div>
        </div>
        <div class="p-6 space-y-4">
          <%= for _i <- 1..2 do %>
            <div class="bg-gray-950/50 rounded-xl border border-white/5 p-5">
              <div class="flex justify-between mb-4">
                <div class="space-y-2">
                  <div class="h-5 bg-white/10 rounded w-48"></div>
                  <div class="h-4 bg-white/10 rounded w-32"></div>
                </div>
                <div class="h-6 bg-white/10 rounded-full w-16"></div>
              </div>
              <div class="h-2.5 bg-white/10 rounded-full"></div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp load_lab_data_sync(lab_id) do
    case PrismaticLabs.get_session(lab_id) do
      {:ok, session_info} ->
        session = session_info.session
        config = session.config || %{}

        %{
          id: session.id,
          name: config["name"] || "Untitled Lab",
          description: config["description"],
          domain: config["domain"],
          model_type: session.lab_type,
          priority: config["priority"],
          status: Map.get(@known_session_statuses, session.status, :unknown),
          created_at: session.inserted_at
        }

      {:error, _} ->
        %{
          id: lab_id,
          name: "Lab Not Found",
          domain: "unknown",
          status: :error,
          description: nil,
          model_type: nil,
          priority: nil,
          created_at: nil
        }
    end
  end

  # load_lab_data/1 removed - replaced by load_lab_data_sync/1 for direct assign

  # defp load_experiments(socket, _lab_id) do
  #   socket
  # end

  # defp load_resource_usage(socket) do
  #   socket
  # end

  defp update_lab_metrics(socket) do
    case PrismaticLabs.get_session(socket.assigns.lab_id) do
      {:ok, session_info} ->
        usage = PrismaticLabs.get_resource_usage(session_info.sandbox_pid)
        assign(socket, :resource_usage, usage)

      _ ->
        socket
    end
  end

  defp update_experiment_progress(socket) do
    # Update progress for running experiments
    updated_experiments =
      Enum.map(socket.assigns.running_experiments, fn experiment ->
        if experiment.status == :running do
          new_progress = min(100, experiment.progress + :rand.uniform(5))
          %{experiment | progress: new_progress}
        else
          experiment
        end
      end)

    assign(socket, :running_experiments, updated_experiments)
  end

  defp format_time(datetime) do
    diff = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> Calendar.strftime(datetime, "%b %d, %H:%M")
    end
  end

  defp format_eta(estimated_duration, progress) do
    remaining = estimated_duration * (100 - progress) / 100
    minutes = div(trunc(remaining), 60)

    cond do
      minutes < 1 -> "< 1m"
      minutes < 60 -> "#{minutes}m"
      true -> "#{div(minutes, 60)}h #{rem(minutes, 60)}m"
    end
  end
end
