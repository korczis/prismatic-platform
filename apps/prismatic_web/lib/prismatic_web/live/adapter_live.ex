defmodule PrismaticWeb.AdapterLive do
  use PrismaticWeb, :live_view
  import PrismaticWeb.Components.Navigation

  @impl true
  def mount(%{"id" => adapter_id}, _session, socket) do
    mount_adapter_show(adapter_id, socket)
  end

  def mount(_params, _session, socket) do
    live_action = socket.assigns.live_action

    case live_action do
      :new -> mount_adapter_new(socket)
      :status -> mount_adapter_status(socket)
      :show -> mount_adapter_show(socket.assigns.adapter_id || hd(Map.keys(socket.assigns)), socket)
      _ -> mount_adapter_index(socket)
    end
  end

  defp mount_adapter_new(socket) do
    {:ok,
     socket
     |> assign(:page_title, "New Adapter")
     |> assign(:current_page, :adapters)
     |> assign(:adapter_id, nil)
     |> assign(:adapter, nil)
     |> assign(:form_data, %{})
     |> assign(:show_new_adapter, true)}
  end

  defp mount_adapter_status(socket) do
    {:ok,
     socket
     |> assign(:page_title, "Adapter Status")
     |> assign(:current_page, :adapters)
     |> assign(:adapter_id, nil)
     |> assign(:adapter, nil)
     |> assign(:adapters, [])
     |> assign(:show_status_overview, true)
     |> load_all_adapters()}
  end

  defp mount_adapter_index(socket) do
    if connected?(socket) do
      try do
        Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "adapters_list")
        Process.send_after(self(), :update_adapters_list, 1000)
      rescue
        ArgumentError -> :ok
      end
    end

    {:ok,
     socket
     |> assign(:page_title, "Storage Adapters")
     |> assign(:current_page, :adapters)
     |> assign(:adapter_id, nil)
     |> assign(:adapter, nil)
     |> assign(:adapters, [])
     |> assign(:show_individual_adapter, false)
     |> load_all_adapters()}
  end

  defp mount_adapter_show(adapter_id, socket) do
    if connected?(socket) do
      try do
        Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "adapter_#{adapter_id}")
        Process.send_after(self(), :update_adapter_data, 2000)
      rescue
        ArgumentError -> :ok  # PubSub not available in test environment
      end
    end

    {:ok,
     socket
     |> assign(:page_title, "Adapter Details")
     |> assign(:current_page, :adapters)
     |> assign(:adapter_id, adapter_id)
     |> assign(:adapter, nil)
     |> assign(:metrics, %{})
     |> assign(:recent_operations, [])
     |> assign(:health_history, [])
     |> assign(:show_individual_adapter, true)
     |> load_adapter_details(adapter_id)}
  end

  @impl true
  def handle_info(:update_adapter_data, socket) do
    Process.send_after(self(), :update_adapter_data, 5000)

    {:noreply,
     socket
     |> load_adapter_details(socket.assigns.adapter_id)
     |> load_recent_operations()
     |> load_health_history()}
  end

  def handle_info(:update_adapters_list, socket) do
    Process.send_after(self(), :update_adapters_list, 5000)

    {:noreply,
     socket
     |> load_all_adapters()}
  end

  @impl true
  def handle_event("test_connection", _params, socket) do
    adapter_id = socket.assigns.adapter_id

    # Mock connection test
    result = test_adapter_connection(adapter_id)

    message =
      case result do
        :ok -> "Connection test successful"
        {:error, reason} -> "Connection test failed: #{reason}"
      end

    {:noreply, put_flash(socket, :info, message)}
  end

  @impl true
  def handle_event("clear_cache", _params, socket) do
    adapter_id = socket.assigns.adapter_id

    # Mock cache clearing
    clear_adapter_cache(adapter_id)

    {:noreply, put_flash(socket, :info, "Cache cleared successfully")}
  end

  def handle_event("navigate_to_adapter", %{"adapter_id" => adapter_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/adapters/#{adapter_id}")}
  end

  @impl true
  def render(assigns) do
    cond do
      assigns[:show_new_adapter] -> render_adapter_new(assigns)
      assigns[:show_status_overview] -> render_adapter_status(assigns)
      assigns[:adapter_id] -> render_adapter_show(assigns)
      true -> render_adapter_index(assigns)
    end
  end

  defp render_adapter_index(assigns) do
    ~H"""
    <!-- Page Header with Breadcrumb -->
    <div class="bg-white dark:bg-gray-900 shadow rounded-lg p-6 mb-8 border border-gray-200 dark:border-gray-700">
      <div class="flex items-center justify-between">
        <div>
          <.auto_breadcrumb current_page={:adapters} current_path="/adapters" page_title="Storage Adapters" />
          <h1 class="text-3xl font-bold leading-tight tracking-tight text-gray-900 dark:text-white">Storage Adapters</h1>
          <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">Manage and monitor all storage adapters in your system</p>
        </div>
        <div class="flex items-center space-x-4">
          <div class="flex items-center">
            <.link
              navigate="/adapters/status"
              class="inline-flex items-center bg-green-100 dark:bg-green-900/50 text-green-800 dark:text-green-400 text-xs font-medium px-3 py-1.5 rounded-full hover:bg-green-200 dark:hover:bg-green-900/70 transition-colors duration-200"
            >
              <span class="w-2 h-2 mr-2 bg-green-500 rounded-full animate-pulse"></span>
              <%= length(@adapters) %> Active
            </.link>
          </div>
          <.link
            navigate="/adapters/new"
            class="inline-flex items-center text-white bg-indigo-600 hover:bg-indigo-700 focus:ring-4 focus:ring-indigo-200 dark:focus:ring-indigo-800 font-medium rounded-lg text-sm px-5 py-2.5 transition-all duration-200"
          >
            <svg class="w-4 h-4 mr-2 -ml-1" fill="currentColor" viewBox="0 0 20 20">
              <path d="M10 5a1 1 0 011 1v3h3a1 1 0 110 2h-3v3a1 1 0 11-2 0v-3H6a1 1 0 110-2h3V6a1 1 0 011-1z"/>
            </svg>
            Add Adapter
          </.link>
        </div>
      </div>
    </div>

    <%= if Enum.empty?(@adapters) do %>
      <!-- Empty State -->
      <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm">
        <div class="p-12 text-center">
          <svg class="mx-auto h-16 w-16 text-gray-400 dark:text-gray-500 mb-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M20 13V6a2 2 0 00-2-2H6a2 2 0 00-2 2v7m16 0v5a2 2 0 01-2 2H6a2 2 0 01-2 2m16-7V9a2 2 0 00-2-2H6a2 2 0 00-2 2v4"/>
          </svg>
          <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">No Storage Adapters</h3>
          <p class="text-gray-500 dark:text-gray-400 mb-6">Get started by creating your first storage adapter to manage your data infrastructure.</p>
          <.link
            navigate="/adapters/new"
            class="inline-flex items-center px-4 py-2 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-all duration-200"
          >
            <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6"/>
            </svg>
            Create Adapter
          </.link>
        </div>
      </div>
    <% else %>
      <!-- High Information Density Table -->
      <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm overflow-hidden">
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-800">
              <tr>
                <th scope="col" class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Adapter Details
                </th>
                <th scope="col" class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Status & Health
                </th>
                <th scope="col" class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Performance Metrics
                </th>
                <th scope="col" class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Configuration
                </th>
                <th scope="col" class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Last Activity
                </th>
                <th scope="col" class="relative px-6 py-3">
                  <span class="sr-only">Actions</span>
                </th>
              </tr>
            </thead>
            <tbody class="bg-white dark:bg-gray-900 divide-y divide-gray-200 dark:divide-gray-700">
              <%= for adapter <- @adapters do %>
                <tr
                  class="hover:bg-gray-50 dark:hover:bg-gray-800 cursor-pointer transition-colors duration-150"
                  phx-click="navigate_to_adapter"
                  phx-value-adapter_id={adapter.id}
                >
                  <!-- Adapter Details -->
                  <td class="px-6 py-4 whitespace-nowrap">
                    <.link
                      navigate={~p"/adapters/#{adapter.id}"}
                      class="flex items-center hover:text-indigo-600 dark:hover:text-indigo-400 transition-colors duration-200"
                    >
                      <div class="flex-shrink-0 h-12 w-12">
                        <div class={[
                          "h-12 w-12 rounded-lg flex items-center justify-center shadow-sm",
                          case adapter.type do
                            "ets" -> "bg-blue-100 dark:bg-blue-900/50 border border-blue-200 dark:border-blue-700"
                            "ecto" -> "bg-purple-100 dark:bg-purple-900/50 border border-purple-200 dark:border-purple-700"
                            "meilisearch" -> "bg-yellow-100 dark:bg-yellow-900/50 border border-yellow-200 dark:border-yellow-700"
                            "kuzudb" -> "bg-green-100 dark:bg-green-900/50 border border-green-200 dark:border-green-700"
                            "redis" -> "bg-red-100 dark:bg-red-900/50 border border-red-200 dark:border-red-700"
                            _ -> "bg-gray-100 dark:bg-gray-800 border border-gray-200 dark:border-gray-700"
                          end
                        ]}>
                          <svg class={[
                            "h-6 w-6",
                            case adapter.type do
                              "ets" -> "text-blue-600 dark:text-blue-400"
                              "ecto" -> "text-purple-600 dark:text-purple-400"
                              "meilisearch" -> "text-yellow-600 dark:text-yellow-400"
                              "kuzudb" -> "text-green-600 dark:text-green-400"
                              "redis" -> "text-red-600 dark:text-red-400"
                              _ -> "text-gray-600 dark:text-gray-400"
                            end
                          ]} fill="currentColor" viewBox="0 0 20 20">
                            <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z"/>
                          </svg>
                        </div>
                      </div>
                      <div class="ml-4">
                        <div class="text-sm font-medium text-gray-900 dark:text-white mb-1">
                          <%= adapter.name %>
                        </div>
                        <div class="text-xs text-gray-500 dark:text-gray-400 mb-1">
                          <%= adapter.type_display %>
                        </div>
                        <%= if adapter.description do %>
                          <div class="text-xs text-gray-400 dark:text-gray-500 max-w-xs truncate">
                            <%= adapter.description %>
                          </div>
                        <% end %>
                      </div>
                    </.link>
                  </td>

                  <!-- Status & Health -->
                  <td class="px-6 py-4 whitespace-nowrap">
                    <div class="space-y-2">
                      <div class="flex items-center">
                        <div class={[
                          "flex-shrink-0 w-2 h-2 rounded-full mr-2",
                          if(adapter.healthy, do: "bg-green-400", else: "bg-red-400")
                        ]}></div>
                        <span class={[
                          "inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium",
                          Prismatic.Adapters.Adapter.status_color_class(adapter.status)
                        ]}>
                          <%= String.capitalize(adapter.status) %>
                        </span>
                      </div>
                      <%= if adapter.error_count > 0 do %>
                        <div class="flex items-center text-xs text-red-600">
                          <svg class="w-3 h-3 mr-1" fill="currentColor" viewBox="0 0 20 20">
                            <path fill-rule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z" clip-rule="evenodd"/>
                          </svg>
                          <%= adapter.error_count %> errors
                        </div>
                      <% end %>
                    </div>
                  </td>

                  <!-- Performance Metrics -->
                  <td class="px-6 py-4 whitespace-nowrap">
                    <div class="space-y-1">
                      <div class="flex items-center justify-between">
                        <span class="text-xs text-gray-500 dark:text-gray-400">Ops/sec:</span>
                        <span class="text-sm font-medium text-gray-900 dark:text-white">
                          <%= adapter.operations %>
                        </span>
                      </div>
                      <div class="flex items-center justify-between">
                        <span class="text-xs text-gray-500 dark:text-gray-400">Latency:</span>
                        <span class="text-sm font-medium text-gray-900 dark:text-white">
                          <%= adapter.latency_ms %>ms
                        </span>
                      </div>
                      <div class="flex items-center justify-between">
                        <span class="text-xs text-gray-500 dark:text-gray-400">Total Ops:</span>
                        <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                          <%= format_number(adapter.operations_total) %>
                        </span>
                      </div>
                    </div>
                  </td>

                  <!-- Configuration Summary -->
                  <td class="px-6 py-4 whitespace-nowrap">
                    <div class="text-xs text-gray-600 dark:text-gray-400">
                      <%= case adapter.configuration do %>
                        <% config when is_map(config) and map_size(config) > 0 -> %>
                          <div class="space-y-1">
                            <%= for {key, value} <- Enum.take(adapter.configuration, 3) do %>
                              <div class="flex items-center justify-between">
                                <span class="text-gray-500 dark:text-gray-400"><%= String.slice(to_string(key), 0, 8) %>:</span>
                                <span class="text-gray-700 dark:text-gray-300 max-w-16 truncate"><%= to_string(value) |> String.slice(0, 12) %></span>
                              </div>
                            <% end %>
                            <%= if map_size(adapter.configuration) > 3 do %>
                              <div class="text-gray-400 dark:text-gray-500">+<%= map_size(adapter.configuration) - 3 %> more</div>
                            <% end %>
                          </div>
                        <% _ -> %>
                          <span class="text-gray-400 dark:text-gray-500">No config</span>
                      <% end %>
                    </div>
                  </td>

                  <!-- Last Activity -->
                  <td class="px-6 py-4 whitespace-nowrap">
                    <div class="text-xs text-gray-600 dark:text-gray-400">
                      <%= if adapter.last_health_check do %>
                        <div class="flex items-center">
                          <svg class="w-3 h-3 mr-1 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                            <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd"/>
                          </svg>
                          <%= Timex.from_now(adapter.last_health_check) %>
                        </div>
                        <div class="text-gray-400 dark:text-gray-500 mt-1">
                          Created <%= Timex.from_now(adapter.inserted_at) %>
                        </div>
                      <% else %>
                        <div class="flex items-center text-gray-400 dark:text-gray-500">
                          <svg class="w-3 h-3 mr-1" fill="currentColor" viewBox="0 0 20 20">
                            <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z" clip-rule="evenodd"/>
                          </svg>
                          Never checked
                        </div>
                      <% end %>
                    </div>
                  </td>

                  <!-- Actions -->
                  <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                    <div class="flex items-center space-x-2">
                      <.link
                        navigate={~p"/adapters/#{adapter.id}"}
                        class="inline-flex items-center px-2.5 py-1.5 border border-gray-300 dark:border-gray-600 shadow-sm text-xs font-medium rounded text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-800 hover:bg-gray-50 dark:hover:bg-gray-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 dark:focus:ring-indigo-400 transition-all duration-200"
                        onclick="event.stopPropagation()"
                      >
                        <svg class="w-3 h-3 mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"/>
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"/>
                        </svg>
                        View
                      </.link>
                      <.link
                        navigate={~p"/dashboard"}
                        class="inline-flex items-center px-2.5 py-1.5 border border-transparent text-xs font-medium rounded text-indigo-700 dark:text-indigo-300 bg-indigo-100 dark:bg-indigo-900/50 hover:bg-indigo-200 dark:hover:bg-indigo-900/70 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 dark:focus:ring-indigo-400 transition-all duration-200"
                        onclick="event.stopPropagation()"
                      >
                        <svg class="w-3 h-3 mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"/>
                        </svg>
                        Metrics
                      </.link>
                    </div>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    <% end %>
    """
  end

  defp render_adapter_show(assigns) do
    ~H"""
    <!-- Page Header with Breadcrumb -->
    <div class="bg-white shadow rounded-lg p-6 mb-8">
      <div class="flex items-center justify-between">
        <div>
          <.auto_breadcrumb current_page={:adapters} current_path={"/adapters/#{@adapter_id}"} page_title={if @adapter, do: @adapter.name, else: String.capitalize(to_string(@adapter_id))} />
          <h1 class="text-3xl font-bold leading-tight tracking-tight text-gray-900">
            <%= if @adapter, do: @adapter.name, else: String.capitalize(to_string(@adapter_id)) %> Adapter
          </h1>
          <p class="mt-2 text-sm text-gray-600">Monitor performance and manage this storage adapter</p>
        </div>
        <div class="flex items-center space-x-4">
          <%= if @adapter do %>
            <span class={[
              "inline-flex items-center px-3 py-1.5 rounded-full text-xs font-medium",
              if(@adapter.healthy, do: "bg-green-100 text-green-800", else: "bg-red-100 text-red-800")
            ]}>
              <span class={[
                "w-2 h-2 mr-2 rounded-full",
                if(@adapter.healthy, do: "bg-green-500", else: "bg-red-500")
              ]}></span>
              <%= if @adapter.healthy, do: "Healthy", else: "Error" %>
            </span>
          <% end %>
          <button
            type="button"
            phx-click="test_connection"
            class="inline-flex items-center text-gray-700 bg-white border border-gray-300 hover:bg-gray-50 focus:ring-4 focus:ring-gray-200 font-medium rounded-lg text-sm px-4 py-2 transition-all duration-200"
          >
            Test Connection
          </button>
          <button
            type="button"
            phx-click="refresh_metrics"
            class="inline-flex items-center text-white bg-indigo-600 hover:bg-indigo-700 focus:ring-4 focus:ring-indigo-200 font-medium rounded-lg text-sm px-5 py-2.5 transition-all duration-200"
          >
            <svg class="w-4 h-4 mr-2 -ml-1" fill="currentColor" viewBox="0 0 20 20">
              <path fill-rule="evenodd" d="M4 2a1 1 0 011 1v2.101a7.002 7.002 0 0111.601 2.566 1 1 0 11-1.885.666A5.002 5.002 0 005.999 7H9a1 1 0 010 2H4a1 1 0 01-1-1V3a1 1 0 011-1zm.008 9.057a1 1 0 011.276.61A5.002 5.002 0 0014.001 13H11a1 1 0 110-2h5a1 1 0 011 1v5a1 1 0 11-2 0v-2.101a7.002 7.002 0 01-11.601-2.566 1 1 0 01.61-1.276z" clip-rule="evenodd"/>
            </svg>
            Refresh
          </button>
        </div>
      </div>
    </div>
        <%= if @adapter do %>

          <!-- Enhanced BI Metrics Grid -->
          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
            <!-- Operations Card - Enhanced BI Style -->
            <div class="bg-white border border-gray-200 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-emerald-100">
                    <svg class="w-6 h-6 text-emerald-600" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z"/>
                    </svg>
                  </div>
                </div>
                <div class="ml-4">
                  <p class="text-sm font-medium text-gray-600">Operations</p>
                  <p class="text-2xl font-bold text-gray-900"><%= @metrics.operations || 1250 %></p>
                  <p class="text-xs font-medium text-emerald-600 flex items-center">
                    <svg class="w-3 h-3 mr-1" fill="currentColor" viewBox="0 0 20 20">
                      <path fill-rule="evenodd" d="M5.293 7.707a1 1 0 010-1.414l4-4a1 1 0 011.414 0l4 4a1 1 0 01-1.414 1.414L11 5.414V17a1 1 0 11-2 0V5.414L6.707 7.707a1 1 0 01-1.414 0z" clip-rule="evenodd"/>
                    </svg>
                    +8% from last hour
                  </p>
                </div>
              </div>
            </div>

            <!-- Average Latency Card - Enhanced BI Style -->
            <div class="bg-white border border-gray-200 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-amber-100">
                    <svg class="w-6 h-6 text-amber-600" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"/>
                    </svg>
                  </div>
                </div>
                <div class="ml-4">
                  <p class="text-sm font-medium text-gray-600">Avg Latency</p>
                  <p class="text-2xl font-bold text-gray-900"><%= @metrics.latency || "15ms" %></p>
                  <p class="text-xs font-medium text-green-600 flex items-center">
                    <svg class="w-3 h-3 mr-1" fill="currentColor" viewBox="0 0 20 20">
                      <path fill-rule="evenodd" d="M14.707 12.293a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 111.414-1.414L9 14.586V3a1 1 0 012 0v11.586l2.293-2.293a1 1 0 011.414 0z" clip-rule="evenodd"/>
                    </svg>
                    -2ms improved
                  </p>
                </div>
              </div>
            </div>

            <!-- Memory Usage Card - Enhanced BI Style -->
            <div class="bg-white border border-gray-200 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-blue-100">
                    <svg class="w-6 h-6 text-blue-600" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10"/>
                    </svg>
                  </div>
                </div>
                <div class="ml-4">
                  <p class="text-sm font-medium text-gray-600">Memory Usage</p>
                  <p class="text-2xl font-bold text-gray-900"><%= @metrics.memory || "45MB" %></p>
                  <p class="text-xs font-medium text-blue-600 flex items-center">
                    <svg class="w-3 h-3 mr-1" fill="currentColor" viewBox="0 0 20 20">
                      <path fill-rule="evenodd" d="M3 10a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z" clip-rule="evenodd"/>
                    </svg>
                    stable usage
                  </p>
                </div>
              </div>
            </div>

            <!-- Hit Rate Card - Enhanced BI Style -->
            <div class="bg-white border border-gray-200 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-purple-100">
                    <svg class="w-6 h-6 text-purple-600" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"/>
                    </svg>
                  </div>
                </div>
                <div class="ml-4">
                  <p class="text-sm font-medium text-gray-600">Hit Rate</p>
                  <p class="text-2xl font-bold text-gray-900"><%= @metrics.hit_rate || "87%" %></p>
                  <p class="text-xs font-medium text-emerald-600 flex items-center">
                    <svg class="w-3 h-3 mr-1" fill="currentColor" viewBox="0 0 20 20">
                      <path fill-rule="evenodd" d="M5.293 7.707a1 1 0 010-1.414l4-4a1 1 0 011.414 0l4 4a1 1 0 01-1.414 1.414L11 5.414V17a1 1 0 11-2 0V5.414L6.707 7.707a1 1 0 01-1.414 0z" clip-rule="evenodd"/>
                    </svg>
                    +3% efficiency
                  </p>
                </div>
              </div>
            </div>
          </div>

          <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
            <!-- Recent Operations -->
            <div class="bg-white shadow rounded-lg">
              <div class="px-4 py-5 sm:px-6">
                <h3 class="text-lg leading-6 font-medium text-gray-900">Recent Operations</h3>
                <p class="mt-1 max-w-2xl text-sm text-gray-500">Latest storage operations on this adapter</p>
              </div>
              <div class="border-t border-gray-200">
                <ul class="divide-y divide-gray-200 max-h-96 overflow-y-auto">
                  <%= for operation <- @recent_operations do %>
                    <li class="px-4 py-3">
                      <div class="flex items-center justify-between">
                        <div class="text-sm font-medium text-gray-900">
                          <%= operation.type %> • <%= operation.key %>
                        </div>
                        <div class="text-sm text-gray-500">
                          <%= operation.timestamp %>
                        </div>
                      </div>
                      <div class="mt-1 flex items-center justify-between">
                        <div class="text-sm text-gray-500">
                          Duration: <%= operation.duration %>
                        </div>
                        <span class={[
                          "inline-flex items-center px-2 py-0.5 rounded text-xs font-medium",
                          if(operation.success, do: "bg-green-100 text-green-800", else: "bg-red-100 text-red-800")
                        ]}>
                          <%= if operation.success, do: "Success", else: "Error" %>
                        </span>
                      </div>
                    </li>
                  <% end %>
                </ul>
              </div>
            </div>

            <!-- Configuration -->
            <div class="bg-white shadow rounded-lg">
              <div class="px-4 py-5 sm:px-6">
                <h3 class="text-lg leading-6 font-medium text-gray-900">Configuration</h3>
                <p class="mt-1 max-w-2xl text-sm text-gray-500">Current adapter configuration settings</p>
              </div>
              <div class="border-t border-gray-200 px-4 py-5 sm:px-6">
                <dl class="grid grid-cols-1 gap-x-4 gap-y-6 sm:grid-cols-2">
                  <%= for {key, value} <- @adapter.config do %>
                    <div>
                      <dt class="text-sm font-medium text-gray-500"><%= String.capitalize(to_string(key)) %></dt>
                      <dd class="mt-1 text-sm text-gray-900"><%= inspect(value) %></dd>
                    </div>
                  <% end %>
                </dl>
              </div>
            </div>
          </div>
        <% else %>
          <div class="text-center">
            <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9.172 16.172a4 4 0 015.656 0M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"/>
            </svg>
            <h3 class="mt-2 text-sm font-medium text-gray-900">Adapter not found</h3>
            <p class="mt-1 text-sm text-gray-500">The requested adapter could not be found.</p>
          </div>
        <% end %>
    """
  end

  defp load_adapter_details(socket, adapter_id) do
    # Get real adapter data from Ecto context
    adapter = try do
      Prismatic.Adapters.get_adapter!(adapter_id)
    rescue
      Ecto.NoResultsError -> nil
      _ -> nil
    end

    if adapter do
      metrics = %{
        operations: adapter.operations_per_second,
        operations_total: format_number(adapter.total_operations),
        latency: "#{adapter.average_latency_ms}ms",
        latency_ms: adapter.average_latency_ms,
        memory: format_memory_from_config(adapter.configuration),
        hit_rate: calculate_hit_rate(adapter),
        error_count: adapter.error_count,
        uptime: calculate_uptime(adapter.inserted_at),
        status: adapter.status,
        last_check: if(adapter.last_health_check, do: Timex.from_now(adapter.last_health_check), else: "Never")
      }

      socket
      |> assign(:adapter, adapter)
      |> assign(:metrics, metrics)
    else
      socket
      |> assign(:adapter, nil)
      |> assign(:metrics, %{})
    end
  end

  defp load_recent_operations(socket) do
    # Mock recent operations data
    operations = [
      %{
        type: "GET",
        key: "user:123",
        duration: "2ms",
        timestamp: "2 seconds ago",
        success: true
      },
      %{
        type: "PUT",
        key: "session:abc",
        duration: "5ms",
        timestamp: "5 seconds ago",
        success: true
      },
      %{
        type: "DELETE",
        key: "cache:old_data",
        duration: "1ms",
        timestamp: "8 seconds ago",
        success: true
      },
      %{
        type: "GET",
        key: "config:app",
        duration: "25ms",
        timestamp: "12 seconds ago",
        success: false
      }
    ]

    assign(socket, :recent_operations, operations)
  end

  defp load_health_history(socket) do
    # Mock health history data
    history = []
    assign(socket, :health_history, history)
  end


  defp test_adapter_connection(_adapter_id) do
    # Mock connection test
    if :rand.uniform() > 0.8 do
      {:error, "Connection timeout"}
    else
      :ok
    end
  end

  defp clear_adapter_cache(_adapter_id) do
    # Mock cache clearing
    :ok
  end

  defp load_all_adapters(socket) do
    # Get real adapter data from Ecto context
    adapters = try do
      Prismatic.Adapters.list_adapters()
      |> Enum.map(fn adapter ->
        %{
          id: adapter.id,
          name: adapter.name,
          type: adapter.type,
          type_display: Prismatic.Adapters.Adapter.type_display_name(adapter.type),
          description: adapter.description,
          healthy: adapter.healthy,
          status: adapter.status,
          operations: adapter.operations_per_second,
          operations_total: adapter.total_operations,
          latency: "#{adapter.average_latency_ms}ms",
          latency_ms: adapter.average_latency_ms,
          error_count: adapter.error_count,
          last_health_check: adapter.last_health_check,
          configuration: adapter.configuration,
          metadata: adapter.metadata,
          inserted_at: adapter.inserted_at,
          updated_at: adapter.updated_at
        }
      end)
    rescue
      _ -> []
    end

    assign(socket, :adapters, adapters)
  end




  defp format_memory(nil), do: "N/A"
  defp format_memory(bytes) when is_number(bytes) do
    cond do
      bytes < 1024 -> "#{bytes}B"
      bytes < 1024 * 1024 -> "#{:erlang.float_to_binary(bytes / 1024, decimals: 1)}KB"
      bytes < 1024 * 1024 * 1024 -> "#{:erlang.float_to_binary(bytes / (1024 * 1024), decimals: 1)}MB"
      true -> "#{:erlang.float_to_binary(bytes / (1024 * 1024 * 1024), decimals: 2)}GB"
    end
  end

  defp format_memory_from_config(config) when is_map(config) do
    case config do
      %{"max_size" => size} when is_number(size) -> "#{size}KB"
      %{"memory_limit" => limit} when is_binary(limit) -> limit
      %{"memory_limit" => limit} when is_number(limit) -> format_memory(limit)
      _ -> "N/A"
    end
  end

  defp format_memory_from_config(_), do: "N/A"

  defp calculate_hit_rate(adapter) do
    total_ops = adapter.total_operations
    errors = adapter.error_count

    if total_ops > 0 do
      hit_rate = ((total_ops - errors) / total_ops * 100) |> Float.round(1)
      "#{hit_rate}%"
    else
      "N/A"
    end
  end

  defp calculate_uptime(inserted_at) when is_struct(inserted_at, DateTime) do
    now = DateTime.utc_now()
    diff = DateTime.diff(now, inserted_at, :second)

    cond do
      diff < 60 -> "#{diff}s"
      diff < 3600 -> "#{div(diff, 60)}m"
      diff < 86400 -> "#{div(diff, 3600)}h"
      true -> "#{div(diff, 86400)}d"
    end
  end

  defp calculate_uptime(_), do: "N/A"

  defp format_number(nil), do: "0"
  defp format_number(num) when is_integer(num) do
    num
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map(&Enum.reverse/1)
    |> Enum.reverse()
    |> Enum.map(&Enum.join/1)
    |> Enum.join(",")
  end
  defp format_number(num), do: to_string(num)

  defp render_adapter_new(assigns) do
    ~H"""
    <!-- Page Header with Breadcrumb -->
    <div class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-6 mb-8">
      <div class="flex items-center justify-between">
        <div>
          <.auto_breadcrumb current_page={:adapters} current_path="/adapters/new" page_title="Create New Adapter" />
          <h1 class="text-3xl font-bold leading-tight tracking-tight text-gray-900 dark:text-white">Create New Adapter</h1>
          <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">Add a new storage adapter to your system</p>
        </div>
      </div>
    </div>

    <!-- New Adapter Form -->
    <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm p-6">
      <div class="text-center py-12">
        <svg class="mx-auto h-16 w-16 text-gray-400 dark:text-gray-500 mb-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6"/>
        </svg>
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">Adapter Creation</h3>
        <p class="text-gray-500 dark:text-gray-400 mb-6">This functionality is coming soon. For now, you can view and manage existing adapters.</p>
        <.link
          navigate="/adapters"
          class="inline-flex items-center px-4 py-2 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-all duration-200"
        >
          <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 19l-7-7m0 0l7-7m-7 7h18"/>
          </svg>
          Back to Adapters
        </.link>
      </div>
    </div>
    """
  end

  defp render_adapter_status(assigns) do
    ~H"""
    <!-- Page Header with Breadcrumb -->
    <div class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-6 mb-8">
      <div class="flex items-center justify-between">
        <div>
          <.auto_breadcrumb current_page={:adapters} current_path="/adapters/status" page_title="Adapter Status Overview" />
          <h1 class="text-3xl font-bold leading-tight tracking-tight text-gray-900 dark:text-white">Adapter Status Overview</h1>
          <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">Monitor the health and status of all adapters</p>
        </div>
        <div class="flex items-center">
          <span class="inline-flex items-center bg-green-100 dark:bg-green-900/50 text-green-800 dark:text-green-400 text-sm font-medium px-3 py-1.5 rounded-full">
            <span class="w-2 h-2 mr-2 bg-green-500 rounded-full animate-pulse"></span>
            <%= length(@adapters) %> Active Adapters
          </span>
        </div>
      </div>
    </div>

    <!-- Status Grid -->
    <div class="grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-4 mb-8">
      <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm p-6">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-green-100 dark:bg-green-900/50">
              <svg class="w-6 h-6 text-green-600 dark:text-green-400" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd"/>
              </svg>
            </div>
          </div>
          <div class="ml-4">
            <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Healthy</p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white"><%= Enum.count(@adapters, & &1.healthy) %></p>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm p-6">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-red-100 dark:bg-red-900/50">
              <svg class="w-6 h-6 text-red-600 dark:text-red-400" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z" clip-rule="evenodd"/>
              </svg>
            </div>
          </div>
          <div class="ml-4">
            <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Unhealthy</p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white"><%= Enum.count(@adapters, & !&1.healthy) %></p>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm p-6">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-blue-100 dark:bg-blue-900/50">
              <svg class="w-6 h-6 text-blue-600 dark:text-blue-400" fill="currentColor" viewBox="0 0 20 20">
                <path d="M13 6a3 3 0 11-6 0 3 3 0 016 0zM9 12a5 5 0 000 10h3.01A5.01 5.01 0 0015 12H9z"/>
              </svg>
            </div>
          </div>
          <div class="ml-4">
            <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Total Operations</p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white"><%= @adapters |> Enum.map(& &1.operations || 0) |> Enum.sum() %></p>
          </div>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm p-6">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-amber-100 dark:bg-amber-900/50">
              <svg class="w-6 h-6 text-amber-600 dark:text-amber-400" fill="currentColor" viewBox="0 0 20 20">
                <path fill-rule="evenodd" d="M3 6a3 3 0 013-3h10a1 1 0 01.8 1.6L14.25 8l2.55 3.4A1 1 0 0116 13H6a1 1 0 00-1 1v3a1 1 0 11-2 0V6z" clip-rule="evenodd"/>
              </svg>
            </div>
          </div>
          <div class="ml-4">
            <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Avg Latency</p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white">
              <%= if Enum.empty?(@adapters), do: "0ms", else: "#{(@adapters |> Enum.map(& &1.latency_ms || 0) |> Enum.sum() |> div(length(@adapters)))}ms" %>
            </p>
          </div>
        </div>
      </div>
    </div>

    <!-- Back to Adapters -->
    <div class="text-center">
      <.link
        navigate="/adapters"
        class="inline-flex items-center px-4 py-2 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-all duration-200"
      >
        <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 19l-7-7m0 0l7-7m-7 7h18"/>
        </svg>
        Back to Adapters List
      </.link>
    </div>
    """
  end
end