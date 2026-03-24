# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticIrPvmWebWeb.ExecutionLive.Show do
  @moduledoc """
  LiveView for displaying details of a single PVM execution.
  """
  use PrismaticIrPvmWebWeb, :live_view

  alias PrismaticIrPvm.Stores.ExecutionStore

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => id}, _session, socket) do
    tenant_id = socket.assigns.tenant_id
    execution = ExecutionStore.get_execution!(id, tenant_id, preload: [:program])

    {:ok,
     socket
     |> assign(:page_title, "Execution Details")
     |> assign(:execution, execution)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div>
      <!-- Back button -->
      <div class="mb-4">
        <.link
          navigate={~p"/executions"}
          class="text-sm font-medium text-blue-600 hover:text-blue-500 dark:text-blue-400"
        >
          ← Back to Executions
        </.link>
      </div>
      
    <!-- Execution header -->
      <div class="lg:flex lg:items-center lg:justify-between">
        <div class="min-w-0 flex-1">
          <h2 class="text-2xl font-bold leading-7 text-gray-900 dark:text-white sm:truncate sm:text-3xl sm:tracking-tight">
            {@execution.execution_id}
          </h2>
          <div class="mt-1 flex flex-col sm:mt-0 sm:flex-row sm:flex-wrap sm:space-x-6">
            <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400">
              <span class="font-medium">Status:</span>
              <span class="ml-2">
                <.execution_status_badge status={@execution.status} />
              </span>
            </div>
            <%= if @execution.started_at do %>
              <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400">
                <span class="font-medium">Started:</span>
                <span class="ml-1">
                  {Calendar.strftime(@execution.started_at, "%Y-%m-%d %H:%M:%S")}
                </span>
              </div>
            <% end %>
            <%= if @execution.duration_ms do %>
              <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400">
                <span class="font-medium">Duration:</span>
                <span class="ml-1">{format_duration(@execution.duration_ms)}</span>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Execution details -->
      <div class="mt-8 grid grid-cols-1 gap-6 lg:grid-cols-2">
        <!-- Runtime State -->
        <div class="bg-white dark:bg-gray-800 shadow sm:rounded-lg">
          <div class="px-4 py-5 sm:p-6">
            <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">
              Runtime State
            </h3>
            <div class="mt-2">
              <%= if @execution.runtime_state == %{} or @execution.runtime_state == nil do %>
                <p class="text-sm text-gray-500 dark:text-gray-400">No runtime state data</p>
              <% else %>
                <pre class="text-xs text-gray-900 dark:text-white overflow-x-auto"><%= Jason.encode!(@execution.runtime_state, pretty: true) %></pre>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Inputs -->
        <div class="bg-white dark:bg-gray-800 shadow sm:rounded-lg">
          <div class="px-4 py-5 sm:p-6">
            <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">
              Inputs
            </h3>
            <div class="mt-2">
              <%= if @execution.inputs == %{} or @execution.inputs == nil do %>
                <p class="text-sm text-gray-500 dark:text-gray-400">No input data</p>
              <% else %>
                <pre class="text-xs text-gray-900 dark:text-white overflow-x-auto"><%= Jason.encode!(@execution.inputs, pretty: true) %></pre>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Outputs -->
        <div class="bg-white dark:bg-gray-800 shadow sm:rounded-lg">
          <div class="px-4 py-5 sm:p-6">
            <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">
              Outputs
            </h3>
            <div class="mt-2">
              <%= if @execution.outputs == %{} or @execution.outputs == nil do %>
                <p class="text-sm text-gray-500 dark:text-gray-400">No output data</p>
              <% else %>
                <pre class="text-xs text-gray-900 dark:text-white overflow-x-auto"><%= Jason.encode!(@execution.outputs, pretty: true) %></pre>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Error (if any) -->
        <%= if @execution.error do %>
          <div class="bg-red-50 dark:bg-red-900/20 shadow sm:rounded-lg">
            <div class="px-4 py-5 sm:p-6">
              <h3 class="text-lg font-medium leading-6 text-red-900 dark:text-red-200">
                Error
              </h3>
              <div class="mt-2 text-sm text-red-700 dark:text-red-300">
                {@execution.error}
              </div>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Audit Trail -->
      <div class="mt-8 bg-white dark:bg-gray-800 shadow sm:rounded-lg">
        <div class="px-4 py-5 sm:p-6">
          <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white mb-4">
            Audit Trail
          </h3>
          <%= if @execution.audit_trail && @execution.audit_trail != [] do %>
            <div class="flow-root">
              <ul role="list" class="-mb-8">
                <%= for {event, idx} <- Enum.with_index(@execution.audit_trail) do %>
                  <li>
                    <div class="relative pb-8">
                      <%= if idx < length(@execution.audit_trail) - 1 do %>
                        <span
                          class="absolute left-4 top-4 -ml-px h-full w-0.5 bg-gray-200 dark:bg-gray-700"
                          aria-hidden="true"
                        >
                        </span>
                      <% end %>
                      <div class="relative flex space-x-3">
                        <div>
                          <span class="h-8 w-8 rounded-full bg-blue-500 flex items-center justify-center ring-8 ring-white dark:ring-gray-800">
                            <span class="text-white text-xs">{idx + 1}</span>
                          </span>
                        </div>
                        <div class="flex min-w-0 flex-1 justify-between space-x-4 pt-1.5">
                          <div>
                            <p class="text-sm text-gray-500 dark:text-gray-400">
                              {Map.get(event, "event") || Map.get(event, :event) || "Event"}
                            </p>
                            <%= if Map.get(event, "timestamp") || Map.get(event, :timestamp) do %>
                              <p class="mt-0.5 text-xs text-gray-400 dark:text-gray-500">
                                {Map.get(event, "timestamp") || Map.get(event, :timestamp)}
                              </p>
                            <% end %>
                          </div>
                        </div>
                      </div>
                    </div>
                  </li>
                <% end %>
              </ul>
            </div>
          <% else %>
            <p class="text-sm text-gray-500 dark:text-gray-400">No audit trail events</p>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp execution_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center rounded-md px-2 py-1 text-xs font-medium ring-1 ring-inset",
      status_color(@status)
    ]}>
      {@status}
    </span>
    """
  end

  defp status_color("pending"), do: "bg-gray-50 text-gray-600 ring-gray-500/10"
  defp status_color("running"), do: "bg-blue-50 text-blue-700 ring-blue-600/20"
  defp status_color("completed"), do: "bg-green-50 text-green-700 ring-green-600/20"
  defp status_color("failed"), do: "bg-red-50 text-red-700 ring-red-600/10"
  defp status_color("timeout"), do: "bg-yellow-50 text-yellow-800 ring-yellow-600/20"
  defp status_color(_), do: "bg-gray-50 text-gray-600 ring-gray-500/10"

  defp format_duration(ms) when is_integer(ms) do
    cond do
      ms < 1000 -> "#{ms}ms"
      ms < 60_000 -> "#{Float.round(ms / 1000, 2)}s"
      true -> "#{Float.round(ms / 60_000, 2)}m"
    end
  end

  defp format_duration(_), do: "—"
end
