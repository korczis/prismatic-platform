defmodule PrismaticWeb.MycelialBridgeDashboardLive do
  # OTEL:NO_LOGGING_OK - LiveView telemetry handled by Phoenix framework
  @moduledoc """
  LiveView Dashboard for Mycelial Cross-Editor Bridge Monitoring.

  Real-time visualization of the mycelial network coordination system across
  all supported editors: Zed, Windsurf, Claude Code, and Aide.

  ## Features

  - Real-time network health visualization
  - Pattern propagation tracking with latency metrics
  - Cross-editor sync status monitoring
  - Emergence detection alerts and pattern display
  - Interactive controls for sync, heal, and diagnostics

  ## Offline Mode

  When the MycelialBridge GenServer is not running (e.g., in production where
  it may not be started), the dashboard renders with safe defaults and displays
  an "offline" banner. All buttons are disabled and no GenServer calls are made.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.AIAD.MycelialBridge

  require Logger

  @refresh_interval 2_000

  @doc false
  @spec bridge_available?() :: boolean()
  defp bridge_available? do
    Process.whereis(MycelialBridge) != nil
  end

  @doc false
  @spec offline_defaults() :: keyword()
  defp offline_defaults do
    [
      bridge_status: :offline,
      bridge_health: nil,
      emergent_patterns: [],
      propagation_history: [],
      loading: false,
      last_refresh: DateTime.truncate(DateTime.utc_now(), :second)
    ]
  end

  @impl true
  def mount(_params, _session, socket) do
    socket =
      assign(socket,
        bridge_status: nil,
        bridge_health: nil,
        emergent_patterns: [],
        propagation_history: [],
        selected_editor: nil,
        loading: true,
        error: nil,
        last_refresh: DateTime.truncate(DateTime.utc_now(), :second)
      )

    if bridge_available?() do
      if connected?(socket) do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial_bridge:events")
        schedule_refresh()
      end

      socket =
        try do
          fetch_bridge_data(socket)
        rescue
          e ->
            Logger.warning("fetch_bridge_data failed in mount: #{inspect(e)}")
            assign(socket, loading: false)
        end

      {:ok, socket}
    else
      # Bridge not running -- render with safe defaults, no GenServer calls
      if connected?(socket) do
        # Still schedule refresh so we can detect if bridge comes online
        schedule_refresh()
      end

      {:ok, assign(socket, offline_defaults() ++ [selected_editor: nil, error: nil])}
    end
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()

    if bridge_available?() do
      socket =
        try do
          fetch_bridge_data(socket)
        rescue
          e ->
            Logger.warning("fetch_bridge_data failed in refresh: #{inspect(e)}")
            socket
        end

      {:noreply, socket}
    else
      {:noreply, assign(socket, offline_defaults())}
    end
  end

  @impl true
  def handle_info({:mycelial_bridge, event, data}, socket) do
    if bridge_available?() do
      socket =
        case event do
          :propagation_completed ->
            update_propagation_history(socket, data)

          :emergence_detected ->
            prepend_emergent_pattern(socket, data)

          :full_sync_completed ->
            try do
              socket
              |> put_flash(:info, "Full synchronization completed")
              |> fetch_bridge_data()
            rescue
              e ->
                Logger.warning("fetch_bridge_data failed in full_sync_completed: #{inspect(e)}")
                put_flash(socket, :info, "Full synchronization completed")
            end

          :health_check ->
            assign(socket, bridge_health: data)

          _ ->
            socket
        end

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  # Catch-all for unexpected messages (prevents crashes)
  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("sync_all", _params, socket) do
    if bridge_available?() do
      case call_bridge(:sync_all_editors) do
        :ok ->
          {:noreply,
           socket
           |> put_flash(:info, "Synchronization triggered")
           |> safe_fetch_bridge_data()}

        {:error, reason} ->
          {:noreply, put_flash(socket, :error, "Sync failed: #{inspect(reason)}")}
      end
    else
      {:noreply, put_flash(socket, :error, "Bridge is offline")}
    end
  end

  @impl true
  def handle_event("heal", _params, socket) do
    if bridge_available?() do
      case call_bridge(:heal) do
        :ok ->
          {:noreply,
           socket
           |> put_flash(:info, "Healing process initiated")
           |> safe_fetch_bridge_data()}

        {:error, reason} ->
          {:noreply, put_flash(socket, :error, "Heal failed: #{inspect(reason)}")}
      end
    else
      {:noreply, put_flash(socket, :error, "Bridge is offline")}
    end
  end

  @impl true
  def handle_event("select_editor", %{"editor" => editor}, socket) do
    {:noreply, assign(socket, selected_editor: String.to_existing_atom(editor))}
  rescue
    _ -> {:noreply, socket}
  end

  @impl true
  def handle_event("clear_selection", _params, socket) do
    {:noreply, assign(socket, selected_editor: nil)}
  end

  @impl true
  def handle_event("propagate_test", _params, socket) do
    if bridge_available?() do
      test_pattern = %{
        name: "test-pattern",
        description: "Test pattern for propagation verification",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }

      case call_bridge({:propagate_pattern, :session_context, test_pattern, []}) do
        :ok ->
          {:noreply, put_flash(socket, :info, "Test pattern propagated successfully")}

        {:partial, results} ->
          {:noreply, put_flash(socket, :warning, "Partial propagation: #{inspect(results)}")}

        {:error, reason} ->
          {:noreply, put_flash(socket, :error, "Propagation failed: #{inspect(reason)}")}
      end
    else
      {:noreply, put_flash(socket, :error, "Bridge is offline")}
    end
  end

  @doc false
  defp safe_fetch_bridge_data(socket) do
    fetch_bridge_data(socket)
  rescue
    e ->
      Logger.warning("safe_fetch_bridge_data failed: #{inspect(e)}")
      socket
  end

  defp fetch_bridge_data(socket) do
    if bridge_available?() do
      status = call_bridge(:get_status)
      health = call_bridge(:get_health)
      patterns = call_bridge(:get_emergent_patterns)

      assign(socket,
        bridge_status: elem_or_nil(status, 1),
        bridge_health: elem_or_nil(health, 1),
        emergent_patterns: elem_or_nil(patterns, 1) || [],
        loading: false,
        last_refresh: DateTime.truncate(DateTime.utc_now(), :second)
      )
    else
      assign(socket, offline_defaults())
    end
  end

  defp call_bridge(request) do
    case Process.whereis(MycelialBridge) do
      nil ->
        {:error, :bridge_not_available}

      _pid ->
        try do
          case request do
            :get_status -> MycelialBridge.get_status()
            :get_health -> MycelialBridge.get_health()
            :get_emergent_patterns -> MycelialBridge.get_emergent_patterns()
            :sync_all_editors -> MycelialBridge.sync_all_editors()
            :heal -> MycelialBridge.heal()
            {:propagate_pattern, type, data, opts} -> MycelialBridge.propagate_pattern(type, data, opts)
            _ -> {:error, :unknown_request}
          end
        rescue
          e ->
            Logger.warning("MycelialBridge call failed: #{inspect(e)}")
            {:error, e}
        catch
          :exit, reason ->
            Logger.warning("MycelialBridge call exited: #{inspect(reason)}")
            {:error, :bridge_exit}
        end
    end
  end

  defp elem_or_nil({:ok, value}, _), do: value
  defp elem_or_nil(_, default), do: default

  defp update_propagation_history(socket, data) do
    history = Enum.take([data | socket.assigns.propagation_history], 50)
    assign(socket, propagation_history: history)
  end

  defp prepend_emergent_pattern(socket, pattern) do
    patterns = Enum.take([pattern | socket.assigns.emergent_patterns], 20)
    assign(socket, emergent_patterns: patterns)
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  # --- Template helpers for offline detection ---

  @doc false
  defp bridge_offline?(bridge_status), do: bridge_status == :offline

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <!-- Offline Banner -->
      <%= if bridge_offline?(@bridge_status) do %>
        <div class="mb-6 p-4 rounded-lg bg-yellow-900/30 border border-yellow-600 text-yellow-200 flex items-center gap-3">
          <svg class="w-5 h-5 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M8.485 2.495c.673-1.167 2.357-1.167 3.03 0l6.28 10.875c.673 1.167-.17 2.625-1.516 2.625H3.72c-1.347 0-2.189-1.458-1.515-2.625L8.485 2.495zM10 5a.75.75 0 01.75.75v3.5a.75.75 0 01-1.5 0v-3.5A.75.75 0 0110 5zm0 9a1 1 0 100-2 1 1 0 000 2z"
              clip-rule="evenodd"
            />
          </svg>
          <div>
            <span class="font-semibold">Mycelial Bridge Offline</span>
            <span class="ml-2 text-yellow-300/80">
              The bridge GenServer is not running. Dashboard shows static defaults.
            </span>
          </div>
        </div>
      <% end %>
      
    <!-- Header -->
      <div class="mb-6 flex items-center justify-between">
        <div class="flex items-center gap-4">
          <h1 class="text-3xl font-bold text-white">
            Mycelial Bridge Dashboard
          </h1>
          <.health_indicator health={
            if bridge_offline?(@bridge_status), do: :offline, else: get_overall_health(@bridge_health)
          } />
        </div>
        <div class="flex gap-2">
          <button
            phx-click="sync_all"
            disabled={bridge_offline?(@bridge_status)}
            class={"px-4 py-2 text-white rounded-lg flex items-center gap-2 #{if bridge_offline?(@bridge_status), do: "bg-gray-600 cursor-not-allowed opacity-50", else: "bg-blue-600 hover:bg-blue-700"}"}
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
              />
            </svg>
            Sync All
          </button>
          <button
            phx-click="heal"
            disabled={bridge_offline?(@bridge_status)}
            class={"px-4 py-2 text-white rounded-lg flex items-center gap-2 #{if bridge_offline?(@bridge_status), do: "bg-gray-600 cursor-not-allowed opacity-50", else: "bg-green-600 hover:bg-green-700"}"}
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4.318 6.318a4.5 4.5 0 000 6.364L12 20.364l7.682-7.682a4.5 4.5 0 00-6.364-6.364L12 7.636l-1.318-1.318a4.5 4.5 0 00-6.364 0z"
              />
            </svg>
            Heal
          </button>
          <button
            phx-click="propagate_test"
            disabled={bridge_offline?(@bridge_status)}
            class={"px-4 py-2 text-white rounded-lg flex items-center gap-2 #{if bridge_offline?(@bridge_status), do: "bg-gray-600 cursor-not-allowed opacity-50", else: "bg-purple-600 hover:bg-purple-700"}"}
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
            </svg>
            Test
          </button>
        </div>
      </div>

      <%= if @loading do %>
        <div class="flex items-center justify-center h-64">
          <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
        </div>
      <% else %>
        <!-- Bridge Status Cards -->
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-4 mb-6">
          <.status_card
            title="Bridge ID"
            value={
              if bridge_offline?(@bridge_status), do: "Offline", else: get_in_safe(@bridge_status, [:bridge_id]) || "N/A"
            }
            icon="server"
            color="blue"
          />
          <.status_card
            title="Uptime"
            value={
              if bridge_offline?(@bridge_status),
                do: "N/A",
                else: format_uptime(get_in_safe(@bridge_status, [:uptime_seconds]) || 0)
            }
            icon="clock"
            color="green"
          />
          <.status_card
            title="Pending"
            value={
              if bridge_offline?(@bridge_status), do: 0, else: get_in_safe(@bridge_status, [:pending_propagations]) || 0
            }
            icon="queue"
            color="yellow"
          />
          <.status_card
            title="Emergent Patterns"
            value={
              if bridge_offline?(@bridge_status), do: 0, else: get_in_safe(@bridge_status, [:emergent_patterns_count]) || 0
            }
            icon="sparkles"
            color="purple"
          />
        </div>
        
    <!-- Metrics Grid -->
        <div class="grid grid-cols-1 lg:grid-cols-5 gap-4 mb-6">
          <.metric_card
            title="Total Propagations"
            value={
              if bridge_offline?(@bridge_status),
                do: 0,
                else: get_in_safe(@bridge_status, [:metrics, :propagations_total]) || 0
            }
            color="blue"
          />
          <.metric_card
            title="Successful"
            value={
              if bridge_offline?(@bridge_status),
                do: 0,
                else: get_in_safe(@bridge_status, [:metrics, :propagations_successful]) || 0
            }
            color="green"
          />
          <.metric_card
            title="Failed"
            value={
              if bridge_offline?(@bridge_status),
                do: 0,
                else: get_in_safe(@bridge_status, [:metrics, :propagations_failed]) || 0
            }
            color="red"
          />
          <.metric_card
            title="Conflicts Resolved"
            value={
              if bridge_offline?(@bridge_status),
                do: 0,
                else: get_in_safe(@bridge_status, [:metrics, :conflicts_resolved]) || 0
            }
            color="yellow"
          />
          <.metric_card
            title="Avg Latency"
            value={
              if bridge_offline?(@bridge_status),
                do: "0ms",
                else: "#{safe_round(get_in_safe(@bridge_status, [:metrics, :avg_propagation_latency_ms]))}ms"
            }
            color="purple"
          />
        </div>
        
    <!-- Editor Status Grid -->
        <div class="bg-white/[0.03] rounded-lg shadow p-6 mb-6">
          <h2 class="text-xl font-bold mb-4 text-white">Editor Connections</h2>
          <div class="grid grid-cols-1 lg:grid-cols-4 gap-4">
            <%= if bridge_offline?(@bridge_status) do %>
              <p class="text-gray-400 col-span-4 text-center py-4">Bridge offline - no editor data available</p>
            <% else %>
              <%= for {editor, status} <- get_editors(@bridge_status) do %>
                <.editor_card
                  editor={editor}
                  status={status}
                  selected={@selected_editor == editor}
                  on_click="select_editor"
                />
              <% end %>
            <% end %>
          </div>
        </div>
        
    <!-- Two Column Layout: Emergence + History -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- Emergent Patterns -->
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h2 class="text-xl font-bold mb-4 text-white flex items-center gap-2">
              <svg class="w-5 h-5 text-purple-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M5 3v4M3 5h4M6 17v4m-2-2h4m5-16l2.286 6.857L21 12l-5.714 2.143L13 21l-2.286-6.857L5 12l5.714-2.143L13 3z"
                />
              </svg>
              Emergent Patterns
            </h2>
            <div class="space-y-3 max-h-64 overflow-y-auto">
              <%= if Enum.empty?(@emergent_patterns) do %>
                <p class="text-gray-400 text-center py-8">
                  No emergent patterns detected yet
                </p>
              <% else %>
                <%= for pattern <- @emergent_patterns do %>
                  <.pattern_card pattern={pattern} />
                <% end %>
              <% end %>
            </div>
          </div>
          
    <!-- Propagation History -->
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h2 class="text-xl font-bold mb-4 text-white flex items-center gap-2">
              <svg class="w-5 h-5 text-blue-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
                />
              </svg>
              Recent Propagations
            </h2>
            <div class="space-y-2 max-h-64 overflow-y-auto">
              <%= if Enum.empty?(@propagation_history) do %>
                <p class="text-gray-400 text-center py-8">
                  No propagations recorded yet
                </p>
              <% else %>
                <%= for entry <- @propagation_history do %>
                  <.propagation_entry entry={entry} />
                <% end %>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Selected Editor Detail (if selected) -->
        <%= if @selected_editor && !bridge_offline?(@bridge_status) && @bridge_status do %>
          <% editor_status = get_in_safe(@bridge_status, [:editors, @selected_editor]) %>
          <%= if editor_status do %>
            <div class="mt-6 bg-white/[0.03] rounded-lg shadow p-6">
              <div class="flex items-center justify-between mb-4">
                <h2 class="text-xl font-bold text-white">
                  {@selected_editor |> to_string() |> String.replace("_", " ") |> String.capitalize()} Details
                </h2>
                <button
                  phx-click="clear_selection"
                  class="text-gray-500 hover:text-gray-400 hover:text-gray-200"
                >
                  <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                  </svg>
                </button>
              </div>
              <.editor_detail
                editor={@selected_editor}
                status={editor_status}
              />
            </div>
          <% end %>
        <% end %>
      <% end %>
      
    <!-- Footer -->
      <div class="mt-6 text-center text-sm text-gray-400">
        Last refresh: {format_time(@last_refresh)}
      </div>
    </div>
    """
  end

  # Component: Health Indicator
  defp health_indicator(assigns) do
    {color, label} =
      case assigns.health do
        :healthy -> {"green", "Healthy"}
        :degraded -> {"yellow", "Degraded"}
        :unhealthy -> {"red", "Unhealthy"}
        :offline -> {"gray", "Offline"}
        _ -> {"gray", "Unknown"}
      end

    assigns = assign(assigns, color: color, label: label)

    ~H"""
    <span class={"inline-flex items-center px-3 py-1 rounded-full text-sm font-semibold bg-#{@color}-100 text-#{@color}-800 bg-#{@color}-900 text-#{@color}-200"}>
      <span class={"w-2 h-2 mr-2 rounded-full bg-#{@color}-500 #{if @health == :healthy, do: "animate-pulse", else: ""}"}>
      </span>
      {@label}
    </span>
    """
  end

  # Component: Status Card
  defp status_card(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-2">
        <span class="text-sm text-gray-400">{@title}</span>
        <.card_icon icon={@icon} color={@color} />
      </div>
      <p class={"text-2xl font-bold text-#{@color}-600 text-#{@color}-400 truncate"}>
        {@value}
      </p>
    </div>
    """
  end

  # Component: Metric Card
  defp metric_card(assigns) do
    ~H"""
    <div class={"p-4 rounded-lg bg-#{@color}-50 bg-#{@color}-900/20 border border-#{@color}-200 border-#{@color}-800"}>
      <div class="text-sm text-gray-400">{@title}</div>
      <div class={"text-2xl font-bold text-#{@color}-600 text-#{@color}-400 mt-1"}>
        {@value}
      </div>
    </div>
    """
  end

  # Component: Editor Card
  defp editor_card(assigns) do
    ~H"""
    <div
      phx-click={@on_click}
      phx-value-editor={@editor}
      class={"p-4 rounded-lg border-2 cursor-pointer transition-all #{if @selected, do: "border-blue-500 bg-blue-50 bg-blue-500/20", else: "border-white/5 hover:border-white/10 bg-white/[0.03]"}"}
    >
      <div class="flex items-center justify-between mb-2">
        <span class="font-semibold text-white capitalize">
          {@editor |> to_string() |> String.replace("_", " ")}
        </span>
        <.connection_badge connected={Map.get(@status, :connected)} />
      </div>
      <div class="text-sm text-gray-400">
        <div>Synced: {Map.get(@status, :patterns_synced, 0)} patterns</div>
        <div>
          Health: <span class={health_text_color(Map.get(@status, :health))}>{Map.get(@status, :health, "unknown")}</span>
        </div>
      </div>
    </div>
    """
  end

  # Component: Connection Badge
  defp connection_badge(assigns) do
    ~H"""
    <%= if @connected do %>
      <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-green-500/10 text-green-300">
        <span class="w-1.5 h-1.5 mr-1 rounded-full bg-green-500 animate-pulse"></span> Connected
      </span>
    <% else %>
      <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-white/5 text-gray-300">
        <span class="w-1.5 h-1.5 mr-1 rounded-full bg-gray-500"></span> Disconnected
      </span>
    <% end %>
    """
  end

  # Component: Pattern Card
  defp pattern_card(assigns) do
    ~H"""
    <div class="p-3 rounded-lg bg-purple-50 bg-purple-500/20 border border-purple-500/20">
      <div class="flex items-center justify-between">
        <span class="font-medium text-purple-800 text-purple-300 capitalize">
          {Map.get(@pattern, :type) |> to_string() |> String.replace("_", " ")}
        </span>
        <span class="text-xs text-purple-400">
          {format_confidence(Map.get(@pattern, :confidence))}
        </span>
      </div>
      <%= if Map.get(@pattern, :description) do %>
        <p class="text-sm text-purple-300 mt-1">
          {Map.get(@pattern, :description)}
        </p>
      <% end %>
    </div>
    """
  end

  # Component: Propagation Entry
  defp propagation_entry(assigns) do
    ~H"""
    <div class="p-2 rounded bg-white/[0.03] flex items-center justify-between">
      <div class="flex items-center gap-2">
        <span class="text-xs text-gray-400">
          {format_time(Map.get(@entry, :timestamp, Map.get(@entry, "timestamp")))}
        </span>
        <span class="font-medium text-white capitalize">
          {Map.get(@entry, :pattern_type, Map.get(@entry, "pattern_type")) |> to_string() |> String.replace("_", " ")}
        </span>
      </div>
      <span class={"text-xs px-2 py-0.5 rounded #{propagation_result_class(@entry)}"}>
        {propagation_result_label(@entry)}
      </span>
    </div>
    """
  end

  # Component: Editor Detail
  defp editor_detail(assigns) do
    ~H"""
    <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
      <div>
        <h3 class="text-sm font-medium text-gray-400 mb-2">Configuration</h3>
        <dl class="space-y-1">
          <div class="flex justify-between">
            <dt class="text-sm text-gray-300">Enabled</dt>
            <dd class="text-sm font-medium text-white">{Map.get(@status, :enabled) |> to_string()}</dd>
          </div>
          <div class="flex justify-between">
            <dt class="text-sm text-gray-300">Connected</dt>
            <dd class="text-sm font-medium text-white">{Map.get(@status, :connected) |> to_string()}</dd>
          </div>
          <div class="flex justify-between">
            <dt class="text-sm text-gray-300">Health</dt>
            <dd class={"text-sm font-medium #{health_text_color(Map.get(@status, :health))}"}>
              {Map.get(@status, :health, "unknown")}
            </dd>
          </div>
        </dl>
      </div>
      <div>
        <h3 class="text-sm font-medium text-gray-400 mb-2">Statistics</h3>
        <dl class="space-y-1">
          <div class="flex justify-between">
            <dt class="text-sm text-gray-300">Patterns Synced</dt>
            <dd class="text-sm font-medium text-white">{Map.get(@status, :patterns_synced, 0)}</dd>
          </div>
          <div class="flex justify-between">
            <dt class="text-sm text-gray-300">Error Count</dt>
            <dd class="text-sm font-medium text-white">{Map.get(@status, :error_count, 0)}</dd>
          </div>
          <div class="flex justify-between">
            <dt class="text-sm text-gray-300">Last Sync</dt>
            <dd class="text-sm font-medium text-white">
              {format_time(Map.get(@status, :last_sync))}
            </dd>
          </div>
        </dl>
      </div>
    </div>
    """
  end

  # Component: Card Icon
  defp card_icon(assigns) do
    ~H"""
    <div class={"p-2 rounded-lg bg-#{@color}-100 bg-#{@color}-900"}>
      <%= case @icon do %>
        <% "server" -> %>
          <svg
            class={"w-5 h-5 text-#{@color}-600 text-#{@color}-400"}
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M5 12h14M5 12a2 2 0 01-2-2V6a2 2 0 012-2h14a2 2 0 012 2v4a2 2 0 01-2 2M5 12a2 2 0 00-2 2v4a2 2 0 002 2h14a2 2 0 002-2v-4a2 2 0 00-2-2m-2-4h.01M17 16h.01"
            />
          </svg>
        <% "clock" -> %>
          <svg
            class={"w-5 h-5 text-#{@color}-600 text-#{@color}-400"}
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
            />
          </svg>
        <% "queue" -> %>
          <svg
            class={"w-5 h-5 text-#{@color}-600 text-#{@color}-400"}
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 6h16M4 10h16M4 14h16M4 18h16" />
          </svg>
        <% "sparkles" -> %>
          <svg
            class={"w-5 h-5 text-#{@color}-600 text-#{@color}-400"}
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M5 3v4M3 5h4M6 17v4m-2-2h4m5-16l2.286 6.857L21 12l-5.714 2.143L13 21l-2.286-6.857L5 12l5.714-2.143L13 3z"
            />
          </svg>
        <% _ -> %>
          <svg
            class={"w-5 h-5 text-#{@color}-600 text-#{@color}-400"}
            fill="none"
            stroke="currentColor"
            viewBox="0 0 24 24"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
            />
          </svg>
      <% end %>
    </div>
    """
  end

  # Helper functions

  # Safe get_in that handles :offline atom and nil
  defp get_in_safe(:offline, _keys), do: nil
  defp get_in_safe(nil, _keys), do: nil
  defp get_in_safe(data, keys) when is_map(data), do: get_in(data, keys)
  defp get_in_safe(_data, _keys), do: nil

  defp get_overall_health(nil), do: :unknown
  defp get_overall_health(health), do: Map.get(health, :overall, :unknown)

  defp get_editors(nil), do: []
  defp get_editors(:offline), do: []
  defp get_editors(status) when is_map(status), do: Map.get(status, :editors) || []
  defp get_editors(_), do: []

  defp health_text_color(:healthy), do: "text-green-400"
  defp health_text_color(:degraded), do: "text-yellow-400"
  defp health_text_color(:unhealthy), do: "text-red-400"
  defp health_text_color(:disabled), do: "text-gray-400"
  defp health_text_color(:disconnected), do: "text-gray-400"
  defp health_text_color(_), do: "text-gray-300"

  defp propagation_result_class(entry) do
    results = Map.get(entry, :results) || []
    total = Enum.count(results)
    failed = Enum.count(results, fn {_, r} -> r != :ok end)

    cond do
      failed == 0 -> "bg-green-500/10 text-green-300"
      failed == total -> "bg-red-500/10 text-red-300"
      true -> "bg-yellow-500/10 text-yellow-300"
    end
  end

  defp propagation_result_label(entry) do
    results = Map.get(entry, :results) || []
    successful = Enum.count(results, fn {_, r} -> r == :ok end)
    total = Enum.count(results)

    "#{successful}/#{total}"
  end

  defp safe_round(value) when is_number(value), do: round(value)
  defp safe_round(_), do: 0

  defp format_confidence(nil), do: "N/A"
  defp format_confidence(conf) when is_number(conf), do: "#{round(conf * 100)}%"
  defp format_confidence(_), do: "N/A"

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

  defp format_uptime(_), do: "0s"

  defp format_time(nil), do: "Never"

  defp format_time(%DateTime{} = dt) do
    Calendar.strftime(dt, "%H:%M:%S")
  end

  defp format_time(iso8601) when is_binary(iso8601) do
    case DateTime.from_iso8601(iso8601) do
      {:ok, dt, _} -> Calendar.strftime(dt, "%H:%M:%S")
      _ -> iso8601
    end
  end

  defp format_time(_), do: "Unknown"
end
