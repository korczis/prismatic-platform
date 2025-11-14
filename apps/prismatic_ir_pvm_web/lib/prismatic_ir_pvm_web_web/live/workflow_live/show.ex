defmodule PrismaticIrPvmWebWeb.WorkflowLive.Show do
  @moduledoc """
  LiveView for displaying and executing workflows with real-time updates.

  Features:
  - Workflow visualization and details
  - Real-time execution monitoring
  - Live status updates via PubSub
  - Execution history
  """

  use PrismaticIrPvmWebWeb, :live_view

  alias PrismaticIrPvm.Stores.{CaseStore, ExecutionStore, ProgramStore}
  alias PrismaticIrPvmWebWeb.WorkflowLive.GraphComponent

  require Logger

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    tenant_id = get_tenant_id(socket)

    case CaseStore.get_case!(id, tenant_id, preload: [:pvm_programs]) do
      nil ->
        {:ok,
         socket
         |> put_flash(:error, "Workflow not found")
         |> push_navigate(to: ~p"/workflows")}

      workflow ->
        # Subscribe to execution updates
        if connected?(socket) do
          Phoenix.PubSub.subscribe(PrismaticIrPvmWeb.PubSub, "workflow:#{workflow.id}")
        end

        {:ok,
         socket
         |> assign(:page_title, "Workflow Details")
         |> assign(:workflow, workflow)
         |> assign(:executing, false)
         |> assign(:current_execution, nil)
         |> assign(:tenant_id, tenant_id)
         |> load_recent_executions()}
    end
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :show, _params) do
    socket
    |> assign(:page_title, "Workflow Details")
  end

  defp apply_action(socket, :edit, _params) do
    socket
    |> assign(:page_title, "Edit Workflow")
  end

  @impl true
  def handle_event("execute", _params, socket) do
    workflow = socket.assigns.workflow
    tenant_id = socket.assigns.tenant_id
    user_id = get_user_id(socket)

    # Get or create program
    program_id = get_or_create_program(workflow)

    # Create execution record
    execution_id = "exec-#{System.unique_integer([:positive])}"

    {:ok, execution} =
      ExecutionStore.create_execution(%{
        tenant_id: tenant_id,
        program_id: program_id,
        execution_id: execution_id,
        status: "pending",
        started_by: user_id,
        runtime_state: %{},
        metadata: %{},
        started_at: DateTime.utc_now()
      })

    # Start execution async
    Task.start(fn ->
      execute_workflow(workflow, execution, socket.assigns.tenant_id)
    end)

    {:noreply,
     socket
     |> assign(:executing, true)
     |> assign(:current_execution, execution)
     |> put_flash(:info, "Execution started")}
  end

  @impl true
  def handle_info({:execution_update, execution_id, status, runtime_state}, socket) do
    if socket.assigns.current_execution &&
         socket.assigns.current_execution.execution_id == execution_id do
      updated_execution = %{
        socket.assigns.current_execution
        | status: status,
          runtime_state: runtime_state
      }

      executing = status in ["pending", "running"]

      {:noreply,
       socket
       |> assign(:current_execution, updated_execution)
       |> assign(:executing, executing)
       |> maybe_reload_executions(executing)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:execution_completed, execution_id, final_state}, socket) do
    if socket.assigns.current_execution &&
         socket.assigns.current_execution.execution_id == execution_id do
      {:noreply,
       socket
       |> assign(:executing, false)
       |> assign(:current_execution, %{
         socket.assigns.current_execution
         | status: "completed",
           runtime_state: final_state
       })
       |> load_recent_executions()
       |> put_flash(:info, "Execution completed successfully")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:execution_failed, execution_id, error}, socket) do
    if socket.assigns.current_execution &&
         socket.assigns.current_execution.execution_id == execution_id do
      {:noreply,
       socket
       |> assign(:executing, false)
       |> assign(:current_execution, %{
         socket.assigns.current_execution
         | status: "failed",
           runtime_state: %{error: error}
       })
       |> load_recent_executions()
       |> put_flash(:error, "Execution failed: #{error}")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>
      <!-- Back button -->
      <div class="mb-4">
        <.link
          navigate={~p"/workflows"}
          class="text-sm font-medium text-blue-600 hover:text-blue-500 dark:text-blue-400"
        >
          ← Back to Workflows
        </.link>
      </div>
      
    <!-- Workflow header -->
      <div class="lg:flex lg:items-center lg:justify-between">
        <div class="min-w-0 flex-1">
          <h2 class="text-2xl font-bold leading-7 text-gray-900 dark:text-white sm:truncate sm:text-3xl sm:tracking-tight">
            {@workflow.case_id}
          </h2>
          <div class="mt-1 flex flex-col sm:mt-0 sm:flex-row sm:flex-wrap sm:space-x-6">
            <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400">
              <span class="font-medium">Version:</span>
              <span class="ml-1">v{@workflow.version}</span>
            </div>
            <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400">
              <span class="font-medium">Status:</span>
              <span class="ml-2">
                <.workflow_status_badge status={@workflow.status} />
              </span>
            </div>
            <div class="mt-2 flex items-center text-sm text-gray-500 dark:text-gray-400">
              <span class="font-medium">Created:</span>
              <span class="ml-1">{Calendar.strftime(@workflow.inserted_at, "%Y-%m-%d %H:%M")}</span>
            </div>
          </div>
        </div>
        <div class="mt-5 flex lg:ml-4 lg:mt-0 gap-3">
          <button
            phx-click="execute"
            disabled={@executing}
            class="inline-flex items-center rounded-md bg-green-600 px-3 py-2 text-sm font-semibold text-white shadow-sm hover:bg-green-500 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-green-600 disabled:opacity-50 disabled:cursor-not-allowed"
          >
            <%= if @executing do %>
              <svg
                class="animate-spin -ml-1 mr-2 h-4 w-4 text-white"
                xmlns="http://www.w3.org/2000/svg"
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
              Executing...
            <% else %>
              Execute
            <% end %>
          </button>
          <.link
            navigate={~p"/workflows/#{@workflow.id}/edit"}
            class="inline-flex items-center rounded-md bg-blue-600 px-3 py-2 text-sm font-semibold text-white shadow-sm hover:bg-blue-500 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-600"
          >
            Edit
          </.link>
        </div>
      </div>
      
    <!-- Current execution status -->
      <%= if @current_execution do %>
        <div class="mt-6">
          <.execution_status_card execution={@current_execution} />
        </div>
      <% end %>
      
    <!-- Interactive Graph Visualization -->
      <div class="mt-8">
        <.live_component
          module={GraphComponent}
          id="workflow-graph"
          workflow={@workflow}
        />
      </div>
      
    <!-- Workflow details -->
      <div class="mt-8 grid grid-cols-1 gap-6 lg:grid-cols-2">
        <!-- Description -->
        <div class="bg-white dark:bg-gray-800 shadow sm:rounded-lg">
          <div class="px-4 py-5 sm:p-6">
            <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">
              Description
            </h3>
            <div class="mt-2 text-sm text-gray-500 dark:text-gray-400">
              {@workflow.description || "No description provided"}
            </div>
          </div>
        </div>
        
    <!-- Metadata -->
        <div class="bg-white dark:bg-gray-800 shadow sm:rounded-lg">
          <div class="px-4 py-5 sm:p-6">
            <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">
              Metadata
            </h3>
            <div class="mt-2">
              <.metadata_display metadata={@workflow.metadata} />
            </div>
          </div>
        </div>
      </div>
      
    <!-- Workflow structure -->
      <div class="mt-8 bg-white dark:bg-gray-800 shadow sm:rounded-lg">
        <div class="px-4 py-5 sm:p-6">
          <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">
            Workflow Structure
          </h3>
          
    <!-- Nodes -->
          <div class="mt-6">
            <h4 class="text-base font-medium text-gray-900 dark:text-white">
              Nodes ({length(@workflow.nodes)})
            </h4>
            <div class="mt-2 grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
              <%= for node <- @workflow.nodes do %>
                <div class="relative rounded-lg border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 px-6 py-5 shadow-sm">
                  <div class="text-sm font-medium text-gray-900 dark:text-white">
                    {node["id"] || node[:id]}
                  </div>
                  <div class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                    Type: {node["type"] || node[:type] || "unknown"}
                  </div>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Edges -->
          <div class="mt-8">
            <h4 class="text-base font-medium text-gray-900 dark:text-white">
              Edges ({length(@workflow.edges)})
            </h4>
            <div class="mt-2 overflow-hidden shadow ring-1 ring-black ring-opacity-5 sm:rounded-lg">
              <table class="min-w-full divide-y divide-gray-300 dark:divide-gray-700">
                <thead class="bg-gray-50 dark:bg-gray-800">
                  <tr>
                    <th
                      scope="col"
                      class="py-3.5 pl-4 pr-3 text-left text-sm font-semibold text-gray-900 dark:text-white sm:pl-6"
                    >
                      From
                    </th>
                    <th
                      scope="col"
                      class="px-3 py-3.5 text-left text-sm font-semibold text-gray-900 dark:text-white"
                    >
                      To
                    </th>
                    <th
                      scope="col"
                      class="px-3 py-3.5 text-left text-sm font-semibold text-gray-900 dark:text-white"
                    >
                      Type
                    </th>
                  </tr>
                </thead>
                <tbody class="divide-y divide-gray-200 dark:divide-gray-700 bg-white dark:bg-gray-900">
                  <%= for edge <- @workflow.edges do %>
                    <tr>
                      <td class="whitespace-nowrap py-4 pl-4 pr-3 text-sm font-medium text-gray-900 dark:text-white sm:pl-6">
                        {edge["from"] || edge[:from]}
                      </td>
                      <td class="whitespace-nowrap px-3 py-4 text-sm text-gray-500 dark:text-gray-400">
                        {edge["to"] || edge[:to]}
                      </td>
                      <td class="whitespace-nowrap px-3 py-4 text-sm text-gray-500 dark:text-gray-400">
                        {edge["type"] || edge[:type] || "—"}
                      </td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
          </div>
          
    <!-- Outputs -->
          <div class="mt-8">
            <h4 class="text-base font-medium text-gray-900 dark:text-white">
              Outputs ({length(@workflow.outputs)})
            </h4>
            <div class="mt-2">
              <ul class="divide-y divide-gray-200 dark:divide-gray-700 rounded-md border border-gray-200 dark:border-gray-700">
                <%= for output <- @workflow.outputs do %>
                  <li class="flex items-center justify-between py-3 pl-3 pr-4 text-sm">
                    <div class="flex w-0 flex-1 items-center">
                      <span class="ml-2 w-0 flex-1 truncate text-gray-900 dark:text-white">
                        {output["name"] || output[:name] || "Unnamed output"}
                      </span>
                    </div>
                  </li>
                <% end %>
              </ul>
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

  defp metadata_display(assigns) do
    ~H"""
    <%= if @metadata == %{} or @metadata == nil do %>
      <p class="text-sm text-gray-500 dark:text-gray-400">No metadata available</p>
    <% else %>
      <dl class="space-y-2">
        <%= for {key, value} <- @metadata do %>
          <div>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">{key}</dt>
            <dd class="mt-1 text-sm text-gray-900 dark:text-white">{inspect(value)}</dd>
          </div>
        <% end %>
      </dl>
    <% end %>
    """
  end

  defp status_color("draft"), do: "bg-gray-50 text-gray-600 ring-gray-500/10"
  defp status_color("active"), do: "bg-green-50 text-green-700 ring-green-600/20"
  defp status_color("deprecated"), do: "bg-yellow-50 text-yellow-800 ring-yellow-600/20"
  defp status_color("archived"), do: "bg-red-50 text-red-700 ring-red-600/10"
  defp status_color(_), do: "bg-gray-50 text-gray-600 ring-gray-500/10"

  defp execution_status_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow sm:rounded-lg border-l-4 border-blue-500">
      <div class="px-4 py-5 sm:p-6">
        <div class="flex items-center justify-between">
          <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">
            Current Execution
          </h3>
          <.execution_status_badge status={@execution.status} />
        </div>
        <div class="mt-4 grid grid-cols-2 gap-4 text-sm">
          <div>
            <dt class="font-medium text-gray-500 dark:text-gray-400">Execution ID</dt>
            <dd class="mt-1 text-gray-900 dark:text-white">{@execution.execution_id}</dd>
          </div>
          <div>
            <dt class="font-medium text-gray-500 dark:text-gray-400">Started</dt>
            <dd class="mt-1 text-gray-900 dark:text-white">
              {Calendar.strftime(@execution.started_at, "%Y-%m-%d %H:%M:%S")}
            </dd>
          </div>
        </div>
        <%= if @execution.runtime_state && map_size(@execution.runtime_state) > 0 do %>
          <div class="mt-4">
            <dt class="font-medium text-gray-500 dark:text-gray-400">Runtime State</dt>
            <dd class="mt-1">
              <pre class="text-xs bg-gray-50 dark:bg-gray-900 p-2 rounded overflow-auto max-h-40 text-gray-900 dark:text-white"><%= Jason.encode!(@execution.runtime_state, pretty: true) %></pre>
            </dd>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp execution_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center rounded-md px-2 py-1 text-xs font-medium ring-1 ring-inset",
      execution_status_color(@status)
    ]}>
      {@status}
    </span>
    """
  end

  defp execution_status_color("pending"), do: "bg-yellow-50 text-yellow-700 ring-yellow-600/20"
  defp execution_status_color("running"), do: "bg-blue-50 text-blue-700 ring-blue-600/20"
  defp execution_status_color("completed"), do: "bg-green-50 text-green-700 ring-green-600/20"
  defp execution_status_color("failed"), do: "bg-red-50 text-red-700 ring-red-600/10"
  defp execution_status_color(_), do: "bg-gray-50 text-gray-600 ring-gray-500/10"

  defp get_tenant_id(socket) do
    socket.assigns[:tenant_id] || "default-tenant"
  end

  defp get_user_id(socket) do
    socket.assigns[:current_user_id] || "anonymous"
  end

  defp get_or_create_program(workflow) do
    case workflow.pvm_programs do
      [program | _] ->
        program.id

      [] ->
        # Create program from workflow
        program_id = "prog-#{System.unique_integer([:positive])}"

        {:ok, program} =
          ProgramStore.create_program(%{
            tenant_id: workflow.tenant_id,
            program_id: program_id,
            case_id: workflow.id,
            bytecode: compile_workflow(workflow),
            version: 1,
            metadata: %{}
          })

        program.id
    end
  end

  defp compile_workflow(workflow) do
    # Simple compilation - convert workflow to PVM bytecode
    %{
      nodes: workflow.nodes,
      edges: workflow.edges,
      outputs: workflow.outputs
    }
  end

  defp execute_workflow(workflow, execution, _tenant_id) do
    try do
      # Broadcast execution started
      Phoenix.PubSub.broadcast(
        PrismaticIrPvmWeb.PubSub,
        "workflow:#{workflow.id}",
        {:execution_update, execution.execution_id, "running", %{}}
      )

      # Simulate execution (PVM integration will be completed later)
      # For now, we'll simulate a successful execution
      # Simulate processing time
      Process.sleep(1000)

      result = %{
        status: "completed",
        outputs: workflow.outputs,
        executed_at: DateTime.utc_now()
      }

      # Update execution in store
      ExecutionStore.update_execution(execution.id, %{
        status: "completed",
        completed_at: DateTime.utc_now(),
        runtime_state: result
      })

      # Broadcast completion
      Phoenix.PubSub.broadcast(
        PrismaticIrPvmWeb.PubSub,
        "workflow:#{workflow.id}",
        {:execution_completed, execution.execution_id, result}
      )
    rescue
      error ->
        Logger.error("Execution failed: #{inspect(error)}")

        # Update execution in store
        ExecutionStore.update_execution(execution.id, %{
          status: "failed",
          completed_at: DateTime.utc_now(),
          runtime_state: %{error: Exception.message(error)}
        })

        # Broadcast failure
        Phoenix.PubSub.broadcast(
          PrismaticIrPvmWeb.PubSub,
          "workflow:#{workflow.id}",
          {:execution_failed, execution.execution_id, Exception.message(error)}
        )
    end
  end

  defp load_recent_executions(socket) do
    workflow = socket.assigns.workflow
    tenant_id = socket.assigns.tenant_id

    # Get recent executions for this workflow
    recent_executions =
      ExecutionStore.list_executions(tenant_id)
      |> Enum.filter(fn exec ->
        exec.program_id in Enum.map(workflow.pvm_programs || [], & &1.id)
      end)
      |> Enum.take(5)

    assign(socket, :recent_executions, recent_executions)
  end

  defp maybe_reload_executions(socket, false = _executing) do
    load_recent_executions(socket)
  end

  defp maybe_reload_executions(socket, true = _executing) do
    socket
  end
end
