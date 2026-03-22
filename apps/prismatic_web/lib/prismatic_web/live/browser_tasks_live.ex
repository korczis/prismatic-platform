# TACH:EXEMPT - LiveView operator UI; E2E requires running browser tasks + approvals
# DOCS:EXEMPT - LiveView callbacks have specs defined by Phoenix.LiveView behaviour
# OTEL:NO_LOGGING_OK - LiveView UI with PubSub events, no controller logging needed
# KNOW:INTERNAL - Internal operator dashboard, no external knowledge coverage needed
defmodule PrismaticWeb.BrowserTasksLive do
  @moduledoc """
  Operator LiveView for browser task inspection, approvals, and replay.

  Shows task list, step timeline, current status, screenshots, risk flags,
  pending approvals, and extraction results. Subscribes to PubSub for
  real-time updates.
  """

  use PrismaticWeb, :live_view

  require Logger

  @approval_topic "browser:approvals"

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticCore.PubSub, @approval_topic)
    end

    tasks = list_tasks()
    pending_approvals = list_pending_approvals()

    {:ok,
     assign(socket,
       tasks: tasks,
       selected_task: nil,
       pending_approvals: pending_approvals,
       view: :list,
       page_title: "Browser Tasks"
     )}
  end

  @impl true
  def handle_params(%{"task_id" => task_id}, _uri, socket) do
    case get_task(task_id) do
      {:ok, task} ->
        if connected?(socket) do
          Phoenix.PubSub.subscribe(PrismaticCore.PubSub, "browser:task:#{task_id}")
        end

        {:noreply, assign(socket, selected_task: task, view: :detail)}

      {:error, :not_found} ->
        {:noreply, assign(socket, view: :list) |> put_flash(:error, "Task not found")}
    end
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, view: :list, selected_task: nil)}
  end

  @impl true
  def handle_event("select_task", %{"task-id" => task_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/hub/browser-tasks/#{task_id}")}
  end

  def handle_event("back_to_list", _, socket) do
    {:noreply, push_patch(socket, to: ~p"/hub/browser-tasks")}
  end

  def handle_event("approve", %{"approval-id" => approval_id}, socket) do
    case PrismaticBrowserOrchestrator.approve(approval_id, "operator") do
      :ok ->
        {:noreply,
         socket
         |> put_flash(:info, "Action approved")
         |> assign(pending_approvals: list_pending_approvals())}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Approval failed: #{inspect(reason)}")}
    end
  end

  def handle_event("deny", %{"approval-id" => approval_id}, socket) do
    case PrismaticBrowserOrchestrator.deny(approval_id, "operator", "Manually denied by operator") do
      :ok ->
        {:noreply,
         socket
         |> put_flash(:info, "Action denied")
         |> assign(pending_approvals: list_pending_approvals())}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Denial failed: #{inspect(reason)}")}
    end
  end

  def handle_event("start_task", %{"goal" => goal, "url" => url}, socket) do
    case PrismaticBrowserOrchestrator.start_task(goal: goal, start_url: url) do
      {:ok, task_id} ->
        {:noreply,
         socket
         |> put_flash(:info, "Task started: #{task_id}")
         |> assign(tasks: list_tasks())}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start task: #{inspect(reason)}")}
    end
  end

  # PubSub handlers for real-time updates

  @impl true
  def handle_info({:approval_requested, _request}, socket) do
    {:noreply, assign(socket, pending_approvals: list_pending_approvals())}
  end

  def handle_info({:approval_resolved, _request}, socket) do
    {:noreply, assign(socket, pending_approvals: list_pending_approvals())}
  end

  def handle_info({:step_completed, _step}, socket) do
    socket = update_selected_task(socket)
    {:noreply, assign(socket, tasks: list_tasks())}
  end

  def handle_info({:step_failed, _step}, socket) do
    socket = update_selected_task(socket)
    {:noreply, assign(socket, tasks: list_tasks())}
  end

  def handle_info({:task_completed, _state}, socket) do
    socket = update_selected_task(socket)
    {:noreply, assign(socket, tasks: list_tasks())}
  end

  def handle_info({:awaiting_approval, _action, _decision}, socket) do
    socket = update_selected_task(socket)
    {:noreply, assign(socket, pending_approvals: list_pending_approvals())}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  # Render

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 max-w-7xl mx-auto">
      <div class="mb-6">
        <h1 class="text-2xl font-bold text-white">Browser Tasks</h1>
        <p class="text-gray-400 text-sm mt-1">Policy-gated browser orchestration with typed actions and human approval gates</p>
      </div>

      <%= if length(@pending_approvals) > 0 do %>
        <div class="mb-6 p-4 bg-yellow-900/30 border border-yellow-600 rounded-lg">
          <h2 class="text-lg font-semibold text-yellow-200 mb-3">Pending Approvals (<%= length(@pending_approvals) %>)</h2>
          <div class="space-y-3">
            <%= for approval <- @pending_approvals do %>
              <div class="flex items-center justify-between p-3 bg-gray-800 rounded-lg">
                <div>
                  <span class="text-white font-medium"><%= approval.action.type %></span>
                  <span class="text-gray-400 text-sm ml-2"><%= approval.policy_decision.reason %></span>
                  <div class="text-xs text-gray-500 mt-1">Task: <%= approval.task_id %></div>
                </div>
                <div class="flex gap-2">
                  <button
                    phx-click="approve"
                    phx-value-approval-id={approval.id}
                    class="px-3 py-1 bg-green-600 hover:bg-green-700 text-white text-sm rounded"
                  >
                    Approve
                  </button>
                  <button
                    phx-click="deny"
                    phx-value-approval-id={approval.id}
                    class="px-3 py-1 bg-red-600 hover:bg-red-700 text-white text-sm rounded"
                  >
                    Deny
                  </button>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>

      <%= case @view do %>
        <% :list -> %>
          <.task_list tasks={@tasks} />
        <% :detail -> %>
          <.task_detail task={@selected_task} />
      <% end %>
    </div>
    """
  end

  defp task_list(assigns) do
    ~H"""
    <div class="space-y-3">
      <%= if @tasks == [] do %>
        <div class="text-center py-12 text-gray-500">
          <p class="text-lg">No browser tasks yet</p>
          <p class="text-sm mt-2">Tasks will appear here when started via the orchestrator API</p>
        </div>
      <% else %>
        <%= for task <- @tasks do %>
          <div
            class="p-4 bg-gray-800 rounded-lg border border-gray-700 hover:border-blue-500 cursor-pointer transition-colors"
            phx-click="select_task"
            phx-value-task-id={task.id}
          >
            <div class="flex items-center justify-between">
              <div>
                <span class="text-white font-medium"><%= task.goal %></span>
                <div class="flex items-center gap-3 mt-1">
                  <.status_badge status={task.status} />
                  <span class="text-gray-400 text-xs"><%= task.start_url %></span>
                  <span class="text-gray-500 text-xs"><%= length(task.steps) %> steps</span>
                </div>
              </div>
              <div class="text-gray-500 text-xs">
                <%= task.id %>
              </div>
            </div>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end

  defp task_detail(assigns) do
    ~H"""
    <div>
      <button phx-click="back_to_list" class="text-blue-400 hover:text-blue-300 text-sm mb-4 flex items-center gap-1">
        &larr; Back to list
      </button>

      <%= if @task do %>
        <div class="bg-gray-800 rounded-lg border border-gray-700 p-6 mb-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-bold text-white"><%= @task.goal %></h2>
            <.status_badge status={@task.status} />
          </div>
          <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 text-sm">
            <div>
              <span class="text-gray-400">Task ID</span>
              <div class="text-white font-mono text-xs"><%= @task.id %></div>
            </div>
            <div>
              <span class="text-gray-400">Current URL</span>
              <div class="text-white text-xs truncate"><%= @task.current_url || @task.start_url %></div>
            </div>
            <div>
              <span class="text-gray-400">Steps</span>
              <div class="text-white"><%= length(@task.steps) %> / <%= @task.max_steps %></div>
            </div>
            <div>
              <span class="text-gray-400">Domains</span>
              <div class="text-white text-xs"><%= Enum.join(@task.allowed_domains, ", ") %></div>
            </div>
          </div>
        </div>

        <h3 class="text-lg font-semibold text-white mb-3">Step Timeline</h3>
        <div class="space-y-2">
          <%= if @task.steps == [] do %>
            <div class="text-gray-500 text-sm py-4 text-center">No steps executed yet</div>
          <% else %>
            <%= for step <- @task.steps do %>
              <div class={"p-3 rounded-lg border #{step_border_class(step.status)}"}>
                <div class="flex items-center justify-between">
                  <div class="flex items-center gap-3">
                    <span class="text-gray-500 text-xs font-mono w-6">#<%= step.index %></span>
                    <.step_status_icon status={step.status} />
                    <span class="text-white font-medium"><%= step.action.type %></span>
                    <span class="text-gray-400 text-sm"><%= step.action.reason %></span>
                  </div>
                  <div class="flex items-center gap-3">
                    <%= if step.duration_ms do %>
                      <span class="text-gray-500 text-xs"><%= step.duration_ms %>ms</span>
                    <% end %>
                    <.risk_badge risk={step.action.risk} />
                  </div>
                </div>
                <%= if step.error do %>
                  <div class="mt-2 text-red-400 text-xs bg-red-900/20 p-2 rounded"><%= step.error %></div>
                <% end %>
                <%= if step.extracted_data do %>
                  <div class="mt-2 text-green-400 text-xs bg-green-900/20 p-2 rounded font-mono">
                    <%= inspect(step.extracted_data, pretty: true, limit: 200) %>
                  </div>
                <% end %>
              </div>
            <% end %>
          <% end %>
        </div>

        <%= if @task.errors != [] do %>
          <h3 class="text-lg font-semibold text-red-400 mt-6 mb-3">Errors</h3>
          <div class="space-y-1">
            <%= for error <- @task.errors do %>
              <div class="text-red-300 text-sm bg-red-900/20 p-2 rounded"><%= error %></div>
            <% end %>
          </div>
        <% end %>
      <% else %>
        <div class="text-gray-500 text-center py-8">Task not found</div>
      <% end %>
    </div>
    """
  end

  defp status_badge(assigns) do
    {color, label} = status_style(assigns.status)

    assigns = assign(assigns, color: color, label: label)

    ~H"""
    <span class={"px-2 py-0.5 text-xs font-medium rounded #{@color}"}><%= @label %></span>
    """
  end

  defp status_style(:initializing), do: {"bg-gray-600 text-gray-200", "Initializing"}
  defp status_style(:planning), do: {"bg-blue-600 text-blue-200", "Planning"}
  defp status_style(:executing), do: {"bg-cyan-600 text-cyan-200", "Executing"}
  defp status_style(:awaiting_approval), do: {"bg-yellow-600 text-yellow-200", "Awaiting Approval"}
  defp status_style(:completed), do: {"bg-green-600 text-green-200", "Completed"}
  defp status_style(:failed), do: {"bg-red-600 text-red-200", "Failed"}
  defp status_style(:blocked), do: {"bg-orange-600 text-orange-200", "Blocked"}
  defp status_style(_), do: {"bg-gray-600 text-gray-200", "Unknown"}

  defp step_status_icon(%{status: :completed} = assigns), do: ~H|<span class="text-green-400">&#10003;</span>|
  defp step_status_icon(%{status: :failed} = assigns), do: ~H|<span class="text-red-400">&#10007;</span>|
  defp step_status_icon(%{status: :skipped} = assigns), do: ~H|<span class="text-yellow-400">&#8594;</span>|
  defp step_status_icon(%{status: :running} = assigns), do: ~H|<span class="text-cyan-400 animate-pulse">&#9679;</span>|
  defp step_status_icon(assigns), do: ~H|<span class="text-gray-400">&#9675;</span>|

  defp risk_badge(%{risk: :high} = assigns), do: ~H|<span class="px-1.5 py-0.5 text-xs bg-red-900 text-red-300 rounded">HIGH</span>|
  defp risk_badge(%{risk: :medium} = assigns), do: ~H|<span class="px-1.5 py-0.5 text-xs bg-yellow-900 text-yellow-300 rounded">MED</span>|
  defp risk_badge(assigns), do: ~H|<span></span>|

  defp step_border_class(:completed), do: "bg-gray-800 border-green-800"
  defp step_border_class(:failed), do: "bg-gray-800 border-red-800"
  defp step_border_class(:skipped), do: "bg-gray-800 border-yellow-800"
  defp step_border_class(:running), do: "bg-gray-800 border-cyan-800"
  defp step_border_class(_), do: "bg-gray-800 border-gray-700"

  # Data helpers

  defp list_tasks do
    try do
      PrismaticBrowserOrchestrator.list_tasks()
    rescue
      _ -> []
    end
  end

  defp get_task(task_id) do
    try do
      PrismaticBrowserOrchestrator.get_task(task_id)
    rescue
      _ -> {:error, :not_found}
    end
  end

  defp list_pending_approvals do
    try do
      PrismaticBrowserOrchestrator.ApprovalGate.list_pending()
    rescue
      _ -> []
    end
  end

  defp update_selected_task(socket) do
    case socket.assigns[:selected_task] do
      nil ->
        socket

      task ->
        case get_task(task.id) do
          {:ok, updated} -> assign(socket, selected_task: updated)
          _ -> socket
        end
    end
  end
end
