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
  def mount(params, _session, socket) do
    # Determine active tab from params or URL
    action = params["live_action"] || :index
    tab = action_to_tab(action)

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
      |> assign(:active_tab, tab)
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> load_initial_data()

    {:ok, socket}
  end

  # Helper function to convert action atoms to tab strings
  defp action_to_tab(:index), do: "overview"
  defp action_to_tab(:knowledge_sources), do: "knowledge_sources"
  defp action_to_tab(:activations), do: "activations"
  defp action_to_tab(:performance), do: "performance"
  defp action_to_tab(:playground), do: "playground"
  defp action_to_tab(:tab), do: "overview"
  defp action_to_tab(atom) when is_atom(atom), do: Atom.to_string(atom)
  defp action_to_tab(string) when is_binary(string), do: string

  @impl true
  def handle_params(params, _url, socket) do
    # Support both /blackboard/:tab and /blackboard?tab=overview
    tab = params["tab"] || Map.get(params, "tab", "overview")
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    # Use direct route instead of query parameter
    {:noreply, push_patch(socket, to: ~p"/blackboard/#{tab}")}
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

  # Knowledge Sources Tab - Full Implementation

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
            phx-click={PrismaticWeb.CoreComponents.show_modal("add-ks-modal")}
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
          >
            <svg
              class="-ml-1 mr-2 h-5 w-5"
              xmlns="http://www.w3.org/2000/svg"
              viewBox="0 0 20 20"
              fill="currentColor"
            >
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
          <.stat_card
            label="Total KS"
            value={length(@knowledge_sources)}
            icon="🧩"
            color="blue"
          />
          <.stat_card
            label="Active"
            value={Enum.count(@knowledge_sources, & &1.status == :active)}
            icon="✅"
            color="green"
          />
          <.stat_card
            label="Inactive"
            value={Enum.count(@knowledge_sources, & &1.status == :inactive)}
            icon="⏸️"
            color="yellow"
          />
          <.stat_card
            label="Error"
            value={Enum.count(@knowledge_sources, & &1.status == :error)}
            icon="❌"
            color="red"
          />
        </div>
      </div>
      <!-- Knowledge Sources Table -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
          <thead class="bg-gray-50 dark:bg-gray-900">
            <tr>
              <th
                scope="col"
                class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider"
              >
                Module
              </th>
              <th
                scope="col"
                class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider"
              >
                Status
              </th>
              <th
                scope="col"
                class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider"
              >
                Priority
              </th>
              <th
                scope="col"
                class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider"
              >
                Last Updated
              </th>
              <th scope="col" class="relative px-6 py-3">
                <span class="sr-only">Actions</span>
              </th>
            </tr>
          </thead>
          <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
            <%= if Enum.empty?(@knowledge_sources) do %>
              <tr>
                <td colspan="5" class="px-6 py-4 text-center text-gray-500 dark:text-gray-400">
                  No knowledge sources registered. Click "Add Knowledge Source" to get started.
                </td>
              </tr>
            <% else %>
              <%= for ks <- @knowledge_sources do %>
                <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                  <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                    {ks.module}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <.ks_status_badge status={ks.status} />
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {ks.priority}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {format_timestamp(ks.last_updated)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                    <button
                      phx-click="unregister_ks"
                      phx-value-ks_id={ks.id}
                      class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300"
                    >
                      Remove
                    </button>
                  </td>
                </tr>
              <% end %>
            <% end %>
          </tbody>
        </table>
      </div>
      <!-- Add KS Modal -->
      <.modal id="add-ks-modal">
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
                  phx-click={PrismaticWeb.CoreComponents.hide_modal("add-ks-modal")}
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
      </.modal>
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
              <svg
                class="-ml-0.5 mr-2 h-4 w-4"
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
              >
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
          <.stat_card
            label="Total Activations"
            value={@completed_activations + @failed_activations}
            icon="⚡"
            color="blue"
          />
          <.stat_card
            label="Completed"
            value={@completed_activations}
            icon="✅"
            color="green"
          />
          <.stat_card
            label="Failed"
            value={@failed_activations}
            icon="❌"
            color="red"
          />
          <.stat_card
            label="Success Rate"
            value={
              if @completed_activations + @failed_activations > 0,
                do:
                  "#{Float.round(@completed_activations / (@completed_activations + @failed_activations) * 100, 1)}%",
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
        <div class="flow-root">
          <ul role="list" class="-mb-8">
            <%= if Enum.empty?(@recent_activations) do %>
              <li class="text-center py-8">
                <div class="flex flex-col items-center">
                  <svg
                    class="h-12 w-12 text-gray-400"
                    fill="none"
                    viewBox="0 0 24 24"
                    stroke="currentColor"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M13 10V3L4 14h7v7l9-11h-7z"
                    />
                  </svg>
                  <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
                    No activations yet. Activations will appear here in real-time.
                  </p>
                </div>
              </li>
            <% else %>
              <%= for {activation, index} <- Enum.with_index(@recent_activations) do %>
                <li>
                  <div class="relative pb-8">
                    <%= if index < length(@recent_activations) - 1 do %>
                      <span
                        class="absolute top-4 left-4 -ml-px h-full w-0.5 bg-gray-200 dark:bg-gray-700"
                        aria-hidden="true"
                      >
                      </span>
                    <% end %>
                    <div class="relative flex space-x-3">
                      <div>
                        <span class={[
                          "h-8 w-8 rounded-full flex items-center justify-center ring-8 ring-white dark:ring-gray-800",
                          case activation.status do
                            :completed ->
                              "bg-green-500"

                            :failed ->
                              "bg-red-500"

                            :active ->
                              "bg-yellow-500 animate-pulse"

                            _ ->
                              "bg-gray-400"
                          end
                        ]}>
                          <%= case activation.status do %>
                            <% :completed -> %>
                              <svg
                                class="h-5 w-5 text-white"
                                fill="currentColor"
                                viewBox="0 0 20 20"
                              >
                                <path
                                  fill-rule="evenodd"
                                  d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                                  clip-rule="evenodd"
                                />
                              </svg>
                            <% :failed -> %>
                              <svg class="h-5 w-5 text-white" fill="currentColor" viewBox="0 0 20 20">
                                <path
                                  fill-rule="evenodd"
                                  d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                                  clip-rule="evenodd"
                                />
                              </svg>
                            <% :active -> %>
                              <svg
                                class="h-5 w-5 text-white animate-spin"
                                fill="none"
                                viewBox="0 0 24 24"
                              >
                                <circle
                                  class="opacity-25"
                                  cx="12"
                                  cy="12"
                                  r="10"
                                  stroke="currentColor"
                                  stroke-width="4"
                                >
                                </circle>
                                <path
                                  class="opacity-75"
                                  fill="currentColor"
                                  d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                                >
                                </path>
                              </svg>
                            <% _ -> %>
                              <svg class="h-5 w-5 text-white" fill="currentColor" viewBox="0 0 20 20">
                                <path
                                  fill-rule="evenodd"
                                  d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"
                                  clip-rule="evenodd"
                                />
                              </svg>
                          <% end %>
                        </span>
                      </div>
                      <div class="flex-1 min-w-0">
                        <div>
                          <div class="text-sm">
                            <span class="font-medium text-gray-900 dark:text-white">
                              {activation.id}
                            </span>
                            <span class="ml-2 text-gray-500 dark:text-gray-400">
                              by KS: {activation.ks_id}
                            </span>
                          </div>
                          <p class="mt-0.5 text-sm text-gray-500 dark:text-gray-400">
                            Salience: {activation.salience} •
                            Status: {activation.status |> to_string() |> String.upcase()}
                          </p>
                        </div>
                      </div>
                      <div class="text-right text-sm whitespace-nowrap text-gray-500 dark:text-gray-400">
                        {format_timestamp(activation.timestamp || DateTime.utc_now())}
                      </div>
                    </div>
                  </div>
                </li>
              <% end %>
            <% end %>
          </ul>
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
          <div class="bg-gradient-to-br from-blue-50 to-blue-100 dark:from-blue-900 dark:to-blue-800 rounded-lg p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <svg
                  class="h-8 w-8 text-blue-600 dark:text-blue-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M13 10V3L4 14h7v7l9-11h-7z"
                  />
                </svg>
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                    Avg Execution Time
                  </dt>
                  <dd class="text-2xl font-bold text-gray-900 dark:text-white">
                    {@system_status.avg_execution_time_ms}ms
                  </dd>
                </dl>
              </div>
            </div>
          </div>
          <div class="bg-gradient-to-br from-green-50 to-green-100 dark:from-green-900 dark:to-green-800 rounded-lg p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <svg
                  class="h-8 w-8 text-green-600 dark:text-green-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                    Success Rate
                  </dt>
                  <dd class="text-2xl font-bold text-gray-900 dark:text-white">
                    {Float.round((1 - @system_status.error_rate) * 100, 1)}%
                  </dd>
                </dl>
              </div>
            </div>
          </div>
          <div class="bg-gradient-to-br from-purple-50 to-purple-100 dark:from-purple-900 dark:to-purple-800 rounded-lg p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <svg
                  class="h-8 w-8 text-purple-600 dark:text-purple-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 3v2m6-2v2M9 19v2m6-2v2M5 9H3m2 6H3m18-6h-2m2 6h-2M7 19h10a2 2 0 002-2V7a2 2 0 00-2-2H7a2 2 0 00-2 2v10a2 2 0 002 2zM9 9h6v6H9V9z"
                  />
                </svg>
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                    Memory Usage
                  </dt>
                  <dd class="text-2xl font-bold text-gray-900 dark:text-white">
                    {@system_status.memory_usage_mb |> Float.round(1)}MB
                  </dd>
                </dl>
              </div>
            </div>
          </div>
          <div class="bg-gradient-to-br from-yellow-50 to-yellow-100 dark:from-yellow-900 dark:to-yellow-800 rounded-lg p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <svg
                  class="h-8 w-8 text-yellow-600 dark:text-yellow-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
                  />
                </svg>
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                    Active Workers
                  </dt>
                  <dd class="text-2xl font-bold text-gray-900 dark:text-white">
                    {@system_status.active_workers}
                  </dd>
                </dl>
              </div>
            </div>
          </div>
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
              <label for="frame_type" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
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
              <label for="frame_level" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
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
            <label for="query_params" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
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
              <svg
                class="-ml-1 mr-2 h-5 w-5"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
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
    |> assign(:allowed_ks_modules, @allowed_ks_modules)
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

  # Additional helper components

  defp ks_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      case @status do
        :active -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
        :inactive -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
        :error -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
      end
    ]}>
      {@status |> to_string() |> String.upcase()}
    </span>
    """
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

  # Modal component
  defp modal(assigns) do
    ~H"""
    <div
      id={@id}
      class="hidden fixed inset-0 z-50 overflow-y-auto"
      aria-labelledby="modal-title"
      role="dialog"
      aria-modal="true"
    >
      <div class="flex items-end justify-center min-h-screen pt-4 px-4 pb-20 text-center sm:block sm:p-0">
        <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" aria-hidden="true">
        </div>
        <span class="hidden sm:inline-block sm:align-middle sm:h-screen" aria-hidden="true">
          &#8203;
        </span>
        <div class="inline-block align-bottom bg-white dark:bg-gray-800 rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
          {render_slot(@inner_block)}
        </div>
      </div>
    </div>
    """
  end
end
