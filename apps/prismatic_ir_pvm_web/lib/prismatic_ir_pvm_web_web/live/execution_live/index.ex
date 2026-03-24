# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticIrPvmWebWeb.ExecutionLive.Index do
  @moduledoc """
  LiveView for listing and browsing PVM executions.
  """
  use PrismaticIrPvmWebWeb, :live_view

  alias PrismaticIrPvm.Stores.ExecutionStore

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    tenant_id = socket.assigns.tenant_id

    {:ok,
     socket
     |> assign(:page_title, "Executions")
     |> assign(:tenant_id, tenant_id)
     |> stream(:executions, ExecutionStore.list_executions(tenant_id))}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div>
      <div class="sm:flex sm:items-center">
        <div class="sm:flex-auto">
          <h1 class="text-2xl font-semibold leading-6 text-gray-900 dark:text-white">
            Workflow Executions
          </h1>
          <p class="mt-2 text-sm text-gray-700 dark:text-gray-300">
            A list of all workflow execution history for your tenant.
          </p>
        </div>
      </div>
      
    <!-- Execution list -->
      <div class="mt-8 flow-root">
        <div class="-mx-4 -my-2 overflow-x-auto sm:-mx-6 lg:-mx-8">
          <div class="inline-block min-w-full py-2 align-middle sm:px-6 lg:px-8">
            <div class="overflow-hidden shadow ring-1 ring-black ring-opacity-5 sm:rounded-lg">
              <table class="min-w-full divide-y divide-gray-300 dark:divide-gray-700">
                <thead class="bg-gray-50 dark:bg-gray-800">
                  <tr>
                    <th
                      scope="col"
                      class="py-3.5 pl-4 pr-3 text-left text-sm font-semibold text-gray-900 dark:text-white sm:pl-6"
                    >
                      Execution ID
                    </th>
                    <th
                      scope="col"
                      class="px-3 py-3.5 text-left text-sm font-semibold text-gray-900 dark:text-white"
                    >
                      Status
                    </th>
                    <th
                      scope="col"
                      class="px-3 py-3.5 text-left text-sm font-semibold text-gray-900 dark:text-white"
                    >
                      Started At
                    </th>
                    <th
                      scope="col"
                      class="px-3 py-3.5 text-left text-sm font-semibold text-gray-900 dark:text-white"
                    >
                      Duration
                    </th>
                    <th scope="col" class="relative py-3.5 pl-3 pr-4 sm:pr-6">
                      <span class="sr-only">Actions</span>
                    </th>
                  </tr>
                </thead>
                <tbody
                  id="executions"
                  phx-update="stream"
                  class="divide-y divide-gray-200 dark:divide-gray-700 bg-white dark:bg-gray-900"
                >
                  <tr :for={{dom_id, execution} <- @streams.executions} id={dom_id}>
                    <td class="whitespace-nowrap py-4 pl-4 pr-3 text-sm font-medium text-gray-900 dark:text-white sm:pl-6">
                      {execution.execution_id}
                    </td>
                    <td class="whitespace-nowrap px-3 py-4 text-sm text-gray-500 dark:text-gray-400">
                      <.execution_status_badge status={execution.status} />
                    </td>
                    <td class="whitespace-nowrap px-3 py-4 text-sm text-gray-500 dark:text-gray-400">
                      <%= if execution.started_at do %>
                        {Calendar.strftime(execution.started_at, "%Y-%m-%d %H:%M:%S")}
                      <% else %>
                        —
                      <% end %>
                    </td>
                    <td class="whitespace-nowrap px-3 py-4 text-sm text-gray-500 dark:text-gray-400">
                      <%= if execution.duration_ms do %>
                        {format_duration(execution.duration_ms)}
                      <% else %>
                        —
                      <% end %>
                    </td>
                    <td class="relative whitespace-nowrap py-4 pl-3 pr-4 text-right text-sm font-medium sm:pr-6">
                      <.link
                        navigate={~p"/executions/#{execution.id}"}
                        class="text-blue-600 hover:text-blue-900 dark:text-blue-400 dark:hover:text-blue-300"
                      >
                        View<span class="sr-only">, <%= execution.execution_id %></span>
                      </.link>
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>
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
