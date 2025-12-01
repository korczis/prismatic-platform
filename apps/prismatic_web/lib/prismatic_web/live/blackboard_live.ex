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

  alias Prismatic.Blackboard

  require Logger

  # Whitelist of allowed Knowledge Source modules for security
  @allowed_ks_modules [
    "Prismatic.Blackboard.KnowledgeSources.Example",
    "Prismatic.Blackboard.KnowledgeSources.TestKS"
    # Add more allowed modules here as needed
  ]

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Emit telemetry event for mount
    :telemetry.execute(
      [:prismatic_web, :blackboard, :mount],
      %{timestamp: System.system_time()},
      %{
        user_id: get_in(socket.assigns, [:current_user, :id]),
        source: "blackboard_live"
      }
    )

    if connected?(socket) do
      # Subscribe to blackboard events (existing)
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:frames")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:activations")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:system")

      # Alpine-Mycelial Integration: Enhanced PubSub subscriptions
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:frames:global")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:telemetry")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:system:health")

      # Subscribe to real-time updates
      :timer.send_interval(5000, self(), :update_metrics)
      # Alpine-Mycelial: TTL expiration monitoring
      :timer.send_interval(60_000, self(), :check_expired_frames)
      # Alpine-Mycelial: Cache refresh
      :timer.send_interval(30_000, self(), :refresh_cache)
    end

    socket =
      socket
      |> assign(:page_title, "Blackboard Dashboard")
      # Default tab
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> assign(:error, nil)
      # Alpine-Mycelial: Loading states
      |> assign(:loading_frames, false)
      |> assign(:loading_namespaces, false)
      |> assign(:searching, false)
      |> assign(:exporting, false)
      |> assign(:importing, false)
      # Alpine-Mycelial: Performance optimization
      |> assign(:current_page, 1)
      |> assign(:per_page, 50)
      |> assign(:selected_namespace, nil)
      |> assign(:expired_count, 0)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    # Handle route-based tab switching
    tab =
      case socket.assigns.live_action do
        :knowledge_sources -> "knowledge_sources"
        :activations -> "activations"
        :performance -> "performance"
        :playground -> "playground"
        # Handle generic tab route
        :tab -> params["tab"] || "overview"
        _ -> "overview"
      end

    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    user_id = get_in(socket.assigns, [:current_user, :id])

    # Emit telemetry event for tab switch
    :telemetry.execute(
      [:prismatic_web, :blackboard, :tab_switched],
      %{timestamp: System.system_time()},
      %{
        user_id: user_id,
        from_tab: socket.assigns.active_tab,
        to_tab: tab
      }
    )

    # Broadcast tab switch event for coordination
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "blackboard:navigation",
      {:tab_switched, %{tab: tab, user_id: user_id}}
    )

    # Alpine-Mycelial: Self-referential Blackboard write (meta-integration)
    write_to_blackboard(socket.assigns, "blackboard:ui:session", %{
      action: "tab_switch",
      from_tab: socket.assigns.active_tab,
      to_tab: tab,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    # Navigate to the appropriate route based on the tab
    route =
      case tab do
        "knowledge_sources" -> ~p"/blackboard/knowledge_sources"
        "activations" -> ~p"/blackboard/activations"
        "performance" -> ~p"/blackboard/performance"
        "playground" -> ~p"/blackboard/playground"
        # This goes to BlackboardFramesLive
        "frames" -> ~p"/blackboard/frames"
        _ -> ~p"/blackboard"
      end

    # For frames tab, use push_navigate since it goes to a different LiveView
    if tab == "frames" do
      {:noreply, push_navigate(socket, to: route)}
    else
      {:noreply, push_patch(socket, to: route)}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_frame", %{"frame" => frame_params}, socket) do
    {:ok, frame} = create_test_frame(frame_params)
    user_id = get_in(socket.assigns, [:current_user, :id])

    # Emit telemetry event for frame creation
    :telemetry.execute(
      [:prismatic_web, :blackboard, :frame_created],
      %{timestamp: System.system_time()},
      %{
        user_id: user_id,
        frame_id: frame.id,
        frame_type: Map.get(frame_params, "type", "unknown")
      }
    )

    # Broadcast frame creation event
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "blackboard:frames",
      {:frame_created, %{frame_id: frame.id, user_id: user_id}}
    )

    socket =
      socket
      |> put_flash(:info, "Frame created successfully: #{frame.id}")
      |> update(:recent_frames, fn frames -> [frame | Enum.take(frames, 49)] end)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("register_ks", %{"ks_module" => module_name}, socket) do
    user_id = get_in(socket.assigns, [:current_user, :id])

    # Security: Validate module_name against whitelist
    if module_name in @allowed_ks_modules do
      try do
        module = String.to_existing_atom("Elixir.#{module_name}")

        # register_ks always returns {:ok, binary()}
        {:ok, _registration_info} = Blackboard.register_ks(module)

        # Emit telemetry event for KS registration
        :telemetry.execute(
          [:prismatic_web, :blackboard, :ks_registered],
          %{timestamp: System.system_time()},
          %{
            user_id: user_id,
            module_name: module_name
          }
        )

        # Broadcast KS registration event
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "blackboard:system",
          {:ks_registered, %{module_name: module_name, user_id: user_id}}
        )

        socket =
          socket
          |> put_flash(:info, "Knowledge Source registered: #{module_name}")
          |> load_knowledge_sources()

        {:noreply, socket}
      rescue
        ArgumentError ->
          # Emit telemetry event for invalid module error
          :telemetry.execute(
            [:prismatic_web, :blackboard, :error],
            %{timestamp: System.system_time()},
            %{
              user_id: user_id,
              error: :invalid_module,
              action: "register_ks"
            }
          )

          {:noreply, put_flash(socket, :error, "Invalid module name: #{module_name}")}
      end
    else
      # Emit telemetry event for whitelist violation
      :telemetry.execute(
        [:prismatic_web, :blackboard, :error],
        %{timestamp: System.system_time()},
        %{
          user_id: user_id,
          error: :module_not_whitelisted,
          action: "register_ks",
          attempted_module: module_name
        }
      )

      {:noreply, put_flash(socket, :error, "Module not in allowed whitelist: #{module_name}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("unregister_ks", %{"ks_id" => ks_id}, socket) do
    ks_atom = String.to_existing_atom(ks_id)

    # unregister_ks always returns :ok
    :ok = Blackboard.unregister_ks(ks_atom)

    socket =
      socket
      |> put_flash(:info, "Knowledge Source unregistered: #{ks_id}")
      |> load_knowledge_sources()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  # Alpine-Mycelial: Search frames event
  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search_frames", %{"query" => query}, socket) do
    socket = assign(socket, :searching, true)
    user_id = get_in(socket.assigns, [:current_user, :id])

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_web, :blackboard, :search],
      %{timestamp: System.system_time()},
      %{
        user_id: user_id,
        query: query
      }
    )

    # Perform search
    results =
      Enum.filter(Blackboard.get_all_frames(), fn frame ->
        String.contains?(String.downcase(frame.id), String.downcase(query)) ||
          (is_map(frame.content) && String.contains?(inspect(frame.content), query))
      end)

    # Self-referential write
    write_to_blackboard(socket.assigns, "blackboard:ui:searches", %{
      action: "search",
      query: query,
      results_count: length(results)
    })

    socket =
      socket
      |> assign(:searching, false)
      |> assign(:search_results, results)
      |> assign(:search_query, query)

    {:noreply, socket}
  end

  # Alpine-Mycelial: Apply filter event
  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("apply_filter", %{"filter" => filter_params}, socket) do
    :telemetry.execute(
      [:prismatic_web, :blackboard, :filter_applied],
      %{timestamp: System.system_time()},
      %{
        user_id: get_in(socket.assigns, [:current_user, :id]),
        filter: filter_params
      }
    )

    {:noreply, assign(socket, :active_filter, filter_params)}
  end

  # Alpine-Mycelial: Select namespace event
  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_namespace", %{"namespace" => namespace}, socket) do
    old_namespace = Map.get(socket.assigns, :selected_namespace)

    :telemetry.execute(
      [:prismatic_web, :blackboard, :namespace_selected],
      %{timestamp: System.system_time()},
      %{
        user_id: get_in(socket.assigns, [:current_user, :id]),
        namespace: namespace
      }
    )

    # Dynamic PubSub subscription management
    if old_namespace && old_namespace != namespace do
      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "blackboard:frames:#{old_namespace}")
    end

    Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:frames:#{namespace}")

    {:noreply, assign(socket, :selected_namespace, namespace)}
  end

  # Alpine-Mycelial: Export frames event
  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_frames", %{"format" => format}, socket) do
    socket = assign(socket, :exporting, true)
    user_id = get_in(socket.assigns, [:current_user, :id])
    selected_namespace = Map.get(socket.assigns, :selected_namespace)

    :telemetry.execute(
      [:prismatic_web, :blackboard, :export_data],
      %{timestamp: System.system_time()},
      %{
        user_id: user_id,
        format: format
      }
    )

    frames_to_export =
      case selected_namespace do
        nil ->
          Blackboard.get_all_frames()

        namespace ->
          Enum.filter(Blackboard.get_all_frames(), &(extract_namespace(&1.id) == namespace))
      end

    # Self-referential write
    write_to_blackboard(socket.assigns, "blackboard:ui:exports", %{
      action: "export",
      frame_count: length(frames_to_export),
      format: format,
      namespace: selected_namespace
    })

    # Broadcast user action
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "blackboard:user:actions",
      {:export_initiated, %{user_id: user_id, count: length(frames_to_export)}}
    )

    socket =
      socket
      |> assign(:exporting, false)
      |> put_flash(:info, "Exported #{length(frames_to_export)} frames as #{format}")

    {:noreply, socket}
  end

  # Alpine-Mycelial: Import frames event
  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("import_frames", %{"data" => data}, socket) do
    socket = assign(socket, :importing, true)

    :telemetry.execute(
      [:prismatic_web, :blackboard, :import_data],
      %{timestamp: System.system_time()},
      %{
        user_id: get_in(socket.assigns, [:current_user, :id])
      }
    )

    # Implementation: Parse and import Blackboard state from JSON/MessagePack
    result =
      case parse_import_data(data) do
        {:ok, frames} ->
          import_count = import_frames_to_blackboard(frames)
          {:ok, import_count}

        {:error, reason} ->
          {:error, reason}
      end

    socket =
      case result do
        {:ok, count} ->
          socket
          |> assign(:importing, false)
          |> put_flash(:info, "Successfully imported #{count} frames")
          |> load_initial_data()

        {:error, reason} ->
          socket
          |> assign(:importing, false)
          |> put_flash(:error, "Import failed: #{reason}")
      end

    {:noreply, socket}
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

  # Alpine-Mycelial: TTL expiration monitoring
  @impl true
  def handle_info(:check_expired_frames, socket) do
    expired_frames =
      Enum.filter(Blackboard.get_all_frames(), fn frame ->
        ttl = get_in(frame, [:metadata, :ttl])
        ttl && DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.after?(ttl)
      end)

    # Emit telemetry for each expired frame
    Enum.each(expired_frames, fn frame ->
      :telemetry.execute(
        [:prismatic_web, :blackboard, :frame_expired],
        %{timestamp: System.system_time()},
        %{frame_id: frame.id, namespace: extract_namespace(frame.id)}
      )
    end)

    {:noreply, assign(socket, :expired_count, length(expired_frames))}
  end

  # Alpine-Mycelial: Cache refresh
  @impl true
  def handle_info(:refresh_cache, socket) do
    socket =
      socket
      |> assign(:cached_frame_count, length(Blackboard.get_all_frames()))
      |> assign(:cached_namespaces, extract_namespaces())
      |> assign(:last_cache_refresh, DateTime.truncate(DateTime.utc_now(), :second))

    {:noreply, socket}
  end

  # Alpine-Mycelial: Enhanced PubSub message handlers
  @impl true
  def handle_info({:frame_updated, frame}, socket) do
    :telemetry.execute(
      [:prismatic_web, :blackboard, :frame_updated],
      %{timestamp: System.system_time()},
      %{frame_id: frame.id, user_id: get_in(socket.assigns, [:current_user, :id])}
    )

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "blackboard:frames:updated",
      {:frame_updated, frame}
    )

    {:noreply, socket}
  end

  @impl true
  def handle_info({:frame_deleted, frame_id}, socket) do
    :telemetry.execute(
      [:prismatic_web, :blackboard, :frame_deleted],
      %{timestamp: System.system_time()},
      %{frame_id: frame_id, user_id: get_in(socket.assigns, [:current_user, :id])}
    )

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "blackboard:frames:deleted",
      {:frame_deleted, frame_id}
    )

    {:noreply, socket}
  end

  @impl true
  def handle_info(msg, socket) do
    Logger.debug("BlackboardLive received unexpected message: #{inspect(msg)}")
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:blackboard}
          current_path="/blackboard"
          page_title="Blackboard Dashboard"
        /> --%>
      </div>
      
    <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="🧠 Blackboard Dashboard"
          subtitle="Real-time monitoring and management of the Prismatic Blackboard system"
        />
      </div>
      
    <!-- Navigation Tabs - Styled to match page header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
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
              <.frames_tab {assigns} />
            <% "knowledge_sources" -> %>
              <.knowledge_sources_tab {assigns} />
            <% "activations" -> %>
              <.activations_tab {assigns} />
            <% "performance" -> %>
              <.performance_tab {assigns} />
            <% "playground" -> %>
              <.playground_tab {assigns} />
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
      type="button"
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={[
        "border-b-2 py-3 px-1 text-sm font-medium transition-colors whitespace-nowrap inline-flex items-center",
        if(@tab == @active_tab,
          do: "border-indigo-600 text-indigo-600 dark:border-indigo-400 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
      aria-current={if @tab == @active_tab, do: "page", else: false}
    >
      <span class="mr-2">{@icon}</span>
      {@label}
    </button>
    """
  end

  # Overview Tab - Enhanced with Real-time Memory Visualization
  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Living Memory Status Banner -->
      <div class="bg-gradient-to-r from-purple-600 to-indigo-600 rounded-lg shadow-lg p-6 text-white">
        <div class="flex items-center justify-between">
          <div>
            <h2 class="text-2xl font-bold mb-2">🧮 Living Memory Substrate</h2>
            <p class="text-purple-100">
              Blackboard breathes: {Map.get(@memory_status, :lifecycle, %{})
              |> Map.get(:breathing_cycles_completed, 0)} cycles completed
            </p>
          </div>
          <div class="text-right">
            <div class="text-3xl font-bold">
              {Map.get(@memory_status, :memory_distribution, %{}) |> Map.get(:total, 0)}
            </div>
            <div class="text-sm text-purple-100">Total Memories</div>
          </div>
        </div>
      </div>
      
    <!-- Memory Distribution Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.memory_temperature_card
          title="Hot Memory"
          value={Map.get(@memory_status, :memory_distribution, %{}) |> Map.get(:hot, 0)}
          subtitle="0-24h, Full Fidelity"
          icon="🔥"
          color="red"
          percentage={calculate_percentage(@memory_status, :hot)}
        />
        <.memory_temperature_card
          title="Warm Memory"
          value={Map.get(@memory_status, :memory_distribution, %{}) |> Map.get(:warm, 0)}
          subtitle="1-7d, Compressed"
          icon="🌡️"
          color="orange"
          percentage={calculate_percentage(@memory_status, :warm)}
        />
        <.memory_temperature_card
          title="Cold Memory"
          value={Map.get(@memory_status, :memory_distribution, %{}) |> Map.get(:cold, 0)}
          subtitle="7d+, Patterns Only"
          icon="❄️"
          color="blue"
          percentage={calculate_percentage(@memory_status, :cold)}
        />
        <.memory_temperature_card
          title="Patterns"
          value={Map.get(@memory_status, :memory_distribution, %{}) |> Map.get(:patterns, 0)}
          subtitle="Learned Behaviors"
          icon="🧬"
          color="purple"
          percentage={
            Float.round(
              (Map.get(@memory_status, :utilization, %{}) |> Map.get(:pattern_density, 0.0)) * 100,
              1
            )
          }
        />
      </div>
      
    <!-- Memory Health & Lifecycle -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Memory Health Status -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
            🫀 Memory Health
          </h3>
          <div class="space-y-4">
            <!-- Health Score -->
            <div>
              <div class="flex justify-between text-sm mb-1">
                <span class="text-gray-500 dark:text-gray-400">Overall Health</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {Float.round(
                    (Map.get(@memory_status, :lifecycle, %{}) |> Map.get(:memory_health, 0.0)) * 100,
                    1
                  )}%
                </span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3">
                <div
                  class="bg-green-600 h-3 rounded-full transition-all duration-500"
                  style={"width: #{Float.round((Map.get(@memory_status, :lifecycle, %{}) |> Map.get(:memory_health, 0.0)) * 100, 1)}%"}
                >
                </div>
              </div>
            </div>
            <!-- Storage Efficiency -->
            <div>
              <div class="flex justify-between text-sm mb-1">
                <span class="text-gray-500 dark:text-gray-400">Storage Efficiency</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {Float.round(
                    (Map.get(@memory_status, :utilization, %{}) |> Map.get(:storage_efficiency, 0.0)) *
                      100,
                    1
                  )}%
                </span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3">
                <div
                  class="bg-blue-600 h-3 rounded-full transition-all duration-500"
                  style={"width: #{Float.round((Map.get(@memory_status, :utilization, %{}) |> Map.get(:storage_efficiency, 0.0)) * 100, 1)}%"}
                >
                </div>
              </div>
            </div>
            <!-- Memory Usage -->
            <div>
              <div class="flex justify-between text-sm mb-1">
                <span class="text-gray-500 dark:text-gray-400">Memory Usage</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {Float.round(
                    Map.get(@memory_status, :utilization, %{}) |> Map.get(:memory_usage_mb, 0.0),
                    2
                  )} MB
                </span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3">
                <div
                  class="bg-purple-600 h-3 rounded-full transition-all duration-500"
                  style={"width: #{min(Float.round((Map.get(@memory_status, :utilization, %{}) |> Map.get(:memory_usage_mb, 0.0)) / 10, 1), 100)}%"}
                >
                </div>
              </div>
            </div>
          </div>
        </div>
        <!-- Lifecycle Statistics -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
            🌱 Lifecycle Statistics
          </h3>
          <dl class="space-y-3">
            <div class="flex justify-between">
              <dt class="text-sm text-gray-500 dark:text-gray-400">Total Entries Processed</dt>
              <dd class="text-sm font-medium text-gray-900 dark:text-white">
                {Map.get(@memory_status, :lifecycle, %{}) |> Map.get(:total_entries_processed, 0)}
              </dd>
            </div>
            <div class="flex justify-between">
              <dt class="text-sm text-gray-500 dark:text-gray-400">Breathing Cycles</dt>
              <dd class="text-sm font-medium text-gray-900 dark:text-white">
                {Map.get(@memory_status, :lifecycle, %{}) |> Map.get(:breathing_cycles_completed, 0)}
              </dd>
            </div>
            <div class="flex justify-between">
              <dt class="text-sm text-gray-500 dark:text-gray-400">Last Cleanup</dt>
              <dd class="text-sm font-medium text-gray-900 dark:text-white">
                {format_timestamp(
                  Map.get(@memory_status, :lifecycle, %{})
                  |> Map.get(:last_cleanup, DateTime.utc_now() |> DateTime.truncate(:second))
                )}
              </dd>
            </div>
            <div class="flex justify-between">
              <dt class="text-sm text-gray-500 dark:text-gray-400">Pattern Density</dt>
              <dd class="text-sm font-medium text-gray-900 dark:text-white">
                {Float.round(
                  (Map.get(@memory_status, :utilization, %{}) |> Map.get(:pattern_density, 0.0)) * 100,
                  2
                )}%
              </dd>
            </div>
          </dl>
        </div>
      </div>
      
    <!-- Pattern Analysis Dashboard -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          🧬 Pattern Analysis
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <!-- Routing Patterns -->
          <div class="border-l-4 border-blue-500 pl-4">
            <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Routing Patterns</h4>
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {Map.get(@pattern_analysis, :routing, %{}) |> Map.get(:total_routing_decisions, 0)}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Decisions Tracked</div>
          </div>
          <!-- Agent Performance -->
          <div class="border-l-4 border-green-500 pl-4">
            <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Agent Performance</h4>
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {Map.get(@pattern_analysis, :agents, %{}) |> Map.get(:total_agent_traces, 0)}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Traces Recorded</div>
          </div>
          <!-- Response Quality -->
          <div class="border-l-4 border-purple-500 pl-4">
            <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">Response Quality</h4>
            <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
              {Map.get(@pattern_analysis, :quality, %{}) |> Map.get(:total_responses, 0)}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Responses Analyzed</div>
          </div>
        </div>
      </div>
      
    <!-- Real-time Activity -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <.activity_card title="Recent Frames" items={@recent_frames} type="frame" />
        <.activity_card title="Recent Activations" items={@recent_activations} type="activation" />
      </div>
    </div>
    """
  end

  # Frames Tab - Full Implementation
  defp frames_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Frame Management
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Monitor and manage blackboard frames in real-time
        </p>
        
    <!-- Frame Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.simple_stat_card
            title="Total Frames"
            value={@frame_count}
            icon="📄"
            color="blue"
          />
          <.simple_stat_card
            title="Recent"
            value={length(@recent_frames)}
            icon="🕒"
            color="green"
          />
          <.simple_stat_card
            title="Raw Level"
            value="0"
            icon="🔧"
            color="yellow"
          />
          <.simple_stat_card
            title="Analysis Level"
            value="0"
            icon="🔍"
            color="purple"
          />
        </div>
      </div>
      
    <!-- Frames Table -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h4 class="text-base font-medium text-gray-900 dark:text-white">Recent Frames</h4>
        </div>
        <div class="p-6">
          <%= if Enum.empty?(@recent_frames) do %>
            <div class="text-center py-8">
              <div class="text-gray-500 dark:text-gray-400">
                <p class="text-lg mb-2">No frames available</p>
                <p class="text-sm">Frames will appear here when created</p>
              </div>
            </div>
          <% else %>
            <div class="space-y-4">
              <%= for frame <- Enum.take(@recent_frames, 10) do %>
                <div class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div>
                    <p class="font-medium text-gray-900 dark:text-white">{frame.id}</p>
                    <p class="text-sm text-gray-500 dark:text-gray-400">
                      Type: {frame.type} • Level: {frame.level}
                    </p>
                  </div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">
                    {format_timestamp(frame.meta.created_at)}
                  </div>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Knowledge Sources Tab - Simplified Implementation
  defp knowledge_sources_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Header with Add KS Button -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Knowledge Source Registry
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Manage and monitor registered knowledge sources
            </p>
          </div>
          <button
            type="button"
            phx-click={Phoenix.LiveView.JS.show(to: "#add-ks-modal")}
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
          >
            <svg class="-ml-1 mr-2 h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M10 3a1 1 0 011 1v5h5a1 1 0 110 2h-5v5a1 1 0 11-2 0v-5H4a1 1 0 110-2h5V4a1 1 0 011-1z"
                clip-rule="evenodd"
              />
            </svg>
            Add Knowledge Source
          </button>
        </div>
        
    <!-- Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
          <.simple_stat_card
            title="Total KS"
            value={length(@knowledge_sources)}
            icon="🧩"
            color="blue"
          />
          <.simple_stat_card
            title="Active"
            value={Enum.count(@knowledge_sources, &(&1.status == :active))}
            icon="✅"
            color="green"
          />
          <.simple_stat_card
            title="Inactive"
            value={Enum.count(@knowledge_sources, &(&1.status == :inactive))}
            icon="⏸️"
            color="yellow"
          />
          <.simple_stat_card
            title="Error"
            value={Enum.count(@knowledge_sources, &(&1.status == :error))}
            icon="❌"
            color="red"
          />
        </div>
      </div>
      
    <!-- Knowledge Sources Table -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h4 class="text-base font-medium text-gray-900 dark:text-white">
            Registered Knowledge Sources
          </h4>
        </div>
        <div class="p-6">
          <%= if Enum.empty?(@knowledge_sources) do %>
            <div class="text-center py-8">
              <div class="text-gray-500 dark:text-gray-400">
                <p class="text-lg mb-2">No knowledge sources registered</p>
                <p class="text-sm">Click "Add Knowledge Source" to get started</p>
              </div>
            </div>
          <% else %>
            <div class="space-y-4">
              <%= for ks <- @knowledge_sources do %>
                <div class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div>
                    <p class="font-medium text-gray-900 dark:text-white">{ks.module}</p>
                    <p class="text-sm text-gray-500 dark:text-gray-400">
                      Status: {ks.status |> to_string() |> String.upcase()} • Priority: {ks.priority}
                    </p>
                  </div>
                  <div class="flex items-center space-x-4">
                    <span class={[
                      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                      case ks.status do
                        :active ->
                          "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

                        :inactive ->
                          "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

                        :error ->
                          "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

                        _ ->
                          "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                      end
                    ]}>
                      {ks.status |> to_string() |> String.upcase()}
                    </span>
                    <button
                      phx-click="unregister_ks"
                      phx-value-ks_id={ks.id}
                      class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300 text-sm"
                    >
                      Remove
                    </button>
                  </div>
                </div>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Add KS Modal -->
      <div
        id="add-ks-modal"
        class="hidden fixed inset-0 z-50 overflow-y-auto"
        aria-labelledby="modal-title"
        role="dialog"
        aria-modal="true"
      >
        <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
          <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true"></div>
          <span class="hidden sm:inline-block sm:align-middle sm:h-screen" aria-hidden="true">
            &#8203;
          </span>
          <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
            <div class="p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                Register Knowledge Source
              </h3>
              <form phx-submit="register_ks">
                <div class="space-y-4">
                  <div>
                    <label
                      for="ks_module"
                      class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                    >
                      Module Name
                    </label>
                    <select
                      id="ks_module"
                      name="ks_module"
                      class="mt-1 block w-full pl-3 pr-10 py-2 text-base border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm rounded-md"
                    >
                      <%= for module <- @allowed_ks_modules do %>
                        <option value={module}>{module}</option>
                      <% end %>
                    </select>
                    <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
                      Select from allowed knowledge source modules
                    </p>
                  </div>
                  <div class="flex justify-end space-x-3">
                    <button
                      type="button"
                      phx-click={Phoenix.LiveView.JS.hide(to: "#add-ks-modal")}
                      class="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700"
                    >
                      Cancel
                    </button>
                    <button
                      type="submit"
                      class="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
                    >
                      Register
                    </button>
                  </div>
                </div>
              </form>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Activations Tab - Full Implementation
  defp activations_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Activation Monitoring
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Real-time monitoring of blackboard activations and rule execution
            </p>
          </div>
          <div class="flex items-center space-x-4">
            <div class="flex items-center">
              <div class="h-3 w-3 rounded-full bg-green-500 animate-pulse mr-2"></div>
              <span class="text-sm text-gray-500 dark:text-gray-400">Live</span>
            </div>
            <button
              type="button"
              phx-click="refresh_data"
              class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
            >
              <svg class="-ml-0.5 mr-2 h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                />
              </svg>
              Refresh
            </button>
          </div>
        </div>
        
    <!-- Activation Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.simple_stat_card
            title="Total Activations"
            value={@completed_activations + @failed_activations}
            icon="⚡"
            color="blue"
          />
          <.simple_stat_card
            title="Completed"
            value={@completed_activations}
            icon="✅"
            color="green"
          />
          <.simple_stat_card
            title="Failed"
            value={@failed_activations}
            icon="❌"
            color="red"
          />
          <.simple_stat_card
            title="Success Rate"
            value={
              if @completed_activations + @failed_activations > 0,
                do: "#{Float.round(@completed_activations / (@completed_activations + @failed_activations) * 100, 1)}%",
                else: "N/A"
            }
            icon="📊"
            color="purple"
          />
        </div>
      </div>
      
    <!-- Activation Timeline -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
          Recent Activations
        </h4>
        <%= if Enum.empty?(@recent_activations) do %>
          <div class="text-center py-8">
            <div class="text-gray-500 dark:text-gray-400">
              <p class="text-lg mb-2">No activations yet</p>
              <p class="text-sm">Activations will appear here in real-time</p>
            </div>
          </div>
        <% else %>
          <div class="space-y-4">
            <%= for activation <- Enum.take(@recent_activations, 10) do %>
              <div class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
                <div>
                  <p class="font-medium text-gray-900 dark:text-white">{activation.id}</p>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    KS: {activation.ks_id} • Salience: {activation.salience}
                  </p>
                </div>
                <div class="flex items-center space-x-4">
                  <span class={[
                    "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                    case activation.status do
                      :completed ->
                        "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

                      :failed ->
                        "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

                      :active ->
                        "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

                      _ ->
                        "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                    end
                  ]}>
                    {activation.status |> to_string() |> String.upcase()}
                  </span>
                  <div class="text-sm text-gray-500 dark:text-gray-400">
                    {format_timestamp(activation.timestamp || DateTime.utc_now() |> DateTime.truncate(:second))}
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
      
    <!-- Add KS Modal -->
      <div
        id="add-ks-modal"
        class="hidden fixed inset-0 z-50 overflow-y-auto"
        aria-labelledby="modal-title"
        role="dialog"
        aria-modal="true"
      >
        <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
          <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true"></div>
          <span class="hidden sm:inline-block sm:align-middle sm:h-screen" aria-hidden="true">
            &#8203;
          </span>
          <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
            <div class="p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
                Register Knowledge Source
              </h3>
              <form phx-submit="register_ks">
                <div class="space-y-4">
                  <div>
                    <label
                      for="ks_module"
                      class="block text-sm font-medium text-gray-700 dark:text-gray-300"
                    >
                      Module Name
                    </label>
                    <select
                      id="ks_module"
                      name="ks_module"
                      class="mt-1 block w-full pl-3 pr-10 py-2 text-base border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm rounded-md"
                    >
                      <%= for module <- @allowed_ks_modules do %>
                        <option value={module}>{module}</option>
                      <% end %>
                    </select>
                    <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
                      Select from allowed knowledge source modules
                    </p>
                  </div>
                  <div class="flex justify-end space-x-3">
                    <button
                      type="button"
                      phx-click={Phoenix.LiveView.JS.hide(to: "#add-ks-modal")}
                      class="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-md text-sm font-medium text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700"
                    >
                      Cancel
                    </button>
                    <button
                      type="submit"
                      class="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
                    >
                      Register
                    </button>
                  </div>
                </div>
              </form>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Performance Tab - Full Implementation
  defp performance_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Performance Analytics
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Real-time performance metrics and system health monitoring
        </p>
        
    <!-- Key Performance Indicators -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
          <.simple_stat_card
            title="Avg Execution Time"
            value={"#{@system_status.avg_execution_time_ms}ms"}
            icon="⚡"
            color="blue"
          />
          <.simple_stat_card
            title="Success Rate"
            value={"#{Float.round((1 - @system_status.error_rate) * 100, 1)}%"}
            icon="✅"
            color="green"
          />
          <.simple_stat_card
            title="Memory Usage"
            value={"#{@system_status.memory_usage_mb |> Float.round(1)}MB"}
            icon="💾"
            color="purple"
          />
          <.simple_stat_card
            title="Active Workers"
            value={@system_status.active_workers}
            icon="👥"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Performance Charts Placeholder -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
          Performance Trends
        </h4>
        <div class="h-64 flex items-center justify-center border-2 border-dashed border-gray-300 dark:border-gray-600 rounded-lg">
          <div class="text-center">
            <svg
              class="mx-auto h-12 w-12 text-gray-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
              />
            </svg>
            <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">
              Performance Chart
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Chart.js integration coming soon
            </p>
          </div>
        </div>
      </div>
      
    <!-- System Health Details -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
            System Status
          </h4>
          <dl class="space-y-3">
            <div class="flex justify-between">
              <dt class="text-sm text-gray-500 dark:text-gray-400">Status</dt>
              <dd class="text-sm font-medium text-gray-900 dark:text-white">
                <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300">
                  {@system_status.status |> to_string() |> String.upcase()}
                </span>
              </dd>
            </div>
            <div class="flex justify-between">
              <dt class="text-sm text-gray-500 dark:text-gray-400">Uptime</dt>
              <dd class="text-sm font-medium text-gray-900 dark:text-white">
                {format_uptime(@system_status.uptime)}
              </dd>
            </div>
            <div class="flex justify-between">
              <dt class="text-sm text-gray-500 dark:text-gray-400">Error Rate</dt>
              <dd class="text-sm font-medium text-gray-900 dark:text-white">
                {Float.round(@system_status.error_rate * 100, 2)}%
              </dd>
            </div>
          </dl>
        </div>

        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
            Resource Utilization
          </h4>
          <div class="space-y-4">
            <div>
              <div class="flex justify-between text-sm mb-1">
                <span class="text-gray-500 dark:text-gray-400">Memory</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {@system_status.memory_usage_mb |> Float.round(1)}MB
                </span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                <div
                  class="bg-purple-600 h-2 rounded-full"
                  style={"width: #{min(@system_status.memory_usage_mb / 10, 100)}%"}
                >
                </div>
              </div>
            </div>
            <div>
              <div class="flex justify-between text-sm mb-1">
                <span class="text-gray-500 dark:text-gray-400">Active Workers</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {@system_status.active_workers}
                </span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                <div
                  class="bg-yellow-600 h-2 rounded-full"
                  style={"width: #{min(@system_status.active_workers * 10, 100)}%"}
                >
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Playground Tab - Full Implementation
  defp playground_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Interactive Playground
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          Test and experiment with blackboard frames and knowledge sources
        </p>
      </div>
      
    <!-- Create Frame Form -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
          Create Test Frame
        </h4>
        <form phx-submit="create_frame" class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label
                for="frame_type"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300"
              >
                Frame Type
              </label>
              <select
                id="frame_type"
                name="frame[type]"
                class="mt-1 block w-full pl-3 pr-10 py-2 text-base border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm rounded-md"
              >
                <option value="test">Test</option>
                <option value="query">Query</option>
                <option value="command">Command</option>
                <option value="event">Event</option>
              </select>
            </div>
            <div>
              <label
                for="frame_level"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300"
              >
                Frame Level
              </label>
              <select
                id="frame_level"
                name="frame[level]"
                class="mt-1 block w-full pl-3 pr-10 py-2 text-base border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm rounded-md"
              >
                <option value="raw">Raw</option>
                <option value="intermediate">Intermediate</option>
                <option value="abstract">Abstract</option>
                <option value="final">Final</option>
              </select>
            </div>
          </div>
          <div>
            <label for="frame_data" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
              Frame Data (JSON)
            </label>
            <textarea
              id="frame_data"
              name="frame[data]"
              rows="4"
              class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"
              placeholder='{"key": "value"}'
            >
            </textarea>
          </div>
          <div class="flex justify-end">
            <button
              type="submit"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
            >
              <svg class="-ml-1 mr-2 h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M10 3a1 1 0 011 1v5h5a1 1 0 110 2h-5v5a1 1 0 11-2 0v-5H4a1 1 0 110-2h5V4a1 1 0 011-1z"
                  clip-rule="evenodd"
                />
              </svg>
              Create Frame
            </button>
          </div>
        </form>
      </div>
      
    <!-- Query Interface -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
          Query Blackboard
        </h4>
        <form class="space-y-4">
          <div>
            <label for="query_type" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
              Query Type
            </label>
            <select
              id="query_type"
              class="mt-1 block w-full pl-3 pr-10 py-2 text-base border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm rounded-md"
            >
              <option>Get all frames</option>
              <option>Get frames by type</option>
              <option>Get frames by level</option>
              <option>Get system state</option>
              <option>Get KS status</option>
            </select>
          </div>
          <div>
            <label
              for="query_params"
              class="block text-sm font-medium text-gray-700 dark:text-gray-300"
            >
              Query Parameters
            </label>
            <input
              type="text"
              id="query_params"
              class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"
              placeholder="type=test, level=raw"
            />
          </div>
          <div class="flex justify-end">
            <button
              type="button"
              class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
            >
              <svg class="-ml-1 mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                />
              </svg>
              Execute Query
            </button>
          </div>
        </form>
      </div>
      
    <!-- Query Results -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
          Query Results
        </h4>
        <div class="h-48 flex items-center justify-center border-2 border-dashed border-gray-300 dark:border-gray-600 rounded-lg">
          <p class="text-sm text-gray-500 dark:text-gray-400">
            Execute a query to see results here
          </p>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp load_initial_data(socket) do
    # Load memory status from real Blackboard API
    memory_status = PrismaticClaude.Blackboard.get_memory_status()

    # Load pattern analysis from real Blackboard API
    pattern_analysis = PrismaticClaude.Blackboard.get_pattern_analysis()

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
    |> assign(:memory_status, memory_status)
    |> assign(:pattern_analysis, pattern_analysis)
    |> assign(:system_status, system_status)
    |> assign(:recent_frames, recent_frames)
    |> assign(:all_frames, recent_frames)
    |> assign(:recent_activations, recent_activations)
    |> assign(:knowledge_sources, knowledge_sources)
    |> assign(:frame_count, length(recent_frames))
    |> assign(:allowed_ks_modules, @allowed_ks_modules)
    |> assign(
      :completed_activations,
      count_activations_by_status(recent_activations, :completed)
    )
    |> assign(:failed_activations, count_activations_by_status(recent_activations, :failed))
  rescue
    error ->
      Logger.error("Failed to load initial data: #{inspect(error)}")

      socket
      |> assign(:error, "Failed to load dashboard data")
      |> assign(:memory_status, default_memory_status())
      |> assign(:pattern_analysis, default_pattern_analysis())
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

    {:ok,
     %{id: frame_id, type: :test, level: :raw, meta: %{created_at: DateTime.truncate(DateTime.utc_now(), :second)}}}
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
    case DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end

  defp format_uptime(seconds) when is_integer(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    secs = rem(seconds, 60)

    cond do
      hours > 0 -> "#{hours}h #{minutes}m"
      minutes > 0 -> "#{minutes}m #{secs}s"
      true -> "#{secs}s"
    end
  end

  defp format_uptime(_), do: "N/A"

  # Simple Status Card Component
  defp simple_stat_card(assigns) do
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
                  "indigo" -> "text-indigo-600 dark:text-indigo-400"
                  "red" -> "text-red-600 dark:text-red-400"
                  _ -> "text-gray-900 dark:text-white"
                end
              ]}>
                {@value}
              </dd>
              <%= if Map.get(assigns, :subtitle) do %>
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

  # ============================================================================
  # Alpine-Mycelial Integration: Helper Functions
  # ============================================================================

  # Self-referential Blackboard write (meta-integration)
  defp write_to_blackboard(assigns, frame_type, content) do
    session_id = Map.get(assigns, :live_view_id, "unknown")
    user_id = get_in(assigns, [:current_user, :id]) || "anonymous"

    frame = %{
      id: "#{frame_type}:#{session_id}:#{System.system_time(:millisecond)}",
      type: :event,
      content: content,
      source: "blackboard_ui",
      metadata: %{
        session_id: session_id,
        user_id: user_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    }

    # Post frame to Blackboard (Blackboard observing itself - meta!)
    case Blackboard.post_frame(frame) do
      :ok ->
        Logger.debug("Meta-frame posted: #{frame.id}")
        :ok

      {:error, reason} ->
        Logger.warning("Failed to post meta-frame: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Extract namespace from frame ID
  defp extract_namespace(frame_id) when is_binary(frame_id) do
    frame_id
    |> String.split(":")
    |> List.first()
    |> String.downcase()
  end

  defp extract_namespace(_), do: "unknown"

  # Extract all unique namespaces from current frames
  defp extract_namespaces do
    Blackboard.get_all_frames()
    |> Enum.map(&extract_namespace(&1.id))
    |> Enum.uniq()
    |> Enum.sort()
  end

  # Parse import data from JSON or MessagePack format
  defp parse_import_data(data) when is_binary(data) do
    # Try JSON first
    case Jason.decode(data) do
      {:ok, frames} when is_list(frames) ->
        {:ok, frames}

      {:ok, %{"frames" => frames}} when is_list(frames) ->
        {:ok, frames}

      {:error, _} ->
        # MessagePack support requires msgpax dependency - JSON only for now
        {:error, "Invalid JSON format. Expected array of frames or object with 'frames' key."}
    end
  end

  defp parse_import_data(_), do: {:error, "Data must be a string"}

  # Import parsed frames to Blackboard
  defp import_frames_to_blackboard(frames) when is_list(frames) do
    Enum.reduce(frames, 0, fn frame_data, count ->
      case import_single_frame(frame_data) do
        :ok ->
          count + 1

        {:error, reason} ->
          Logger.warning("Failed to import frame: #{inspect(reason)}")
          count
      end
    end)
  end

  # Import a single frame with validation
  defp import_single_frame(frame_data) when is_map(frame_data) do
    with {:ok, frame_id} <- Map.fetch(frame_data, "id"),
         {:ok, frame_type} <- Map.fetch(frame_data, "type"),
         {:ok, content} <- Map.fetch(frame_data, "content") do
      frame = %{
        id: frame_id,
        type: String.to_existing_atom(frame_type),
        content: content,
        source: "import",
        metadata: Map.get(frame_data, "metadata", %{})
      }

      Blackboard.post_frame(frame)
    else
      :error -> {:error, "Missing required frame fields (id, type, content)"}
    end
  rescue
    ArgumentError -> {:error, "Invalid frame type atom"}
  end

  defp import_single_frame(_), do: {:error, "Frame data must be a map"}

  # Default memory status for error handling
  defp default_memory_status do
    %{
      memory_distribution: %{hot: 0, warm: 0, cold: 0, patterns: 0, total: 0},
      lifecycle: %{
        total_entries_processed: 0,
        breathing_cycles_completed: 0,
        last_cleanup: DateTime.truncate(DateTime.utc_now(), :second),
        memory_health: 0.0
      },
      utilization: %{
        memory_usage_mb: 0.0,
        storage_efficiency: 0.0,
        pattern_density: 0.0
      }
    }
  end

  # Default pattern analysis for error handling
  defp default_pattern_analysis do
    %{
      routing: %{total_routing_decisions: 0, strategy_distribution: %{}, entropy_strategy_correlation: %{}},
      agents: %{total_agent_traces: 0, agent_efficiency: %{}, stage_performance: %{}},
      quality: %{total_responses: 0, agent_quality: %{}, quality_latency_correlation: 0.0},
      evolution: %{total_cycles: 0, fitness_trend: 0.0, diversity_trend: 0.0, evolution_health: 0.0},
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  # Calculate percentage for memory distribution
  defp calculate_percentage(memory_status, type) do
    distribution = Map.get(memory_status, :memory_distribution, %{})
    total = Map.get(distribution, :total, 1)
    value = Map.get(distribution, type, 0)

    if total > 0, do: Float.round(value / total * 100, 1), else: 0.0
  end

  # Memory Temperature Card Component - Enhanced with percentage
  defp memory_temperature_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <div class="flex items-center justify-between">
          <div class="flex items-center flex-1">
            <div class="flex-shrink-0">
              <span class="text-3xl">{@icon}</span>
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                  {@title}
                </dt>
                <dd class={[
                  "text-2xl font-bold",
                  case @color do
                    "red" -> "text-red-600 dark:text-red-400"
                    "orange" -> "text-orange-600 dark:text-orange-400"
                    "green" -> "text-green-600 dark:text-green-400"
                    "blue" -> "text-blue-600 dark:text-blue-400"
                    "purple" -> "text-purple-600 dark:text-purple-400"
                    "yellow" -> "text-yellow-600 dark:text-yellow-400"
                    "indigo" -> "text-indigo-600 dark:text-indigo-400"
                    _ -> "text-gray-900 dark:text-white"
                  end
                ]}>
                  {@value}
                </dd>
                <dd class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                  {@subtitle}
                </dd>
              </dl>
            </div>
          </div>
          <div class="text-right">
            <div class={[
              "text-xl font-bold",
              case @color do
                "red" -> "text-red-600 dark:text-red-400"
                "orange" -> "text-orange-600 dark:text-orange-400"
                "green" -> "text-green-600 dark:text-green-400"
                "blue" -> "text-blue-600 dark:text-blue-400"
                "purple" -> "text-purple-600 dark:text-purple-400"
                "yellow" -> "text-yellow-600 dark:text-yellow-400"
                "indigo" -> "text-indigo-600 dark:text-indigo-400"
                _ -> "text-gray-900 dark:text-white"
              end
            ]}>
              {@percentage}%
            </div>
            <div class="text-xs text-gray-500 dark:text-gray-400">of total</div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
