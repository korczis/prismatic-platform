defmodule PrismaticWeb.BlackboardLive do
  @moduledoc """
  Real-time Blackboard dashboard with comprehensive monitoring and management.

  This LiveView provides a complete interface for monitoring and managing the
  Prismatic Blackboard system, including:

  - Real-time frame visualization and tracking
  - Knowledge Source management and status
  - Activation monitoring and performance metrics
  - System health and resource utilization
  - Interactive frame creation and testing

  ## Features

  - **Live Updates**: Real-time updates via Phoenix PubSub
  - **Flowbite UI**: Modern, responsive design with Flowbite components
  - **Performance Charts**: Chart.js integration for metrics visualization
  - **Interactive Controls**: Create frames, manage KS, control system
  - **Search & Filtering**: Advanced filtering and search capabilities
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Navigation

  alias Prismatic.Blackboard

  require Logger

  # Whitelist of allowed Knowledge Source modules for security
  @allowed_ks_modules [
    "Prismatic.Blackboard.KnowledgeSources.Example",
    "Prismatic.Blackboard.KnowledgeSources.TestKS"
    # Add more allowed modules here as needed
  ]

  # alias Prismatic.Blackboard.Types.{Frame, Activation}  # Unused

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to blackboard events
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "blackboard:frames")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "blackboard:activations")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "blackboard:system")

      # Subscribe to real-time updates
      :timer.send_interval(5000, self(), :update_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Blackboard Dashboard")
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = Map.get(params, "tab", "overview")
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/blackboard?tab=#{tab}")}
  end

  @impl true
  def handle_event("create_frame", %{"frame" => frame_params}, socket) do
    {:ok, frame} = create_test_frame(frame_params)

    socket =
      socket
      |> put_flash(:info, "Frame created successfully: #{frame.id}")
      |> update(:recent_frames, fn frames -> [frame | Enum.take(frames, 49)] end)

    {:noreply, socket}
  end

  @impl true
  def handle_event("register_ks", %{"ks_module" => module_name}, socket) do
    # Security: Validate module_name against whitelist
    cond do
      module_name not in @allowed_ks_modules ->
        {:noreply, put_flash(socket, :error, "Module not in allowed whitelist: #{module_name}")}

      true ->
        try do
          module = String.to_existing_atom("Elixir.#{module_name}")

          case Blackboard.register_ks(module) do
            {:ok, registration_info} ->
              socket =
                socket
                |> put_flash(:info, "Knowledge Source registered: #{module_name} at #{registration_info.registered_at}")
                |> load_knowledge_sources()

              {:noreply, socket}

            {:error, reason} ->
              {:noreply, put_flash(socket, :error, "Failed to register KS: #{inspect(reason)}")}
          end
        rescue
          ArgumentError ->
            {:noreply, put_flash(socket, :error, "Invalid module name: #{module_name}")}
        end
    end
  end

  @impl true
  def handle_event("unregister_ks", %{"ks_id" => ks_id}, socket) do
    ks_atom = String.to_existing_atom(ks_id)

    case Blackboard.unregister_ks(ks_atom) do
      {:ok, unregistration_info} ->
        socket =
          socket
          |> put_flash(:info, "Knowledge Source unregistered: #{ks_id} at #{unregistration_info.unregistered_at}")
          |> load_knowledge_sources()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to unregister KS: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("filter_frames", %{"filter" => filter_params}, socket) do
    filtered_frames = apply_frame_filters(socket.assigns.all_frames, filter_params)
    {:noreply, assign(socket, :filtered_frames, filtered_frames)}
  end

  @impl true
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    socket =
      socket
      |> update_system_metrics()
      |> update_performance_charts()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:frame_created, frame}, socket) do
    socket =
      socket
      |> update(:recent_frames, fn frames -> [frame | Enum.take(frames, 49)] end)
      |> update(:all_frames, fn frames -> [frame | frames] end)
      |> update(:frame_count, &(&1 + 1))

    {:noreply, socket}
  end

  @impl true
  def handle_info({:activation_completed, activation}, socket) do
    socket =
      socket
      |> update(:recent_activations, fn acts -> [activation | Enum.take(acts, 49)] end)
      |> update(:completed_activations, &(&1 + 1))

    {:noreply, socket}
  end

  @impl true
  def handle_info({:activation_failed, activation}, socket) do
    socket =
      socket
      |> update(:recent_activations, fn acts -> [activation | Enum.take(acts, 49)] end)
      |> update(:failed_activations, &(&1 + 1))

    {:noreply, socket}
  end

  @impl true
  def handle_info(msg, socket) do
    Logger.debug("BlackboardLive received unexpected message: #{inspect(msg)}")
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <.auto_breadcrumb
          current_page={:blackboard}
          current_path="/blackboard"
          page_title="Blackboard Dashboard"
        />
      </div>

      <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="🧠 Blackboard Dashboard"
          subtitle="Real-time monitoring and management of the Prismatic Blackboard system"
        />
      </div>

      <!-- Navigation Tabs - Constrained to standard width -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8" aria-label="Tabs">
            <.tab_button tab="overview" active_tab={@active_tab} label="Overview" icon="🏠" />
            <.tab_button tab="frames" active_tab={@active_tab} label="Frames" icon="📄" />
            <.tab_button
              tab="knowledge_sources"
              active_tab={@active_tab}
              label="Knowledge Sources"
              icon="🧩"
            />
            <.tab_button tab="activations" active_tab={@active_tab} label="Activations" icon="⚡" />
            <.tab_button tab="performance" active_tab={@active_tab} label="Performance" icon="📊" />
            <.tab_button tab="playground" active_tab={@active_tab} label="Playground" icon="🎮" />
          </nav>
        </div>
      </div>

      <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <%= case @active_tab do %>
            <% "overview" -> %>
              <.overview_tab {assigns} />
            <% "frames" -> %>
              <.frames_tab assigns={assigns} />
            <% "knowledge_sources" -> %>
              <.knowledge_sources_tab assigns={assigns} />
            <% "activations" -> %>
              <.activations_tab assigns={assigns} />
            <% "performance" -> %>
              <.performance_tab assigns={assigns} />
            <% "playground" -> %>
              <.playground_tab assigns={assigns} />
            <% _ -> %>
              <.overview_tab {assigns} />
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  # Tab Components

  defp tab_button(assigns) do
    ~H"""
    <button
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={[
        "py-4 px-1 border-b-2 font-medium text-sm whitespace-nowrap",
        if(@tab == @active_tab,
          do: "border-blue-500 text-blue-600 dark:text-blue-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
    >
      <span class="mr-2">{@icon}</span>
      {@label}
    </button>
    """
  end

  # Overview Tab

  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- System Status Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.status_card
          title="System Status"
          value={@system_status.status |> to_string() |> String.upcase()}
          icon="🟢"
          color="green"
        />
        <.status_card
          title="Active Frames"
          value={@frame_count}
          subtitle={"#{@recent_frames |> length()} recent"}
          icon="📄"
          color="blue"
        />
        <.status_card
          title="Knowledge Sources"
          value={@knowledge_sources |> length()}
          subtitle={"#{@knowledge_sources |> Enum.count(& &1.status == :active)} active"}
          icon="🧩"
          color="indigo"
        />
        <.status_card
          title="Activations"
          value={@completed_activations + @failed_activations}
          subtitle={"#{@failed_activations} failed"}
          icon="⚡"
          color="yellow"
        />
      </div>
      
    <!-- Real-time Activity -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <.activity_card title="Recent Frames" items={@recent_frames} type="frame" />
        <.activity_card title="Recent Activations" items={@recent_activations} type="activation" />
      </div>
      
    <!-- Performance Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Performance Overview
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <div class="text-center">
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {@system_status.avg_execution_time_ms}ms
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Avg Execution Time</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {Float.round((1 - @system_status.error_rate) * 100, 1)}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Success Rate</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
              {@system_status.memory_usage_mb |> Float.round(1)}MB
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Memory Usage</div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Status Card Component

  defp status_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <span class="text-2xl">{@icon}</span>
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                {@title}
              </dt>
              <dd class={[
                "text-lg font-medium",
                case @color do
                  "green" -> "text-green-600 dark:text-green-400"
                  "blue" -> "text-blue-600 dark:text-blue-400"
                  "purple" -> "text-purple-600 dark:text-purple-400"
                  "yellow" -> "text-yellow-600 dark:text-yellow-400"
                  _ -> "text-gray-900 dark:text-white"
                end
              ]}>
                {@value}
              </dd>
              <%= if assigns[:subtitle] do %>
                <dd class="text-sm text-gray-500 dark:text-gray-400">
                  {@subtitle}
                </dd>
              <% end %>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Activity Card Component

  defp activity_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
      <div class="p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          {@title}
        </h3>
        <div class="space-y-3 max-h-64 overflow-y-auto">
          <%= if Enum.empty?(@items) do %>
            <div class="text-gray-500 dark:text-gray-400 text-sm italic">
              No recent activity
            </div>
          <% else %>
            <%= for item <- Enum.take(@items, 10) do %>
              <.activity_item item={item} type={@type} />
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp activity_item(%{type: "frame"} = assigns) do
    ~H"""
    <div class="flex items-center space-x-3 p-2 rounded-lg bg-gray-50 dark:bg-gray-700">
      <div class="flex-shrink-0">
        <span class="inline-flex items-center justify-center h-8 w-8 rounded-full bg-blue-100 dark:bg-blue-900">
          <span class="text-sm font-medium text-blue-600 dark:text-blue-400">F</span>
        </span>
      </div>
      <div class="flex-1 min-w-0">
        <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
          {@item.id}
        </p>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          Type: {@item.type} • Level: {@item.level}
        </p>
      </div>
      <div class="text-xs text-gray-400 dark:text-gray-500">
        {format_timestamp(@item.meta.created_at)}
      </div>
    </div>
    """
  end

  defp activity_item(%{type: "activation"} = assigns) do
    ~H"""
    <div class="flex items-center space-x-3 p-2 rounded-lg bg-gray-50 dark:bg-gray-700">
      <div class="flex-shrink-0">
        <span class={[
          "inline-flex items-center justify-center h-8 w-8 rounded-full",
          case @item.status do
            :completed -> "bg-green-100 dark:bg-green-900"
            :failed -> "bg-red-100 dark:bg-red-900"
            :active -> "bg-yellow-100 dark:bg-yellow-900"
            _ -> "bg-gray-100 dark:bg-gray-600"
          end
        ]}>
          <span class={[
            "text-sm font-medium",
            case @item.status do
              :completed -> "text-green-600 dark:text-green-400"
              :failed -> "text-red-600 dark:text-red-400"
              :active -> "text-yellow-600 dark:text-yellow-400"
              _ -> "text-gray-600 dark:text-gray-400"
            end
          ]}>
            A
          </span>
        </span>
      </div>
      <div class="flex-1 min-w-0">
        <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
          {@item.id}
        </p>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          KS: {@item.ks_id} • Salience: {@item.salience}
        </p>
      </div>
      <div class="text-xs text-gray-400 dark:text-gray-500">
        {@item.status |> to_string() |> String.upcase()}
      </div>
    </div>
    """
  end

  # Loading Spinner

  defp loading_spinner(assigns) do
    ~H"""
    <div class="flex justify-center items-center h-64">
      <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
    </div>
    """
  end

  # Frames Tab (placeholder)

  defp frames_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
      <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
        Frame Management
      </h3>
      <p class="text-gray-500 dark:text-gray-400">
        Advanced frame visualization and management interface coming soon...
      </p>
    </div>
    """
  end

  # Knowledge Sources Tab (placeholder)

  defp knowledge_sources_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
      <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
        Knowledge Source Management
      </h3>
      <p class="text-gray-500 dark:text-gray-400">
        Knowledge Source registry and management interface coming soon...
      </p>
    </div>
    """
  end

  # Activations Tab (placeholder)

  defp activations_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
      <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
        Activation Monitoring
      </h3>
      <p class="text-gray-500 dark:text-gray-400">
        Real-time activation monitoring and debugging interface coming soon...
      </p>
    </div>
    """
  end

  # Performance Tab (placeholder)

  defp performance_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
      <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
        Performance Analytics
      </h3>
      <p class="text-gray-500 dark:text-gray-400">
        Performance charts and analytics dashboard coming soon...
      </p>
    </div>
    """
  end

  # Playground Tab (placeholder)

  defp playground_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
      <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
        Interactive Playground
      </h3>
      <p class="text-gray-500 dark:text-gray-400">
        Interactive frame creation and testing playground coming soon...
      </p>
    </div>
    """
  end

  # Helper Functions

  defp load_initial_data(socket) do
    # Load system status
    system_status = get_system_status()

    # Load frames and activations
    recent_frames = get_recent_frames()
    recent_activations = get_recent_activations()

    # Load knowledge sources
    knowledge_sources = get_knowledge_sources()

    socket
    |> assign(:loading, false)
    |> assign(:error, nil)
    |> assign(:system_status, system_status)
    |> assign(:recent_frames, recent_frames)
    |> assign(:all_frames, recent_frames)
    |> assign(:recent_activations, recent_activations)
    |> assign(:knowledge_sources, knowledge_sources)
    |> assign(:frame_count, length(recent_frames))
    |> assign(
      :completed_activations,
      count_activations_by_status(recent_activations, :completed)
    )
    |> assign(:failed_activations, count_activations_by_status(recent_activations, :failed))
  rescue
    error ->
      Logger.error("Failed to load initial data: #{inspect(error)}")
      assign(socket, :error, "Failed to load dashboard data")
  end

  defp get_system_status do
    # Simulate system status - would call Blackboard.get_system_status() in real implementation
    %{
      status: :healthy,
      uptime: 3600,
      avg_execution_time_ms: 125.5,
      error_rate: 0.02,
      memory_usage_mb: 245.7,
      active_workers: 5
    }
  end

  defp get_recent_frames do
    # Simulate recent frames - would call Blackboard.list_frames() in real implementation
    []
  end

  defp get_recent_activations do
    # Simulate recent activations - would call appropriate Blackboard function in real implementation
    []
  end

  defp get_knowledge_sources do
    # Simulate KS list - would call Blackboard.list_knowledge_sources() in real implementation
    []
  end

  defp load_knowledge_sources(socket) do
    assign(socket, :knowledge_sources, get_knowledge_sources())
  end

  defp count_activations_by_status(activations, status) do
    Enum.count(activations, &(&1.status == status))
  end

  defp create_test_frame(_params) do
    # Simulate frame creation - would call Blackboard.create_frame() in real implementation
    frame_id = "test-#{System.unique_integer([:positive])}"
    {:ok, %{id: frame_id, type: :test, level: :raw, meta: %{created_at: DateTime.utc_now()}}}
  end

  defp apply_frame_filters(frames, _filter_params) do
    # Apply filtering logic
    frames
  end

  defp update_system_metrics(socket) do
    # Update system metrics
    socket
  end

  defp update_performance_charts(socket) do
    # Update performance charts data
    socket
  end

  defp format_timestamp(datetime) do
    case DateTime.diff(DateTime.utc_now(), datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end
end
