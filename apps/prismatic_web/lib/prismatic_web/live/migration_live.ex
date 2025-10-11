defmodule PrismaticWeb.MigrationLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Navigation

  @impl true
  def mount(%{"id" => migration_id}, _session, socket) when migration_id != nil do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "migrations")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "migration:#{migration_id}")
      Process.send_after(self(), :update_migration_details, 2000)
    end

    migration_details = get_migration_details(migration_id)

    {:ok,
     socket
     |> assign(:page_title, "Migration Details - #{migration_id}")
     |> assign(:current_page, :migrations)
     |> assign(:migration_id, migration_id)
     |> assign(:migration_details, migration_details)
     |> assign(:logs, [])
     |> assign(:view, :show)}
  end

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "migrations")
      Process.send_after(self(), :update_migrations, 3000)
    end

    {:ok,
     socket
     |> assign(:page_title, "Data Migrations")
     |> assign(:current_page, :migrations)
     |> assign(:active_migrations, [])
     |> assign(:migration_history, [])
     |> assign(:adapters, [])
     |> assign(:show_new_migration, false)
     |> assign(:new_migration, %{})
     |> assign(:view, :index)
     |> load_migrations_data()}
  end

  @impl true
  def handle_info(:update_migrations, socket) do
    Process.send_after(self(), :update_migrations, 5000)

    {:noreply, load_migrations_data(socket)}
  end

  @impl true
  def handle_info(:update_migration_details, socket) do
    Process.send_after(self(), :update_migration_details, 3000)

    migration_details = get_migration_details(socket.assigns.migration_id)
    new_logs = get_migration_logs(socket.assigns.migration_id)

    {:noreply,
     socket
     |> assign(:migration_details, migration_details)
     |> assign(:logs, new_logs)}
  end

  @impl true
  def handle_event("show_new_migration", _params, socket) do
    adapters = [
      %{id: :ets_cache, name: "ETS Cache"},
      %{id: :postgres_db, name: "PostgreSQL"},
      %{id: :meilisearch, name: "Meilisearch"},
      %{id: :redis_cache, name: "Redis"}
    ]

    {:noreply,
     socket
     |> assign(:show_new_migration, true)
     |> assign(:adapters, adapters)
     |> assign(:new_migration, %{source: nil, target: nil, filter: "", batch_size: 1000})}
  end

  @impl true
  def handle_event("hide_new_migration", _params, socket) do
    {:noreply, assign(socket, :show_new_migration, false)}
  end

  @impl true
  def handle_event("update_migration_field", %{"field" => field, "value" => value}, socket) do
    new_migration = Map.put(socket.assigns.new_migration, String.to_atom(field), value)
    {:noreply, assign(socket, :new_migration, new_migration)}
  end

  @impl true
  def handle_event("start_migration", _params, socket) do
    migration = socket.assigns.new_migration

    # Mock starting a migration
    migration_id = start_migration(migration)

    message = "Migration #{migration_id} started successfully"

    {:noreply,
     socket
     |> assign(:show_new_migration, false)
     |> put_flash(:info, message)
     |> load_migrations_data()}
  end

  @impl true
  def handle_event("cancel_migration", %{"id" => migration_id}, socket) do
    # Mock canceling a migration
    cancel_migration(migration_id)

    {:noreply,
     socket
     |> put_flash(:info, "Migration #{migration_id} has been canceled")
     |> load_migrations_data()}
  end

  @impl true
  def handle_event("rollback_migration", %{"id" => migration_id}, socket) do
    # Mock rolling back a migration
    rollback_migration(migration_id)

    {:noreply,
     socket
     |> put_flash(:info, "Migration #{migration_id} has been rolled back")
     |> load_migrations_data()}
  end

  @impl true
  def render(assigns) do
    case assigns.view do
      :show -> render_show(assigns)
      :index -> render_index(assigns)
    end
  end

  defp render_index(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:migrations}
          current_path="/migrations"
          page_title="Data Migrations"
        /> --%>
      </div>
      
    <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="md:flex md:items-center md:justify-between">
          <.page_header
            title="🔄 Data Migrations"
            subtitle="Manage data migrations between storage adapters"
          />
          <button
            type="button"
            phx-click="show_new_migration"
            class="mt-4 md:mt-0 text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:outline-none focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center inline-flex items-center dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
          >
            <svg class="w-3.5 h-3.5 me-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 4v16m8-8H4"
              />
            </svg>
            New Migration
          </button>
        </div>
      </div>
      
    <!-- 3. MAIN CONTENT -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <!-- Active Migrations -->
        <div class="bg-white shadow rounded-lg mb-8">
          <div class="px-4 py-5 sm:px-6">
            <h3 class="text-lg leading-6 font-medium text-gray-900">Active Migrations</h3>
            <p class="mt-1 max-w-2xl text-sm text-gray-500">Currently running data migrations</p>
          </div>
          <div class="border-t border-gray-200">
            <%= if Enum.empty?(@active_migrations) do %>
              <div class="text-center py-12">
                <svg
                  class="mx-auto h-12 w-12 text-gray-400"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M8 7h12m0 0l-4-4m4 4l-4 4m0 6H4m0 0l4 4m-4-4l4-4"
                  />
                </svg>
                <h3 class="mt-2 text-sm font-medium text-gray-900">No active migrations</h3>
                <p class="mt-1 text-sm text-gray-500">Start a new migration to see it here.</p>
              </div>
            <% else %>
              <ul class="divide-y divide-gray-200">
                <%= for migration <- @active_migrations do %>
                  <li class="px-4 py-4 hover:bg-gray-50 transition-colors duration-200">
                    <div class="flex items-center justify-between">
                      <.link
                        patch={~p"/migrations/#{migration.id}"}
                        class="flex items-center flex-1 cursor-pointer"
                      >
                        <div class="flex items-center">
                          <div class="h-10 w-10 flex items-center justify-center rounded-full bg-blue-100">
                            <svg
                              class="h-6 w-6 text-blue-600"
                              fill="none"
                              viewBox="0 0 24 24"
                              stroke="currentColor"
                            >
                              <path
                                stroke-linecap="round"
                                stroke-linejoin="round"
                                stroke-width="2"
                                d="M8 7h12m0 0l-4-4m4 4l-4 4m0 6H4m0 0l4 4m-4-4l4-4"
                              />
                            </svg>
                          </div>
                          <div class="ml-4">
                            <div class="text-sm font-medium text-gray-900">
                              {migration.source} → {migration.target}
                            </div>
                            <div class="text-sm text-gray-500">
                              Started {migration.started_at} • {migration.records_processed} / {migration.total_records} records
                            </div>
                          </div>
                        </div>
                        <div class="flex items-center space-x-4">
                          <div class="text-right">
                            <div class="text-sm font-medium text-gray-900">{migration.progress}%</div>
                            <div class="text-sm text-gray-500">ETA: {migration.eta}</div>
                          </div>
                          <div class="w-32">
                            <div class="bg-gray-200 rounded-full h-2">
                              <div
                                class="bg-blue-600 h-2 rounded-full"
                                style={"width: #{migration.progress}%"}
                              >
                              </div>
                            </div>
                          </div>
                        </div>
                      </.link>
                      <button
                        type="button"
                        phx-click="cancel_migration"
                        phx-value-id={migration.id}
                        class="text-red-600 hover:text-red-900 text-sm font-medium ml-4"
                      >
                        Cancel
                      </button>
                    </div>
                  </li>
                <% end %>
              </ul>
            <% end %>
          </div>
        </div>
        
    <!-- Migration History -->
        <div class="bg-white shadow rounded-lg">
          <div class="px-4 py-5 sm:px-6">
            <h3 class="text-lg leading-6 font-medium text-gray-900">Migration History</h3>
            <p class="mt-1 max-w-2xl text-sm text-gray-500">
              Past migration records and their status
            </p>
          </div>
          <div class="border-t border-gray-200">
            <ul class="divide-y divide-gray-200">
              <%= for migration <- @migration_history do %>
                <li class="px-4 py-4 hover:bg-gray-50 transition-colors duration-200">
                  <div class="flex items-center justify-between">
                    <.link
                      patch={~p"/migrations/#{migration.id}"}
                      class="flex items-center flex-1 cursor-pointer"
                    >
                      <div class="flex items-center">
                        <div class={[
                          "h-10 w-10 flex items-center justify-center rounded-full",
                          case migration.status do
                            "completed" -> "bg-green-100"
                            "failed" -> "bg-red-100"
                            "canceled" -> "bg-gray-100"
                          end
                        ]}>
                          <svg
                            class={[
                              "h-6 w-6",
                              case migration.status do
                                "completed" -> "text-green-600"
                                "failed" -> "text-red-600"
                                "canceled" -> "text-gray-600"
                              end
                            ]}
                            fill="none"
                            viewBox="0 0 24 24"
                            stroke="currentColor"
                          >
                            <%= case migration.status do %>
                              <% "completed" -> %>
                                <path
                                  stroke-linecap="round"
                                  stroke-linejoin="round"
                                  stroke-width="2"
                                  d="M5 13l4 4L19 7"
                                />
                              <% "failed" -> %>
                                <path
                                  stroke-linecap="round"
                                  stroke-linejoin="round"
                                  stroke-width="2"
                                  d="M6 18L18 6M6 6l12 12"
                                />
                              <% "canceled" -> %>
                                <path
                                  stroke-linecap="round"
                                  stroke-linejoin="round"
                                  stroke-width="2"
                                  d="M10 9v6m4-6v6m7-3a9 9 0 11-18 0 9 9 0 0118 0z"
                                />
                            <% end %>
                          </svg>
                        </div>
                        <div class="ml-4">
                          <div class="text-sm font-medium text-gray-900">
                            {migration.source} → {migration.target}
                          </div>
                          <div class="text-sm text-gray-500">
                            {migration.started_at} • {migration.records_migrated} records • Duration: {migration.duration}
                          </div>
                        </div>
                      </div>
                      <span class={[
                        "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                        case migration.status do
                          "completed" -> "bg-green-100 text-green-800"
                          "failed" -> "bg-red-100 text-red-800"
                          "canceled" -> "bg-gray-100 text-gray-800"
                        end
                      ]}>
                        {String.capitalize(migration.status)}
                      </span>
                    </.link>
                    <%= if migration.status == "completed" and migration.rollback_available do %>
                      <button
                        type="button"
                        phx-click="rollback_migration"
                        phx-value-id={migration.id}
                        class="text-indigo-600 hover:text-indigo-900 text-sm font-medium ml-4"
                      >
                        Rollback
                      </button>
                    <% end %>
                  </div>
                </li>
              <% end %>
            </ul>
          </div>
        </div>
        
    <!-- New Migration Modal -->
        <%= if @show_new_migration do %>
          <div class="fixed inset-0 bg-gray-600 bg-opacity-50 overflow-y-auto h-full w-full z-50">
            <div class="relative top-20 mx-auto p-5 border w-96 shadow-lg rounded-md bg-white">
              <div class="mt-3">
                <div class="flex items-center justify-between mb-4">
                  <h3 class="text-lg font-medium text-gray-900">New Migration</h3>
                  <button
                    type="button"
                    phx-click="hide_new_migration"
                    class="text-gray-400 hover:text-gray-600"
                  >
                    <svg class="h-6 w-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M6 18L18 6M6 6l12 12"
                      />
                    </svg>
                  </button>
                </div>

                <form phx-submit="start_migration">
                  <div class="space-y-4">
                    <div>
                      <label class="block text-sm font-medium text-gray-700">Source Adapter</label>
                      <select
                        name="source"
                        phx-change="update_migration_field"
                        phx-value-field="source"
                        class="mt-1 block w-full border-gray-300 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"
                      >
                        <option value="">Select source...</option>
                        <%= for adapter <- @adapters do %>
                          <option value={adapter.id} selected={@new_migration.source == adapter.id}>
                            {adapter.name}
                          </option>
                        <% end %>
                      </select>
                    </div>

                    <div>
                      <label class="block text-sm font-medium text-gray-700">Target Adapter</label>
                      <select
                        name="target"
                        phx-change="update_migration_field"
                        phx-value-field="target"
                        class="mt-1 block w-full border-gray-300 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"
                      >
                        <option value="">Select target...</option>
                        <%= for adapter <- @adapters do %>
                          <option value={adapter.id} selected={@new_migration.target == adapter.id}>
                            {adapter.name}
                          </option>
                        <% end %>
                      </select>
                    </div>

                    <div>
                      <label class="block text-sm font-medium text-gray-700">Filter (optional)</label>
                      <input
                        type="text"
                        name="filter"
                        phx-change="update_migration_field"
                        phx-value-field="filter"
                        value={@new_migration.filter}
                        placeholder="e.g., user:*, status:active"
                        class="mt-1 block w-full border-gray-300 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"
                      />
                    </div>

                    <div>
                      <label class="block text-sm font-medium text-gray-700">Batch Size</label>
                      <input
                        type="number"
                        name="batch_size"
                        phx-change="update_migration_field"
                        phx-value-field="batch_size"
                        value={@new_migration.batch_size}
                        min="1"
                        max="10000"
                        class="mt-1 block w-full border-gray-300 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"
                      />
                    </div>
                  </div>

                  <div class="flex justify-end space-x-3 mt-6">
                    <button
                      type="button"
                      phx-click="hide_new_migration"
                      class="px-4 py-2 border border-gray-300 rounded-md text-sm font-medium text-gray-700 bg-white hover:bg-gray-50"
                    >
                      Cancel
                    </button>
                    <button
                      type="submit"
                      disabled={!@new_migration.source || !@new_migration.target}
                      class="px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 disabled:bg-gray-300"
                    >
                      Start Migration
                    </button>
                  </div>
                </form>
              </div>
            </div>
          </div>
        <% end %>
      </div>
      <!-- Close main content -->
    </div>
    <!-- Close outer container -->
    """
  end

  defp render_show(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:migrations}
          current_path={"/migrations/#{@migration_id}"}
          page_title={"Migration #{@migration_id}"}
        /> --%>
      </div>
      
    <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="flex items-center space-x-4 mb-4">
          <.link
            patch={~p"/migrations"}
            class="text-blue-700 hover:text-blue-800 text-sm font-medium inline-flex items-center dark:text-blue-400 dark:hover:text-blue-300"
          >
            <svg class="w-4 h-4 mr-1" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M15 19l-7-7 7-7"
              />
            </svg>
            Back to Migrations
          </.link>
        </div>
        <.page_header
          title="🔄 Migration Details"
          subtitle="Real-time migration monitoring and control"
        />
      </div>
      
    <!-- 3. MAIN CONTENT -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <!-- Migration Overview -->
        <div class="bg-white shadow rounded-lg mb-8">
          <div class="px-4 py-5 sm:px-6">
            <h3 class="text-lg leading-6 font-medium text-gray-900">Migration Overview</h3>
            <p class="mt-1 max-w-2xl text-sm text-gray-500">Migration ID: {@migration_id}</p>
          </div>
          <div class="border-t border-gray-200 px-4 py-5 sm:px-6">
            <%= if @migration_details do %>
              <div class="grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-4">
                <div>
                  <dt class="text-sm font-medium text-gray-500">Source</dt>
                  <dd class="mt-1 text-sm text-gray-900">{@migration_details.source}</dd>
                </div>
                <div>
                  <dt class="text-sm font-medium text-gray-500">Target</dt>
                  <dd class="mt-1 text-sm text-gray-900">{@migration_details.target}</dd>
                </div>
                <div>
                  <dt class="text-sm font-medium text-gray-500">Status</dt>
                  <dd class="mt-1">
                    <span class={[
                      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                      case @migration_details.status do
                        "running" -> "bg-blue-100 text-blue-800"
                        "completed" -> "bg-green-100 text-green-800"
                        "failed" -> "bg-red-100 text-red-800"
                        "canceled" -> "bg-gray-100 text-gray-800"
                      end
                    ]}>
                      {String.capitalize(@migration_details.status)}
                    </span>
                  </dd>
                </div>
                <div>
                  <dt class="text-sm font-medium text-gray-500">Progress</dt>
                  <dd class="mt-1 text-sm text-gray-900">{@migration_details.progress}%</dd>
                </div>
              </div>
              
    <!-- Progress Bar -->
              <div class="mt-6">
                <div class="flex justify-between text-sm text-gray-600 mb-2">
                  <span>
                    {@migration_details.records_processed} / {@migration_details.total_records} records
                  </span>
                  <span>ETA: {@migration_details.eta}</span>
                </div>
                <div class="bg-gray-200 rounded-full h-2">
                  <div
                    class="bg-blue-600 h-2 rounded-full transition-all duration-300"
                    style={"width: #{@migration_details.progress}%"}
                  >
                  </div>
                </div>
              </div>
            <% else %>
              <p class="text-gray-500">Loading migration details...</p>
            <% end %>
          </div>
        </div>
        
    <!-- Real-time Logs -->
        <div class="bg-white shadow rounded-lg">
          <div class="px-4 py-5 sm:px-6">
            <h3 class="text-lg leading-6 font-medium text-gray-900">Real-time Logs</h3>
            <p class="mt-1 max-w-2xl text-sm text-gray-500">Live migration progress and events</p>
          </div>
          <div class="border-t border-gray-200">
            <div class="px-4 py-5 sm:px-6">
              <div class="bg-gray-900 rounded-md p-4 max-h-96 overflow-y-auto">
                <div class="font-mono text-sm text-gray-300">
                  <%= for log <- @logs do %>
                    <div class="mb-1">
                      <span class="text-gray-500">{log.timestamp}</span>
                      <span class={[
                        "ml-2",
                        case log.level do
                          "info" -> "text-blue-400"
                          "warn" -> "text-yellow-400"
                          "error" -> "text-red-400"
                          _ -> "text-gray-300"
                        end
                      ]}>
                        {log.message}
                      </span>
                    </div>
                  <% end %>
                  <%= if Enum.empty?(@logs) do %>
                    <div class="text-gray-500">No logs available yet...</div>
                  <% end %>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
      <!-- Close main content -->
    </div>
    <!-- Close outer container -->
    """
  end

  defp load_migrations_data(socket) do
    # Get real migration data from the Prismatic system
    active_migrations = get_active_migrations()
    migration_history = get_migration_history()

    socket
    |> assign(:active_migrations, active_migrations)
    |> assign(:migration_history, migration_history)
  end

  defp get_active_migrations do
    # In a real implementation, this would integrate with PrismaticStorage.Migration
    # For now, return empty list to avoid hardcoded data
    # TODO: Integrate with actual migration system
    []
  end

  defp get_migration_history do
    # In a real implementation, this would query the migration history from storage
    # For now, return empty list to avoid hardcoded data
    # TODO: Integrate with actual migration storage/logging system
    []
  end

  defp get_migration_details(migration_id) do
    # In a real implementation, this would fetch migration details from the system
    # TODO: Integrate with PrismaticStorage.Migration.get_details(migration_id)
    _ = migration_id

    %{
      id: migration_id,
      source: "Dynamic Source",
      target: "Dynamic Target",
      status: "running",
      progress: 0,
      records_processed: 0,
      total_records: 0,
      eta: "calculating..."
    }
  end

  defp get_migration_logs(migration_id) do
    # In a real implementation, this would fetch real-time logs
    # TODO: Integrate with actual logging system
    _ = migration_id

    [
      %{
        timestamp: DateTime.to_string(DateTime.utc_now()),
        level: "info",
        message: "Migration #{migration_id} initialized"
      }
    ]
  end

  defp start_migration(_migration) do
    # TODO: Integrate with PrismaticStorage.Migration.start/1
    # Generate a proper migration ID that would be returned by the real system
    "mig_#{System.system_time(:millisecond)}"
  end

  defp cancel_migration(_migration_id) do
    # TODO: Integrate with PrismaticStorage.Migration.cancel/1
    :ok
  end

  defp rollback_migration(_migration_id) do
    # TODO: Integrate with PrismaticStorage.Migration.rollback/1
    :ok
  end
end
