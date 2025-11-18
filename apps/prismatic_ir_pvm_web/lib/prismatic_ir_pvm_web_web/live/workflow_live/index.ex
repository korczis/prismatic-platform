defmodule PrismaticIrPvmWebWeb.WorkflowLive.Index do
  @moduledoc """
  LiveView for listing workflows with multi-user presence tracking.

  Features:
  - Real-time workflow list updates
  - Multi-user presence tracking
  - Collaborative awareness (see who else is viewing)
  - Real-time workflow creation notifications
  """

  use PrismaticIrPvmWebWeb, :live_view

  alias PrismaticIrPvm.Stores.CaseStore
  alias PrismaticIrPvmWebWeb.Presence

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    tenant_id = get_tenant_id(socket)
    user_id = get_user_id(socket)

    if connected?(socket) do
      # Subscribe to workflow updates for this tenant
      Phoenix.PubSub.subscribe(PrismaticIrPvmWeb.PubSub, "workflows:#{tenant_id}")

      # Track user presence
      {:ok, _} =
        Presence.track(self(), "workflows:#{tenant_id}", socket.id, %{
          user_id: user_id,
          joined_at: System.system_time(:second)
        })
    end

    {:ok,
     socket
     |> assign(:page_title, "Workflows")
     |> assign(:tenant_id, tenant_id)
     |> assign(:online_users, %{})
     |> stream(:workflows, CaseStore.list_cases(tenant_id))}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Workflows")
  end

  @impl true
  def handle_info(%{event: "presence_diff", payload: _diff}, socket) do
    tenant_id = socket.assigns.tenant_id
    online_users = Presence.list("workflows:#{tenant_id}")
    {:noreply, assign(socket, :online_users, online_users)}
  end

  @impl true
  def handle_info({:workflow_created, workflow}, socket) do
    {:noreply, stream_insert(socket, :workflows, workflow, at: 0)}
  end

  @impl true
  def handle_info({:workflow_updated, workflow}, socket) do
    {:noreply, stream_insert(socket, :workflows, workflow)}
  end

  @impl true
  def handle_info({:workflow_deleted, workflow_id}, socket) do
    {:noreply, stream_delete_by_dom_id(socket, :workflows, "workflows-#{workflow_id}")}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div>
      <div class="sm:flex sm:items-center">
        <div class="sm:flex-auto">
          <h1 class="text-2xl font-semibold leading-6 text-gray-900 dark:text-white">
            IR Workflows
          </h1>
          <p class="mt-2 text-sm text-gray-700 dark:text-gray-300">
            A list of all IR workflow definitions for your tenant.
          </p>
          <%= if map_size(@online_users) > 0 do %>
            <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
              <span class="inline-flex items-center">
                <span class="h-2 w-2 rounded-full bg-green-400 animate-pulse mr-1"></span>
                {map_size(@online_users)} {if map_size(@online_users) == 1,
                  do: "user",
                  else: "users"} online
              </span>
            </p>
          <% end %>
        </div>
        <div class="mt-4 sm:ml-16 sm:mt-0 sm:flex-none">
          <.link
            navigate={~p"/workflows/new"}
            class="block rounded-md bg-blue-600 px-3 py-2 text-center text-sm font-semibold text-white shadow-sm hover:bg-blue-500 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-600"
          >
            New Workflow
          </.link>
        </div>
      </div>
      
    <!-- Workflow list -->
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
                      Case ID
                    </th>
                    <th
                      scope="col"
                      class="px-3 py-3.5 text-left text-sm font-semibold text-gray-900 dark:text-white"
                    >
                      Description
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
                      Version
                    </th>
                    <th
                      scope="col"
                      class="px-3 py-3.5 text-left text-sm font-semibold text-gray-900 dark:text-white"
                    >
                      Created
                    </th>
                    <th scope="col" class="relative py-3.5 pl-3 pr-4 sm:pr-6">
                      <span class="sr-only">Actions</span>
                    </th>
                  </tr>
                </thead>
                <tbody
                  id="workflows"
                  phx-update="stream"
                  class="divide-y divide-gray-200 dark:divide-gray-700 bg-white dark:bg-gray-900"
                >
                  <tr :for={{dom_id, workflow} <- @streams.workflows} id={dom_id}>
                    <td class="whitespace-nowrap py-4 pl-4 pr-3 text-sm font-medium text-gray-900 dark:text-white sm:pl-6">
                      {workflow.case_id}
                    </td>
                    <td class="whitespace-nowrap px-3 py-4 text-sm text-gray-500 dark:text-gray-400">
                      {workflow.description || "—"}
                    </td>
                    <td class="whitespace-nowrap px-3 py-4 text-sm text-gray-500 dark:text-gray-400">
                      <.workflow_status_badge status={workflow.status} />
                    </td>
                    <td class="whitespace-nowrap px-3 py-4 text-sm text-gray-500 dark:text-gray-400">
                      v{workflow.version}
                    </td>
                    <td class="whitespace-nowrap px-3 py-4 text-sm text-gray-500 dark:text-gray-400">
                      {Calendar.strftime(workflow.inserted_at, "%Y-%m-%d %H:%M")}
                    </td>
                    <td class="relative whitespace-nowrap py-4 pl-3 pr-4 text-right text-sm font-medium sm:pr-6">
                      <.link
                        navigate={~p"/workflows/#{workflow.id}"}
                        class="text-blue-600 hover:text-blue-900 dark:text-blue-400 dark:hover:text-blue-300"
                      >
                        View<span class="sr-only">, <%= workflow.case_id %></span>
                      </.link>
                      <.link
                        navigate={~p"/workflows/#{workflow.id}/edit"}
                        class="ml-4 text-blue-600 hover:text-blue-900 dark:text-blue-400 dark:hover:text-blue-300"
                      >
                        Edit<span class="sr-only">, <%= workflow.case_id %></span>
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

  defp workflow_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center rounded-md px-2 py-1 text-xs font-medium ring-1 ring-inset",
      status_color(@status)
    ]}>
      {@status}
    </span>
    """
  end

  defp status_color("draft"), do: "bg-gray-50 text-gray-600 ring-gray-500/10"
  defp status_color("active"), do: "bg-green-50 text-green-700 ring-green-600/20"
  defp status_color("deprecated"), do: "bg-yellow-50 text-yellow-800 ring-yellow-600/20"
  defp status_color("archived"), do: "bg-red-50 text-red-700 ring-red-600/10"
  defp status_color(_), do: "bg-gray-50 text-gray-600 ring-gray-500/10"

  # Private helpers

  defp get_tenant_id(_socket), do: Ecto.UUID.generate()
  defp get_user_id(_socket), do: Ecto.UUID.generate()
end
