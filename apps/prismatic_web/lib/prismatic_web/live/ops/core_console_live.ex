defmodule PrismaticWeb.Ops.CoreConsoleLive do
  @moduledoc """
  Core Console - Central hub for command orchestration and audit.

  Features:
  - Commands queue with filtering
  - Real-time status updates
  - Audit bundle inspection
  - Policy management
  - System health monitoring
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Ops.{CommandBroker, AuditStore}
  alias PrismaticWeb.Accounts

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "ops:commands")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "ops:system")
    end

    socket =
      socket
      |> assign(:page_title, "OPS Core Console")
      |> assign(:active_tab, "commands")
      |> assign(:commands, [])
      |> assign(:filters, %{})
      |> assign(:selected_command, nil)
      |> assign(:system_health, get_system_health())
      |> assign(:metrics, get_core_metrics())
      |> load_commands()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = Map.get(params, "tab", "commands")

    socket =
      socket
      |> assign(:active_tab, tab)
      |> maybe_load_tab_data(tab)

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_commands", %{"filters" => filters}, socket) do
    socket =
      socket
      |> assign(:filters, filters)
      |> load_commands()

    {:noreply, socket}
  end

  def handle_event("inspect_command", %{"command_id" => command_id}, socket) do
    case CommandBroker.get_command_with_audit(command_id) do
      {:ok, command_data} ->
        socket = assign(socket, :selected_command, command_data)
        {:noreply, socket}

      {:error, _} ->
        socket = put_flash(socket, :error, "Command not found")
        {:noreply, socket}
    end
  end

  def handle_event("close_inspector", _params, socket) do
    socket = assign(socket, :selected_command, nil)
    {:noreply, socket}
  end

  def handle_event("request_approval", %{"command_id" => command_id}, socket) do
    case CommandBroker.request_approval(command_id) do
      {:ok, _command} ->
        socket =
          socket
          |> put_flash(:info, "Approval requested successfully")
          |> load_commands()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to request approval: #{reason}")
        {:noreply, socket}
    end
  end

  def handle_event("dry_run", %{"command_id" => command_id}, socket) do
    # TODO: Implement dry run trigger
    socket = put_flash(socket, :info, "Dry run scheduled for command #{command_id}")
    {:noreply, socket}
  end

  def handle_event("download_bundle", %{"command_id" => command_id}, socket) do
    case AuditStore.create_audit_bundle(command_id) do
      {:ok, bundle} ->
        # TODO: Implement file download
        socket = put_flash(socket, :info, "Audit bundle generated")
        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to create bundle: #{reason}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:command_updated, command}, socket) do
    socket = load_commands(socket)
    {:noreply, socket}
  end

  def handle_info({:system_health_updated, health}, socket) do
    socket = assign(socket, :system_health, health)
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={assigns[:current_scope]}>
      <div class="min-h-screen bg-gray-50">
        <!-- Header -->
        <div class="bg-white shadow-sm border-b">
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <div class="flex justify-between items-center py-4">
              <div class="flex items-center space-x-4">
                <h1 class="text-2xl font-bold text-gray-900">OPS Core Console</h1>
                <.system_health_badge health={@system_health} />
              </div>

              <div class="flex items-center space-x-4">
                <.metrics_summary metrics={@metrics} />
                <span class="text-sm text-gray-500">v0.3.0-rc.1</span>
              </div>
            </div>
          </div>
        </div>

        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex">
            <!-- Left Navigation -->
            <nav class="w-64 bg-white rounded-lg shadow-sm p-4 mr-6">
              <ul class="space-y-2">
                <li>
                  <.nav_link active={@active_tab == "commands"} href={~p"/ops/core?tab=commands"}>
                    <.icon name="hero-queue-list" class="w-5 h-5 mr-2" />
                    Commands
                  </.nav_link>
                </li>
                <li>
                  <.nav_link active={@active_tab == "audit"} href={~p"/ops/core?tab=audit"}>
                    <.icon name="hero-document-text" class="w-5 h-5 mr-2" />
                    Audit Bundles
                  </.nav_link>
                </li>
                <li>
                  <.nav_link active={@active_tab == "policies"} href={~p"/ops/core?tab=policies"}>
                    <.icon name="hero-shield-check" class="w-5 h-5 mr-2" />
                    Policies
                  </.nav_link>
                </li>
                <li>
                  <.nav_link active={@active_tab == "rbac"} href={~p"/ops/core?tab=rbac"}>
                    <.icon name="hero-users" class="w-5 h-5 mr-2" />
                    RBAC
                  </.nav_link>
                </li>
              </ul>
            </nav>

            <!-- Main Content -->
            <div class="flex-1">
              <%= case @active_tab do %>
                <% "commands" -> %>
                  <.commands_panel
                    commands={@commands}
                    filters={@filters}
                    myself={@myself}
                  />
                <% "audit" -> %>
                  <.audit_panel />
                <% "policies" -> %>
                  <.policies_panel />
                <% "rbac" -> %>
                  <.rbac_panel />
              <% end %>
            </div>
          </div>
        </div>

        <!-- Command Inspector Slide-over -->
        <%= if @selected_command do %>
          <.command_inspector
            command_data={@selected_command}
            myself={@myself}
          />
        <% end %>
      </div>
    </Layouts.app>
    """
  end

  # Component functions

  defp system_health_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      case @health.status do
        :healthy -> "bg-green-100 text-green-800"
        :warning -> "bg-yellow-100 text-yellow-800"
        :critical -> "bg-red-100 text-red-800"
      end
    ]}>
      <%= String.capitalize(to_string(@health.status)) %>
    </span>
    """
  end

  defp metrics_summary(assigns) do
    ~H"""
    <div class="flex items-center space-x-4 text-sm text-gray-600">
      <div>
        <span class="font-medium"><%= @metrics.commands_per_hour %></span>
        <span>cmd/hr</span>
      </div>
      <div>
        <span class="font-medium"><%= @metrics.avg_approval_time %>s</span>
        <span>avg approval</span>
      </div>
      <div>
        <span class="font-medium"><%= @metrics.policy_violation_rate %>%</span>
        <span>violations</span>
      </div>
    </div>
    """
  end

  defp nav_link(assigns) do
    ~H"""
    <a
      href={@href}
      class={[
        "flex items-center px-3 py-2 rounded-md text-sm font-medium transition-colors",
        if(@active, do: "bg-blue-100 text-blue-700", else: "text-gray-600 hover:bg-gray-100")
      ]}
    >
      <%= render_slot(@inner_block) %>
    </a>
    """
  end

  defp commands_panel(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow-sm">
      <div class="p-6 border-b border-gray-200">
        <div class="flex justify-between items-center">
          <h2 class="text-lg font-medium text-gray-900">Commands Queue</h2>
          <.commands_filters filters={@filters} myself={@myself} />
        </div>
      </div>

      <div class="overflow-x-auto">
        <table class="min-w-full divide-y divide-gray-200">
          <thead class="bg-gray-50">
            <tr>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                Command
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                Status
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                Priority
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                Created
              </th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                Actions
              </th>
            </tr>
          </thead>
          <tbody class="bg-white divide-y divide-gray-200">
            <%= for command <- @commands do %>
              <tr class="hover:bg-gray-50">
                <td class="px-6 py-4 whitespace-nowrap">
                  <div>
                    <div class="text-sm font-medium text-gray-900">
                      <%= command.intent %>
                    </div>
                    <div class="text-sm text-gray-500">
                      by <%= command.created_by %>
                    </div>
                  </div>
                </td>
                <td class="px-6 py-4 whitespace-nowrap">
                  <.command_status_badge status={command.status} />
                </td>
                <td class="px-6 py-4 whitespace-nowrap">
                  <.priority_badge priority={command.priority} />
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                  <%= Calendar.strftime(command.inserted_at, "%Y-%m-%d %H:%M") %>
                </td>
                <td class="px-6 py-4 whitespace-nowrap text-sm font-medium">
                  <.command_actions command={command} myself={@myself} />
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  defp commands_filters(assigns) do
    ~H"""
    <div class="flex items-center space-x-4">
      <!-- TODO: Implement filter controls -->
      <button class="text-sm text-blue-600 hover:text-blue-500">
        Filter
      </button>
    </div>
    """
  end

  defp command_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      case @status do
        :prepared -> "bg-gray-100 text-gray-800"
        :awaiting_approval -> "bg-yellow-100 text-yellow-800"
        :approved -> "bg-blue-100 text-blue-800"
        :executing -> "bg-purple-100 text-purple-800"
        :executed -> "bg-green-100 text-green-800"
        :failed -> "bg-red-100 text-red-800"
        :replayed -> "bg-indigo-100 text-indigo-800"
      end
    ]}>
      <%= String.capitalize(to_string(@status)) %>
    </span>
    """
  end

  defp priority_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      case @priority do
        :low -> "bg-green-100 text-green-800"
        :medium -> "bg-yellow-100 text-yellow-800"
        :high -> "bg-orange-100 text-orange-800"
        :critical -> "bg-red-100 text-red-800"
      end
    ]}>
      <%= String.capitalize(to_string(@priority)) %>
    </span>
    """
  end

  defp command_actions(assigns) do
    ~H"""
    <div class="flex items-center space-x-2">
      <button
        phx-click="inspect_command"
        phx-value-command_id={@command.id}
        class="text-blue-600 hover:text-blue-500"
      >
        Inspect
      </button>

      <%= if @command.status == :prepared do %>
        <button
          phx-click="request_approval"
          phx-value-command_id={@command.id}
          class="text-green-600 hover:text-green-500"
        >
          Request Approval
        </button>
      <% end %>

      <%= if @command.dry_run do %>
        <button
          phx-click="dry_run"
          phx-value-command_id={@command.id}
          class="text-purple-600 hover:text-purple-500"
        >
          Dry Run
        </button>
      <% end %>
    </div>
    """
  end

  defp command_inspector(assigns) do
    ~H"""
    <div class="fixed inset-0 overflow-hidden z-50">
      <div class="absolute inset-0 overflow-hidden">
        <div class="absolute inset-0 bg-gray-500 bg-opacity-75" phx-click="close_inspector"></div>

        <section class="absolute inset-y-0 right-0 pl-10 max-w-full flex">
          <div class="w-screen max-w-2xl">
            <div class="h-full flex flex-col bg-white shadow-xl">
              <div class="px-4 py-6 bg-gray-50 sm:px-6">
                <div class="flex items-center justify-between">
                  <h2 class="text-lg font-medium text-gray-900">
                    Command Inspector
                  </h2>
                  <button
                    phx-click="close_inspector"
                    class="rounded-md bg-gray-50 text-gray-400 hover:text-gray-500"
                  >
                    <.icon name="hero-x-mark" class="h-6 w-6" />
                  </button>
                </div>
              </div>

              <div class="flex-1 overflow-y-auto">
                <div class="px-4 py-6 sm:px-6">
                  <!-- Command details -->
                  <div class="mb-6">
                    <h3 class="text-sm font-medium text-gray-900 mb-2">Command Details</h3>
                    <pre class="bg-gray-100 p-4 rounded-md text-sm overflow-x-auto">
