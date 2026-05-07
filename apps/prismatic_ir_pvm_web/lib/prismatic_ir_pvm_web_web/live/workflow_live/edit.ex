# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticIrPvmWebWeb.WorkflowLive.Edit do
  @moduledoc """
  LiveView for editing IR/PVM workflow definitions.
  """
  use PrismaticIrPvmWebWeb, :live_view

  alias PrismaticIrPvm.Stores.CaseStore

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => id}, _session, socket) do
    tenant_id = socket.assigns.tenant_id
    workflow = CaseStore.get_case!(id, tenant_id)

    {:ok,
     socket
     |> assign(:page_title, "Edit Workflow")
     |> assign(:workflow, workflow)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div>
      <div class="mb-4">
        <.link
          navigate={~p"/workflows/#{@workflow.id}"}
          class="text-sm font-medium text-blue-600 hover:text-blue-500 dark:text-blue-400"
        >
          ← Back to Workflow
        </.link>
      </div>

      <h1 class="mb-8 text-2xl font-semibold leading-6 text-gray-900 dark:text-white">
        Edit Workflow: {@workflow.case_id}
      </h1>

      <div class="bg-white shadow dark:bg-gray-800 sm:rounded-lg">
        <div class="px-4 py-5 sm:p-6">
          <p class="text-sm text-gray-500 dark:text-gray-400">
            Workflow editing form coming soon.
          </p>
        </div>
      </div>
    </div>
    """
  end
end
