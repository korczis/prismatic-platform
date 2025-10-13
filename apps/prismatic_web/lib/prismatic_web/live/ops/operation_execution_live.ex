defmodule PrismaticWeb.Ops.OperationExecutionLive do
  @moduledoc """
  Dedicated operation execution view with persistent results and real-time monitoring.

  Provides SEO-friendly routes for specific operations with:
  - Parameter input forms
  - Real-time execution progress
  - Persistent result storage and retrieval
  - Execution history and analytics

  ## Routes Structure

  Execute operation:
  `/ops/{category}/{operation}` - Parameter input and execution

  View persistent result:
  `/ops/{category}/{operation}/{execution_id}` - View saved execution result

  ## Examples

      # Execute reconnaissance operation
      live "/ops/white/reconnaissance"

      # View specific execution result
      live "/ops/white/reconnaissance/exec_123"

  ## Supported Operations

  ### White Ops
  - reconnaissance
  - anomaly_scanner
  - compliance_verifier
  - public_records
  - media_monitor

  ### Gray Ops
  - competitive_intel
  - social_engineering
  - osint_boundary

  ### Tactical Ops
  - rapid_intel
  - emergency_response
  - threat_assessment

  ### Strategic Ops
  - intelligence_campaign
  - competitive_landscape
  - scenario_planning

  ### Psychological Ops
  - profile_analysis
  - influence_campaign
  - behavioral_pattern

  ### Cognitive Ops
  - model_ensemble
  - decision_support
  - knowledge_synthesis

  ### Defensive Ops
  - security_scan
  - threat_mitigation
  - vulnerability_assessment

  """

  use PrismaticWeb, :live_view

  alias Prismatic.Operations.Executor
  alias Prismatic.Operations.Registry
  alias Prismatic.Operations.Storage

  @refresh_interval 1_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to execution updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "operation_executions")
    end

    {:ok,
     socket
     |> assign(:operation_category, nil)
     |> assign(:operation_id, nil)
     |> assign(:operation_spec, nil)
     |> assign(:execution_id, nil)
     |> assign(:execution, nil)
     |> assign(:form_params, %{})
     |> assign(:executing, false)
     |> assign(:progress, 0)
     |> assign(:execution_logs, [])
     |> assign(:recent_executions, [])
     |> assign(:page_title, "Operation Execution")}
  end

  @impl true
  def handle_params(%{"execution_id" => execution_id} = params, _url, socket) do
    operation_category = get_route_option(socket, :operation_category) || params["operation_category"]
    operation_id = get_route_option(socket, :operation_id) || params["operation_id"]

    execution = Storage.get_execution(execution_id)
    operation_spec = Registry.get_operation_spec(operation_category, operation_id)

    {:noreply,
     socket
     |> assign(:operation_category, operation_category)
     |> assign(:operation_id, operation_id)
     |> assign(:operation_spec, operation_spec)
     |> assign(:execution_id, execution_id)
     |> assign(:execution, execution)
     |> assign(:page_title, "#{format_operation_name(operation_id)} - Result")
     |> load_recent_executions()}
  end

  @impl true
  def handle_params(params, _url, socket) do
    operation_category = get_route_option(socket, :operation_category) || params["operation_category"]
    operation_id = get_route_option(socket, :operation_id) || params["operation_id"]

    operation_spec = Registry.get_operation_spec(operation_category, operation_id)

    # Initialize form with default values
    default_params =
      if operation_spec do
        Map.new(operation_spec.parameters, fn param ->
          {param.name, param.default}
        end)
      else
        %{}
      end

    {:noreply,
     socket
     |> assign(:operation_category, operation_category)
     |> assign(:operation_id, operation_id)
     |> assign(:operation_spec, operation_spec)
     |> assign(:execution_id, nil)
     |> assign(:execution, nil)
     |> assign(:form_params, default_params)
     |> assign(:page_title, "#{format_operation_name(operation_id)} - Execute")
     |> load_recent_executions()}
  end

  @impl true
  def handle_event("update_params", %{"params" => params}, socket) do
    {:noreply, assign(socket, :form_params, params)}
  end

  @impl true
  def handle_event("execute_operation", _params, socket) do
    if socket.assigns.operation_spec && !socket.assigns.executing do
      {:noreply, start_execution(socket)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("cancel_execution", _params, socket) do
    if socket.assigns.executing && socket.assigns.execution_id do
      Executor.cancel_execution(socket.assigns.execution_id)
      {:noreply, assign(socket, :executing, false)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("view_execution", %{"execution_id" => execution_id}, socket) do
    route = get_execution_route(socket.assigns.operation_category, socket.assigns.operation_id, execution_id)
    {:noreply, push_navigate(socket, to: route)}
  end

  @impl true
  def handle_info({:execution_progress, execution_id, progress, logs}, socket) do
    if execution_id == socket.assigns.execution_id do
      {:noreply,
       socket
       |> assign(:progress, progress)
       |> assign(:execution_logs, logs)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:execution_complete, execution_id, _result}, socket) do
    if execution_id == socket.assigns.execution_id do
      execution = Storage.get_execution(execution_id)

      {:noreply,
       socket
       |> assign(:executing, false)
       |> assign(:execution, execution)
       |> assign(:progress, 100)
       |> load_recent_executions()
       |> push_navigate(
         to: get_execution_route(socket.assigns.operation_category, socket.assigns.operation_id, execution_id)
       )}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:execution_failed, execution_id, _error}, socket) do
    if execution_id == socket.assigns.execution_id do
      execution = Storage.get_execution(execution_id)

      {:noreply,
       socket
       |> assign(:executing, false)
       |> assign(:execution, execution)
       |> load_recent_executions()}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <%= if @execution_id && @execution do %>
        <!-- Result View -->
        {render_result_view(assigns)}
      <% else %>
        <!-- Execution View -->
        {render_execution_view(assigns)}
      <% end %>
    </div>
    """
  end

  # Execution View (Parameter input and execution)
  defp render_execution_view(assigns) do
    ~H"""
    <!-- Header -->
    <div class="bg-white dark:bg-gray-800 shadow">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="flex items-center justify-between">
          <div class="flex items-center space-x-4">
            <.link
              navigate={"/ops/#{@operation_category}"}
              class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
            >
              <.icon name="hero-arrow-left" class="h-5 w-5" />
            </.link>

            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white flex items-center space-x-2">
                <.icon name={get_category_icon(@operation_category)} class="h-6 w-6" />
                <span>{format_operation_name(@operation_id)}</span>
              </h1>
              <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                <%= if @operation_spec do %>
                  {@operation_spec.description}
                <% else %>
                  Operation execution interface
                <% end %>
              </p>
            </div>
          </div>

          <div class="flex items-center space-x-4">
            <div class="text-sm text-gray-500 dark:text-gray-400">
              Category: {String.capitalize(@operation_category || "")} Ops
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Main Content -->
    <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
      <%= if @operation_spec do %>
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- Execution Panel -->
          <div class="lg:col-span-2">
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
              <!-- Operation Header -->
              <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                <div class="flex items-start justify-between">
                  <div>
                    <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                      {format_operation_name(@operation_id)}
                    </h3>
                    <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                      {@operation_spec.description}
                    </p>
                  </div>

                  <div class="text-xs text-gray-500 dark:text-gray-400">
                    v{@operation_spec.version || "1.0.0"}
                  </div>
                </div>
              </div>
              
    <!-- Parameters Form -->
              <%= if length(@operation_spec.parameters) > 0 do %>
                <div class="px-6 py-4">
                  <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-4">
                    Operation Parameters
                  </h4>

                  <form phx-change="update_params">
                    <div class="space-y-4">
                      <%= for param <- @operation_spec.parameters do %>
                        <div>
                          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                            {param.name}
                            <%= if param.required do %>
                              <span class="text-red-500">*</span>
                            <% end %>
                          </label>

                          {render_param_input(param, @form_params)}

                          <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
                            {param.description}
                          </p>
                        </div>
                      <% end %>
                    </div>
                  </form>
                </div>
              <% end %>
              
    <!-- Execution Progress -->
              <%= if @executing do %>
                <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700">
                  <div class="flex items-center justify-between mb-4">
                    <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300">
                      Execution Progress
                    </h4>
                    <div class="text-sm text-gray-500 dark:text-gray-400">
                      {@progress}%
                    </div>
                  </div>

                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3 mb-4">
                    <div
                      class="bg-blue-600 h-3 rounded-full transition-all duration-300"
                      style={"width: #{@progress}%"}
                    >
                    </div>
                  </div>
                  
    <!-- Live Logs -->
                  <%= if length(@execution_logs) > 0 do %>
                    <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-3 max-h-32 overflow-y-auto">
                      <%= for log <- Enum.take(@execution_logs, -10) do %>
                        <div class="text-xs text-gray-600 dark:text-gray-400 font-mono">
                          [{format_timestamp(log.timestamp)}] {log.message}
                        </div>
                      <% end %>
                    </div>
                  <% end %>
                  
    <!-- Cancel Button -->
                  <div class="mt-4">
                    <button
                      phx-click="cancel_execution"
                      class="px-4 py-2 text-sm bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
                    >
                      Cancel Execution
                    </button>
                  </div>
                </div>
              <% else %>
                <!-- Execute Button -->
                <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700">
                  <button
                    phx-click="execute_operation"
                    class="w-full px-4 py-3 rounded-lg font-medium transition-colors bg-blue-600 text-white hover:bg-blue-700 flex items-center justify-center space-x-2"
                  >
                    <.icon name="hero-play" class="h-5 w-5" />
                    <span>Execute Operation</span>
                  </button>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Recent Executions Sidebar -->
          <div class="lg:col-span-1">
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                Recent Executions
              </h3>

              <%= if length(@recent_executions) == 0 do %>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  No recent executions
                </p>
              <% else %>
                <div class="space-y-3">
                  <%= for execution <- Enum.take(@recent_executions, 10) do %>
                    <div class="p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                      <div class="flex items-center justify-between mb-2">
                        <div class="text-sm font-medium text-gray-900 dark:text-white">
                          Execution #{String.slice(execution.id, -8, 8)}
                        </div>
                        <span class={execution_status_badge_class(execution.status)}>
                          {execution.status}
                        </span>
                      </div>
                      <div class="text-xs text-gray-500 dark:text-gray-400 mb-2">
                        {format_timestamp(execution.completed_at || execution.started_at)}
                      </div>
                      <button
                        phx-click="view_execution"
                        phx-value-execution_id={execution.id}
                        class="text-xs text-blue-600 hover:text-blue-700 dark:text-blue-400"
                      >
                        View Result →
                      </button>
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      <% else %>
        <!-- Operation Not Found -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
          <.icon name="hero-exclamation-triangle" class="h-12 w-12 text-red-400 mx-auto mb-4" />
          <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
            Operation Not Found
          </h3>
          <p class="text-sm text-gray-500 dark:text-gray-400">
            The requested operation could not be found.
          </p>
        </div>
      <% end %>
    </div>
    """
  end

  # Result View (Display persistent execution result)
  defp render_result_view(assigns) do
    ~H"""
    <!-- Header -->
    <div class="bg-white dark:bg-gray-800 shadow">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="flex items-center justify-between">
          <div class="flex items-center space-x-4">
            <.link
              navigate={get_operation_route(@operation_category, @operation_id)}
              class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
            >
              <.icon name="hero-arrow-left" class="h-5 w-5" />
            </.link>

            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white flex items-center space-x-2">
                <.icon name={get_category_icon(@operation_category)} class="h-6 w-6" />
                <span>{format_operation_name(@operation_id)} Result</span>
              </h1>
              <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                Execution #{String.slice(@execution_id, -8, 8)} • {format_timestamp(
                  @execution.started_at
                )}
              </p>
            </div>
          </div>

          <div class="flex items-center space-x-4">
            <span class={execution_status_badge_class(@execution.status)}>
              {@execution.status}
            </span>
            <div class="text-sm text-gray-500 dark:text-gray-400">
              Duration: {format_duration(@execution.duration)}
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Main Content -->
    <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
      <div class="grid grid-cols-1 lg:grid-cols-4 gap-8">
        <!-- Execution Result -->
        <div class="lg:col-span-3">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                Execution Result
              </h3>
            </div>
            <div class="p-6">
              <%= if @execution.status == "success" do %>
                {render_execution_result(@execution.result, @operation_spec)}
              <% else %>
                <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-4">
                  <div class="flex items-start space-x-3">
                    <.icon
                      name="hero-exclamation-circle"
                      class="h-5 w-5 text-red-600 dark:text-red-400 mt-0.5"
                    />
                    <div>
                      <h5 class="text-sm font-medium text-red-800 dark:text-red-200">
                        Execution Failed
                      </h5>
                      <p class="text-sm text-red-700 dark:text-red-300 mt-1">
                        {inspect(@execution.error)}
                      </p>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Execution Details Sidebar -->
        <div class="lg:col-span-1">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4 mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Execution Details
            </h3>
            <div class="space-y-3">
              <div>
                <dt class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">Status</dt>
                <dd class="mt-1">
                  <span class={execution_status_badge_class(@execution.status)}>
                    {@execution.status}
                  </span>
                </dd>
              </div>
              <div>
                <dt class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                  Started
                </dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                  {format_timestamp(@execution.started_at)}
                </dd>
              </div>
              <%= if @execution.completed_at do %>
                <div>
                  <dt class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    Completed
                  </dt>
                  <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                    {format_timestamp(@execution.completed_at)}
                  </dd>
                </div>
              <% end %>
              <div>
                <dt class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                  Duration
                </dt>
                <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                  {format_duration(@execution.duration)}
                </dd>
              </div>
              <div>
                <dt class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                  Execution ID
                </dt>
                <dd class="mt-1 text-xs text-gray-500 dark:text-gray-400 font-mono">
                  {@execution.id}
                </dd>
              </div>
            </div>
          </div>
          
    <!-- Used Parameters -->
          <%= if @execution.parameters && map_size(@execution.parameters) > 0 do %>
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                Parameters Used
              </h3>
              <div class="space-y-2">
                <%= for {key, value} <- @execution.parameters do %>
                  <div>
                    <dt class="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                      {key}
                    </dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {format_parameter_value(value)}
                    </dd>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp start_execution(socket) do
    execution_id = "exec_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"

    # Create execution record
    execution = %{
      id: execution_id,
      operation_category: socket.assigns.operation_category,
      operation_id: socket.assigns.operation_id,
      parameters: socket.assigns.form_params,
      status: "running",
      started_at: DateTime.utc_now(),
      completed_at: nil,
      duration: nil,
      result: nil,
      error: nil
    }

    # Store execution
    Storage.create_execution(execution)

    # Start execution in background
    Task.async(fn ->
      simulate_execution(
        execution_id,
        socket.assigns.operation_category,
        socket.assigns.operation_id,
        socket.assigns.form_params
      )
    end)

    socket
    |> assign(:execution_id, execution_id)
    |> assign(:executing, true)
    |> assign(:progress, 0)
    |> assign(:execution_logs, [])
  end

  defp simulate_execution(execution_id, category, operation_id, params) do
    # Simulate execution with progress updates
    progress_steps = [
      {10, "Initializing operation..."},
      {25, "Validating parameters..."},
      {40, "Connecting to data sources..."},
      {60, "Processing data..."},
      {80, "Analyzing results..."},
      {95, "Finalizing output..."},
      {100, "Operation completed successfully"}
    ]

    for {progress, message} <- progress_steps do
      log = %{timestamp: DateTime.utc_now(), message: message}

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "operation_executions",
        {:execution_progress, execution_id, progress, [log]}
      )

      # Random delay to simulate work
      :timer.sleep(:rand.uniform(1000) + 500)
    end

    # Simulate result
    result = generate_mock_result(category, operation_id, params)

    # Update execution
    execution = %{
      id: execution_id,
      status: "success",
      completed_at: DateTime.utc_now(),
      duration: 5.5,
      result: result
    }

    Storage.update_execution(execution_id, execution)

    # Notify completion
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "operation_executions", {:execution_complete, execution_id, result})
  end

  defp generate_mock_result(category, operation_id, _params) do
    case {category, operation_id} do
      {"white", "reconnaissance"} ->
        %{
          type: "reconnaissance_report",
          summary: "Successfully gathered intelligence from 15 public sources",
          findings: [
            "3 social media profiles identified",
            "2 professional networking accounts found",
            "1 public records entry located"
          ],
          confidence: 87,
          sources: 15
        }

      {"psychological", "profile_analysis"} ->
        %{
          type: "psychological_profile",
          personality_traits: %{
            openness: 76,
            conscientiousness: 82,
            extraversion: 45,
            agreeableness: 68,
            neuroticism: 34
          },
          emotional_intelligence: 78,
          influence_susceptibility: 52
        }

      _ ->
        %{
          type: "generic_result",
          success: true,
          message: "Operation completed successfully",
          timestamp: DateTime.utc_now()
        }
    end
  end

  defp load_recent_executions(socket) do
    executions = Storage.list_executions(socket.assigns.operation_category, socket.assigns.operation_id, limit: 10)
    assign(socket, :recent_executions, executions)
  end

  defp get_route_option(socket, key) do
    case Phoenix.LiveView.get_connect_info(socket, :route_options) do
      nil -> nil
      options -> Keyword.get(options, key)
    end
  end

  defp get_operation_route(category, operation_id) do
    "/ops/#{category}/#{String.replace(operation_id, "_", "-")}"
  end

  defp get_execution_route(category, operation_id, execution_id) do
    "/ops/#{category}/#{String.replace(operation_id, "_", "-")}/#{execution_id}"
  end

  defp get_category_icon("white"), do: "hero-sun"
  defp get_category_icon("gray"), do: "hero-cloud"
  defp get_category_icon("tactical"), do: "hero-bolt"
  defp get_category_icon("strategic"), do: "hero-puzzle-piece"
  defp get_category_icon("psychological"), do: "hero-face-smile"
  defp get_category_icon("cognitive"), do: "hero-light-bulb"
  defp get_category_icon("defensive"), do: "hero-shield-check"
  defp get_category_icon(_), do: "hero-cog"

  defp format_operation_name(operation_id) do
    operation_id
    |> String.replace("_", " ")
    |> String.replace("-", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_timestamp(timestamp) do
    Calendar.strftime(timestamp, "%Y-%m-%d %H:%M:%S")
  end

  defp format_duration(nil), do: "N/A"

  defp format_duration(seconds) when is_number(seconds) do
    cond do
      seconds < 60 -> "#{Float.round(seconds, 1)}s"
      seconds < 3600 -> "#{Float.round(seconds / 60, 1)}m"
      true -> "#{Float.round(seconds / 3600, 1)}h"
    end
  end

  defp format_parameter_value(value) when is_binary(value), do: value
  defp format_parameter_value(value) when is_list(value), do: Enum.join(value, ", ")
  defp format_parameter_value(value), do: inspect(value)

  defp execution_status_badge_class("success"),
    do:
      "px-2 py-1 inline-flex text-xs leading-5 font-semibold rounded-full bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp execution_status_badge_class("failed"),
    do:
      "px-2 py-1 inline-flex text-xs leading-5 font-semibold rounded-full bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp execution_status_badge_class("running"),
    do:
      "px-2 py-1 inline-flex text-xs leading-5 font-semibold rounded-full bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"

  defp execution_status_badge_class(_),
    do:
      "px-2 py-1 inline-flex text-xs leading-5 font-semibold rounded-full bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  # Parameter input rendering
  defp render_param_input(%{type: :string} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <input
      type="text"
      name={"params[#{@param.name}]"}
      value={@value}
      placeholder={@param.placeholder || ""}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    />
    """
  end

  defp render_param_input(%{type: :integer} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <input
      type="number"
      name={"params[#{@param.name}]"}
      value={@value}
      min={@param.min}
      max={@param.max}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    />
    """
  end

  defp render_param_input(%{type: :text} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <textarea
      name={"params[#{@param.name}]"}
      rows="3"
      placeholder={@param.placeholder || ""}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    >{@value}</textarea>
    """
  end

  defp render_param_input(%{type: :select} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <select
      name={"params[#{@param.name}]"}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    >
      <%= for option <- @param.options || [] do %>
        <option value={option} selected={option == @value}>
          {option}
        </option>
      <% end %>
    </select>
    """
  end

  defp render_param_input(param, form_params) do
    # Fallback for other types
    render_param_input(%{param | type: :string}, form_params)
  end

  # Result rendering based on operation type
  defp render_execution_result(result, _operation_spec) do
    case result do
      %{type: "reconnaissance_report"} = result ->
        assigns = %{result: result}

        ~H"""
        <div class="space-y-6">
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div class="bg-blue-50 dark:bg-blue-900/20 p-4 rounded-lg">
              <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">{@result.sources}</div>
              <div class="text-sm text-blue-800 dark:text-blue-200">Sources Analyzed</div>
            </div>
            <div class="bg-green-50 dark:bg-green-900/20 p-4 rounded-lg">
              <div class="text-2xl font-bold text-green-600 dark:text-green-400">
                {@result.confidence}%
              </div>
              <div class="text-sm text-green-800 dark:text-green-200">Confidence Level</div>
            </div>
            <div class="bg-purple-50 dark:bg-purple-900/20 p-4 rounded-lg">
              <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
                {length(@result.findings)}
              </div>
              <div class="text-sm text-purple-800 dark:text-purple-200">Key Findings</div>
            </div>
          </div>

          <div>
            <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Summary</h4>
            <p class="text-gray-700 dark:text-gray-300">{@result.summary}</p>
          </div>

          <div>
            <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Key Findings</h4>
            <ul class="space-y-2">
              <%= for finding <- @result.findings do %>
                <li class="flex items-start space-x-2">
                  <.icon name="hero-check-circle" class="h-5 w-5 text-green-500 mt-0.5" />
                  <span class="text-gray-700 dark:text-gray-300">{finding}</span>
                </li>
              <% end %>
            </ul>
          </div>
        </div>
        """

      %{type: "psychological_profile"} = result ->
        assigns = %{result: result}

        ~H"""
        <div class="space-y-6">
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div class="bg-blue-50 dark:bg-blue-900/20 p-4 rounded-lg">
              <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
                {@result.emotional_intelligence}%
              </div>
              <div class="text-sm text-blue-800 dark:text-blue-200">Emotional Intelligence</div>
            </div>
            <div class="bg-purple-50 dark:bg-purple-900/20 p-4 rounded-lg">
              <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
                {@result.influence_susceptibility}%
              </div>
              <div class="text-sm text-purple-800 dark:text-purple-200">Influence Susceptibility</div>
            </div>
          </div>

          <div>
            <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">
              Personality Traits (Big Five)
            </h4>
            <div class="space-y-3">
              <%= for {trait, score} <- @result.personality_traits do %>
                <div>
                  <div class="flex justify-between items-center mb-1">
                    <span class="text-sm font-medium text-gray-700 dark:text-gray-300 capitalize">
                      {trait}
                    </span>
                    <span class="text-sm text-gray-500 dark:text-gray-400">{score}%</span>
                  </div>
                  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                    <div class="bg-blue-600 h-2 rounded-full" style={"width: #{score}%"}></div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
        """

      _ ->
        assigns = %{result: result}

        ~H"""
        <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
          <pre class="text-sm text-gray-700 dark:text-gray-300">{Jason.encode!(@result, pretty: true)}</pre>
        </div>
        """
    end
  end
end

# Mock modules for compilation
defmodule Prismatic.Operations.Registry do
  @moduledoc false
  def get_operation_spec(category, operation_id) do
    %{
      id: operation_id,
      name: operation_id |> String.replace("_", " ") |> String.split(" ") |> Enum.map_join(" ", &String.capitalize/1),
      description: "#{operation_id} operation for #{category} ops category",
      version: "1.0.0",
      parameters: get_mock_parameters(operation_id)
    }
  end

  defp get_mock_parameters("reconnaissance") do
    [
      %{
        name: "target",
        type: :string,
        required: true,
        description: "Target identifier or name",
        placeholder: "person@company.com"
      },
      %{
        name: "sources",
        type: :select,
        required: false,
        description: "Data sources to search",
        options: ["social_media", "public_records", "professional_networks"],
        default: "social_media"
      },
      %{name: "depth", type: :integer, required: false, description: "Search depth level", min: 1, max: 5, default: 3}
    ]
  end

  defp get_mock_parameters("profile_analysis") do
    [
      %{name: "subject", type: :string, required: true, description: "Subject for analysis", placeholder: "John Doe"},
      %{
        name: "data_sources",
        type: :text,
        required: false,
        description: "Additional data sources",
        placeholder: "Social media posts, emails, documents..."
      },
      %{
        name: "analysis_type",
        type: :select,
        required: false,
        description: "Type of analysis",
        options: ["personality", "behavioral", "cognitive"],
        default: "personality"
      }
    ]
  end

  defp get_mock_parameters(_operation_id) do
    [
      %{name: "target", type: :string, required: true, description: "Operation target", placeholder: "Enter target..."},
      %{
        name: "priority",
        type: :select,
        required: false,
        description: "Operation priority",
        options: ["low", "medium", "high", "critical"],
        default: "medium"
      }
    ]
  end
end

defmodule Prismatic.Operations.Storage do
  @moduledoc false
  def create_execution(_execution) do
    # Mock implementation - in real app would store in database
    :ok
  end

  def update_execution(execution_id, _updates) do
    # Mock implementation
    :ok
  end

  def get_execution(execution_id) do
    # Mock implementation
    %{
      id: execution_id,
      operation_category: "white",
      operation_id: "reconnaissance",
      parameters: %{"target" => "test@example.com", "depth" => "3"},
      status: "success",
      started_at: DateTime.add(DateTime.utc_now(), -300, :second),
      completed_at: DateTime.add(DateTime.utc_now(), -60, :second),
      duration: 240.5,
      result: %{
        type: "reconnaissance_report",
        summary: "Successfully gathered intelligence from 15 public sources",
        findings: ["3 social media profiles identified", "2 professional networking accounts found"],
        confidence: 87,
        sources: 15
      },
      error: nil
    }
  end

  def list_executions(category, operation_id, opts \\ []) do
    # Mock implementation
    limit = Keyword.get(opts, :limit, 10)

    for i <- 1..min(limit, 5) do
      %{
        id: "exec_#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}",
        operation_category: category,
        operation_id: operation_id,
        status: Enum.random(["success", "failed"]),
        started_at: DateTime.add(DateTime.utc_now(), -i * 3600, :second),
        completed_at: DateTime.add(DateTime.utc_now(), -i * 3600 + 300, :second),
        duration: :rand.uniform(600) + 30
      }
    end
  end
end