<%= Jason.encode!(@command_data.command, pretty: true) %>
                    </pre>
                  </div>

                  <!-- Audit events -->
                  <div class="mb-6">
                    <h3 class="text-sm font-medium text-gray-900 mb-2">Audit Trail</h3>
                    <div class="space-y-2">
                      <%= for event <- @command_data.audit_events do %>
                        <div class="bg-gray-50 p-3 rounded-md">
                          <div class="flex justify-between items-start">
                            <span class="text-sm font-medium text-gray-900">
                              <%= event.event_type %>
                            </span>
                            <span class="text-xs text-gray-500">
                              <%= Calendar.strftime(event.inserted_at, "%Y-%m-%d %H:%M:%S") %>
                            </span>
                          </div>
                          <%= if event.metadata != %{} do %>
                            <pre class="text-xs text-gray-600 mt-1">
<%= Jason.encode!(event.metadata, pretty: true) %>
                            </pre>
                          <% end %>
                        </div>
                      <% end %>
                    </div>
                  </div>

                  <!-- Actions -->
                  <div class="flex space-x-3">
                    <button
                      phx-click="download_bundle"
                      phx-value-command_id={@command_data.command.id}
                      class="bg-blue-600 text-white px-4 py-2 rounded-md text-sm hover:bg-blue-700"
                    >
                      Download Bundle
                    </button>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </section>
      </div>
    </div>
    """
  end

  defp audit_panel(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow-sm p-6">
      <h2 class="text-lg font-medium text-gray-900 mb-4">Audit Bundles</h2>
      <p class="text-gray-500">Audit bundle management coming soon...</p>
    </div>
    """
  end

  defp policies_panel(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow-sm p-6">
      <h2 class="text-lg font-medium text-gray-900 mb-4">Policy Management</h2>
      <p class="text-gray-500">Policy management interface coming soon...</p>
    </div>
    """
  end

  defp rbac_panel(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow-sm p-6">
      <h2 class="text-lg font-medium text-gray-900 mb-4">RBAC Management</h2>
      <p class="text-gray-500">RBAC management interface coming soon...</p>
    </div>
    """
  end

  # Private functions

  defp load_commands(socket) do
    filters = socket.assigns.filters
    commands = CommandBroker.list_commands(filters)
    assign(socket, :commands, commands)
  end

  defp maybe_load_tab_data(socket, _tab) do
    # TODO: Load tab-specific data
    socket
  end

  defp get_system_health do
    # TODO: Implement actual health check
    %{
      status: :healthy,
      last_check: DateTime.utc_now(),
      services: %{
        database: :healthy,
        rve_api: :healthy,
        vault: :healthy
      }
    }
  end

  defp get_core_metrics do
    # TODO: Implement actual metrics collection
    %{
      commands_per_hour: 42,
      avg_approval_time: 120,
      policy_violation_rate: 2.1,
      replay_success_rate: 98.5
    }
  end
end
