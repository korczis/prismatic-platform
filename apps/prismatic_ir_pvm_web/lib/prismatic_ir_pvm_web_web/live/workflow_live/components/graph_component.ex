# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticIrPvmWebWeb.WorkflowLive.GraphComponent do
  @moduledoc """
  LiveComponent for rendering interactive IR/PVM workflow graphs.
  """
  use PrismaticIrPvmWebWeb, :live_component

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="workflow-graph-container">
      <div class="mb-4 flex items-center justify-between">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Workflow Graph</h3>
        <div class="flex gap-2">
          <button
            phx-click="reset_view"
            phx-target={@myself}
            class="rounded bg-gray-100 px-3 py-1 text-sm text-gray-700 hover:bg-gray-200 dark:bg-gray-700 dark:text-gray-300 dark:hover:bg-gray-600"
          >
            Reset View
          </button>
          <button
            phx-click="export_graph"
            phx-target={@myself}
            class="rounded bg-blue-600 px-3 py-1 text-sm text-white hover:bg-blue-700"
          >
            Export PNG
          </button>
        </div>
      </div>

      <div
        id={"workflow-graph-#{@id}"}
        phx-hook="WorkflowGraph"
        data-workflow={Jason.encode!(@graph_data)}
        class="min-h-[600px] rounded-lg border bg-white dark:bg-gray-800"
        phx-update="ignore"
      >
      </div>

      <%= if @selected_node do %>
        <div class="mt-4 rounded-lg border border-gray-200 bg-gray-50 p-4 dark:border-gray-700 dark:bg-gray-800">
          <h4 class="mb-2 font-semibold text-gray-900 dark:text-white">
            Node Details: {Map.get(@selected_node, "id", "unknown")}
          </h4>
          <dl class="grid grid-cols-2 gap-2 text-sm">
            <dt class="font-medium text-gray-500 dark:text-gray-400">Type:</dt>
            <dd class="text-gray-900 dark:text-white">
              {Map.get(@selected_node, "kind", "unknown")}
            </dd>

            <%= if Map.get(@selected_node, "op") do %>
              <dt class="font-medium text-gray-500 dark:text-gray-400">Operation:</dt>
              <dd class="text-gray-900 dark:text-white">{Map.get(@selected_node, "op", "")}</dd>
            <% end %>

            <%= if (inputs = Map.get(@selected_node, "inputs", [])) && inputs != [] do %>
              <dt class="font-medium text-gray-500 dark:text-gray-400">Inputs:</dt>
              <dd class="text-gray-900 dark:text-white">
                {Enum.join(inputs, ", ")}
              </dd>
            <% end %>

            <%= if (outputs = Map.get(@selected_node, "outputs", [])) && outputs != [] do %>
              <dt class="font-medium text-gray-500 dark:text-gray-400">Outputs:</dt>
              <dd class="text-gray-900 dark:text-white">
                {Enum.join(outputs, ", ")}
              </dd>
            <% end %>
          </dl>
        </div>
      <% end %>

      <div class="mt-4 rounded-lg border border-blue-200 bg-blue-50 p-4 dark:border-gray-700 dark:bg-gray-800">
        <h4 class="mb-2 font-semibold text-gray-900 dark:text-white">Legend</h4>
        <div class="grid grid-cols-3 gap-2 text-sm">
          <div class="flex items-center gap-2">
            <div class="h-4 w-4 rounded-full bg-blue-500"></div>
            <span class="text-gray-700 dark:text-gray-300">Input</span>
          </div>
          <div class="flex items-center gap-2">
            <div class="h-4 w-4 rounded-full bg-purple-500"></div>
            <span class="text-gray-700 dark:text-gray-300">Transform</span>
          </div>
          <div class="flex items-center gap-2">
            <div class="h-4 w-4 rounded-full bg-red-500"></div>
            <span class="text-gray-700 dark:text-gray-300">Side Effect</span>
          </div>
          <div class="flex items-center gap-2">
            <div class="h-4 w-4 rounded-full bg-amber-500"></div>
            <span class="text-gray-700 dark:text-gray-300">Decision</span>
          </div>
          <div class="flex items-center gap-2">
            <div class="h-4 w-4 rounded-full bg-green-500"></div>
            <span class="text-gray-700 dark:text-gray-300">Aggregate</span>
          </div>
          <div class="flex items-center gap-2">
            <div class="h-4 w-4 rounded-full bg-cyan-500"></div>
            <span class="text-gray-700 dark:text-gray-300">MCP Call</span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  @spec update(term(), term()) :: term()
  def update(assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:selected_node, fn -> nil end)
     |> assign_graph_data()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("node_clicked", %{"node_id" => node_id}, socket) do
    workflow = socket.assigns.workflow
    node = Enum.find(workflow.nodes, fn n -> n["id"] == node_id end)

    {:noreply,
     socket
     |> assign(:selected_node, node)
     |> push_event("highlight_node", %{node_id: node_id})}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("node_dragged", %{"node_id" => _node_id, "x" => _x, "y" => _y}, socket) do
    # Could store node positions in metadata for persistence
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reset_view", _params, socket) do
    {:noreply, push_event(socket, "update_graph", socket.assigns.graph_data)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_graph", _params, socket) do
    # Could implement SVG to PNG export
    {:noreply, put_flash(socket, :info, "Export feature coming soon")}
  end

  defp assign_graph_data(socket) do
    workflow = socket.assigns.workflow

    graph_data = %{
      nodes: workflow.nodes,
      edges: workflow.edges
    }

    assign(socket, :graph_data, graph_data)
  end
end
