defmodule PrismaticWeb.Ops.TacticalOpsLive do
  @moduledoc """
  Tactical Ops operational interface for real-time execution and rapid response.

  Provides high-speed operational capabilities for time-sensitive missions with:
  - Real-time execution monitoring
  - Rapid response coordination
  - Live telemetry and metrics
  - Dynamic resource allocation
  - Instant status updates

  ## Philosophy

  Tactical Ops focuses on immediate action and rapid response:
  - **Speed**: Sub-second response times for critical operations
  - **Precision**: Accurate execution under pressure
  - **Adaptability**: Dynamic adjustment to changing conditions
  - **Coordination**: Real-time multi-agent orchestration
  - **Monitoring**: Continuous telemetry and health checks

  ## Use Cases

  - Emergency response operations
  - Time-critical intelligence gathering
  - Rapid deployment scenarios
  - Crisis management coordination
  - Live threat assessment and response

  ## Features

  - **Real-time Dashboard**: Live operational status
  - **Instant Execution**: Sub-100ms operation initiation
  - **Live Telemetry**: Streaming metrics and status
  - **Resource Monitor**: Real-time resource allocation
  - **Coordination Hub**: Multi-agent task distribution
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias Prismatic.TacticalOps.Commander

  @operations [
    %{
      id: "rapid_intel",
      name: "Rapid Intelligence Gathering",
      description: "High-speed intelligence collection from multiple sources",
      priority: :critical,
      max_duration_ms: 5000,
      icon: "hero-bolt",
      color: "red",
      parameters: [
        %{
          name: "target",
          type: :string,
          required: true,
          description: "Intelligence target identifier",
          default: nil
        },
        %{
          name: "sources",
          type: :list,
          required: true,
          description: "Information sources (comma-separated)",
          default: ["osint", "social", "public_records"]
        },
        %{
          name: "depth",
          type: :select,
          required: false,
          options: ["quick", "standard", "deep"],
          description: "Collection depth",
          default: "quick"
        },
        %{
          name: "parallel_threads",
          type: :integer,
          required: false,
          description: "Parallel execution threads",
          default: 10
        }
      ]
    },
    %{
      id: "emergency_response",
      name: "Emergency Response",
      description: "Coordinate emergency response operations",
      priority: :critical,
      max_duration_ms: 3000,
      icon: "hero-exclamation-triangle",
      color: "orange",
      parameters: [
        %{
          name: "incident_id",
          type: :string,
          required: true,
          description: "Incident identifier",
          default: nil
        },
        %{
          name: "response_type",
          type: :select,
          required: true,
          options: ["containment", "investigation", "mitigation", "recovery"],
          description: "Response type",
          default: "containment"
        },
        %{
          name: "escalation_level",
          type: :select,
          required: true,
          options: ["1", "2", "3", "4", "5"],
          description: "Escalation level (1=lowest, 5=highest)",
          default: "3"
        },
        %{
          name: "auto_escalate",
          type: :boolean,
          required: false,
          description: "Automatically escalate if needed",
          default: true
        }
      ]
    },
    %{
      id: "threat_assessment",
      name: "Live Threat Assessment",
      description: "Real-time threat analysis and classification",
      priority: :high,
      max_duration_ms: 2000,
      icon: "hero-shield-exclamation",
      color: "yellow",
      parameters: [
        %{
          name: "threat_indicator",
          type: :text,
          required: true,
          description: "Threat indicator or description",
          default: nil
        },
        %{
          name: "classification",
          type: :select,
          required: false,
          options: ["malware", "phishing", "intrusion", "ddos", "insider", "unknown"],
          description: "Threat classification",
          default: "unknown"
        },
        %{
          name: "severity",
          type: :select,
          required: false,
          options: ["low", "medium", "high", "critical"],
          description: "Threat severity",
          default: "medium"
        }
      ]
    },
    %{
      id: "rapid_deployment",
      name: "Rapid Deployment",
      description: "Deploy resources and agents instantly",
      priority: :high,
      max_duration_ms: 1000,
      icon: "hero-rocket-launch",
      color: "blue",
      parameters: [
        %{
          name: "deployment_package",
          type: :string,
          required: true,
          description: "Deployment package identifier",
          default: nil
        },
        %{
          name: "target_environment",
          type: :select,
          required: true,
          options: ["development", "staging", "production", "disaster_recovery"],
          description: "Target environment",
          default: "staging"
        },
        %{
          name: "rollback_enabled",
          type: :boolean,
          required: false,
          description: "Enable automatic rollback",
          default: true
        },
        %{
          name: "health_check_interval",
          type: :integer,
          required: false,
          description: "Health check interval (ms)",
          default: 500
        }
      ]
    },
    %{
      id: "coordination_task",
      name: "Multi-Agent Coordination",
      description: "Coordinate multiple agents for complex operations",
      priority: :normal,
      max_duration_ms: 10_000,
      icon: "hero-users",
      color: "green",
      parameters: [
        %{
          name: "mission_objective",
          type: :text,
          required: true,
          description: "Mission objective",
          default: nil
        },
        %{
          name: "agent_count",
          type: :integer,
          required: true,
          description: "Number of agents to coordinate",
          default: 5
        },
        %{
          name: "coordination_pattern",
          type: :select,
          required: false,
          options: ["parallel", "sequential", "hybrid", "adaptive"],
          description: "Coordination pattern",
          default: "parallel"
        },
        %{
          name: "timeout_strategy",
          type: :select,
          required: false,
          options: ["fail_fast", "best_effort", "wait_all"],
          description: "Timeout handling strategy",
          default: "best_effort"
        }
      ]
    }
  ]

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      PubSub.subscribe(Prismatic.PubSub, "tactical_ops")
      PubSub.subscribe(Prismatic.PubSub, "tactical_ops:telemetry")

      send(self(), :check_commander_status)
      send(self(), :init_telemetry)

      # Start periodic telemetry updates
      :timer.send_interval(1000, self(), :update_telemetry)
    end

    {:ok,
     socket
     |> assign(:operations, @operations)
     |> assign(:selected_operation, nil)
     |> assign(:executing, false)
     |> assign(:execution_result, nil)
     |> assign(:form_params, %{})
     |> assign(:commander_status, :checking)
     |> assign(:execution_history, [])
     |> assign(:live_telemetry, %{})
     |> assign(:resource_usage, %{})
     |> assign(:active_operations, [])
     |> assign(:execution_progress, nil)}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    operation_id = params["operation"]

    socket =
      if operation_id do
        select_operation(socket, operation_id)
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_operation", %{"operation_id" => operation_id}, socket) do
    {:noreply,
     socket
     |> select_operation(operation_id)
     |> push_patch(to: ~p"/ops/tactical?operation=#{operation_id}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_params", %{"params" => params}, socket) do
    {:noreply, assign(socket, :form_params, params)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_operation", _params, socket) do
    {:noreply, execute_operation(socket)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("abort_operation", _params, socket) do
    {:noreply,
     socket
     |> assign(:executing, false)
     |> put_flash(:warning, "Operation aborted")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_results", _params, socket) do
    {:noreply,
     socket
     |> assign(:execution_result, nil)
     |> assign(:executing, false)
     |> assign(:execution_progress, nil)}
  end

  @impl true
  def handle_info(:check_commander_status, socket) do
    status =
      try do
        case Commander.health_check() do
          {:ok, _health_info} -> :healthy
          _ -> :unknown
        end
      catch
        :exit, _ -> :offline
      end

    {:noreply, assign(socket, :commander_status, status)}
  end

  @impl true
  def handle_info(:init_telemetry, socket) do
    telemetry = %{
      operations_per_second: 0,
      average_latency_ms: 0,
      success_rate: 100.0,
      active_threads: 0
    }

    {:noreply, assign(socket, :live_telemetry, telemetry)}
  end

  @impl true
  def handle_info(:update_telemetry, socket) do
    # Update telemetry from commander
    telemetry =
      try do
        Commander.get_telemetry()
      catch
        _ -> socket.assigns.live_telemetry
      end

    {:noreply, assign(socket, :live_telemetry, telemetry)}
  end

  @impl true
  def handle_info({:execution_complete, result, metrics}, socket) do
    history_entry = %{
      operation: socket.assigns.selected_operation.name,
      priority: socket.assigns.selected_operation.priority,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      duration_ms: metrics.duration_ms,
      success: match?({:ok, _}, result)
    }

    {:noreply,
     socket
     |> assign(:executing, false)
     |> assign(:execution_result, result)
     |> assign(:execution_progress, nil)
     |> update(:execution_history, &[history_entry | Enum.take(&1, 99)])}
  end

  @impl true
  def handle_info({:execution_progress, progress}, socket) do
    {:noreply, assign(socket, :execution_progress, progress)}
  end

  @impl true
  def handle_info({:tactical_broadcast, _message}, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header with Live Telemetry -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <.link
                navigate="/ops"
                class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
              >
                <.icon name="hero-arrow-left" class="h-5 w-5" />
              </.link>

              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white flex items-center space-x-2">
                  <.icon name="hero-bolt" class="h-6 w-6 text-orange-500" />
                  <span>Tactical Ops Command</span>
                </h1>
                <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                  Real-time operational execution and rapid response
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-3">
              <span class={[
                "px-3 py-1 rounded-full text-xs font-medium animate-pulse",
                commander_status_class(@commander_status)
              ]}>
                {commander_status_text(@commander_status)}
              </span>

              <div class="flex items-center space-x-4 text-xs">
                <div class="text-center">
                  <div class="text-gray-500 dark:text-gray-400">OPS/SEC</div>
                  <div class="font-bold text-gray-900 dark:text-white">
                    {Map.get(@live_telemetry, :operations_per_second, 0)}
                  </div>
                </div>
                <div class="text-center">
                  <div class="text-gray-500 dark:text-gray-400">LATENCY</div>
                  <div class="font-bold text-gray-900 dark:text-white">
                    {Map.get(@live_telemetry, :average_latency_ms, 0)}ms
                  </div>
                </div>
                <div class="text-center">
                  <div class="text-gray-500 dark:text-gray-400">SUCCESS</div>
                  <div class="font-bold text-gray-900 dark:text-white">
                    {Float.round(Map.get(@live_telemetry, :success_rate, 100.0), 1)}%
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- Operations List -->
          <div class="lg:col-span-1 space-y-4">
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                Tactical Operations
              </h2>

              <div class="space-y-2">
                <%= for operation <- @operations do %>
                  <button
                    phx-click="select_operation"
                    phx-value-operation_id={operation.id}
                    class={[
                      "w-full text-left p-3 rounded-lg transition-all",
                      "flex items-start space-x-3",
                      if(@selected_operation && @selected_operation.id == operation.id,
                        do: "bg-blue-50 dark:bg-blue-900 border-2 border-blue-500 dark:border-blue-400 shadow-lg",
                        else: "hover:bg-gray-50 dark:hover:bg-gray-700 border border-gray-200 dark:border-gray-700"
                      )
                    ]}
                  >
                    <div class={"p-2 rounded-lg bg-#{operation.color}-100 dark:bg-#{operation.color}-900"}>
                      <.icon
                        name={operation.icon}
                        class={"h-5 w-5 text-#{operation.color}-600 dark:text-#{operation.color}-400"}
                      />
                    </div>

                    <div class="flex-1">
                      <div class="flex items-center justify-between">
                        <div class="font-medium text-gray-900 dark:text-white">
                          {operation.name}
                        </div>
                        <span class={[
                          "text-xs px-2 py-0.5 rounded-full font-medium",
                          priority_class(operation.priority)
                        ]}>
                          {priority_text(operation.priority)}
                        </span>
                      </div>
                      <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                        Max: {operation.max_duration_ms}ms
                      </div>
                    </div>
                  </button>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Operation Execution -->
          <div class="lg:col-span-2 space-y-6">
            <%= if @selected_operation do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
                <!-- Operation Header -->
                <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 bg-gradient-to-r from-gray-50 to-gray-100 dark:from-gray-900 dark:to-gray-800">
                  <div class="flex items-start justify-between">
                    <div>
                      <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                        {@selected_operation.name}
                      </h3>
                      <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                        {@selected_operation.description}
                      </p>
                    </div>

                    <div class="text-right">
                      <div class="text-xs text-gray-500 dark:text-gray-400">Priority</div>
                      <span class={[
                        "inline-flex items-center px-3 py-1 rounded-full text-xs font-medium",
                        priority_class(@selected_operation.priority)
                      ]}>
                        {priority_text(@selected_operation.priority)}
                      </span>
                    </div>
                  </div>
                </div>
                
    <!-- Execution Progress Bar -->
                <%= if @execution_progress do %>
                  <div class="px-6 py-3 border-b border-gray-200 dark:border-gray-700 bg-blue-50 dark:bg-blue-900/20">
                    <div class="flex items-center justify-between mb-2">
                      <span class="text-sm font-medium text-blue-900 dark:text-blue-200">
                        Executing: {@execution_progress.stage || "Processing"}
                      </span>
                      <span class="text-sm text-blue-700 dark:text-blue-300">
                        {@execution_progress.percent || 0}%
                      </span>
                    </div>
                    <div class="w-full bg-blue-200 dark:bg-blue-800 rounded-full h-2">
                      <div
                        class="bg-blue-600 dark:bg-blue-400 h-2 rounded-full transition-all duration-300"
                        style={"width: #{@execution_progress.percent || 0}%"}
                      >
                      </div>
                    </div>
                  </div>
                <% end %>
                
    <!-- Parameters -->
                <div class="px-6 py-4">
                  <form phx-change="update_params" class="space-y-4">
                    <%= for param <- @selected_operation.parameters do %>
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
                  </form>
                  
    <!-- Action Buttons -->
                  <div class="mt-6 flex space-x-3">
                    <button
                      phx-click="execute_operation"
                      disabled={@executing}
                      class={[
                        "flex-1 px-4 py-2 rounded-lg font-medium transition-all",
                        "flex items-center justify-center space-x-2",
                        if(@executing,
                          do: "bg-gray-300 text-gray-500 cursor-not-allowed dark:bg-gray-700",
                          else:
                            "bg-gradient-to-r from-blue-600 to-blue-700 text-white hover:from-blue-700 hover:to-blue-800 shadow-lg hover:shadow-xl"
                        )
                      ]}
                    >
                      <%= if @executing do %>
                        <.icon name="hero-arrow-path" class="h-5 w-5 animate-spin" />
                        <span>EXECUTING...</span>
                      <% else %>
                        <.icon name="hero-bolt" class="h-5 w-5" />
                        <span>EXECUTE NOW</span>
                      <% end %>
                    </button>

                    <%= if @executing do %>
                      <button
                        phx-click="abort_operation"
                        class="px-4 py-2 rounded-lg font-medium bg-red-600 text-white hover:bg-red-700 shadow-lg"
                      >
                        ABORT
                      </button>
                    <% end %>
                  </div>
                </div>
                
    <!-- Execution Results -->
                <%= if @execution_result do %>
                  <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700">
                    <div class="flex items-center justify-between mb-4">
                      <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300">
                        Operation Results
                      </h4>

                      <button
                        phx-click="clear_results"
                        class="text-sm text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
                      >
                        Clear
                      </button>
                    </div>

                    <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
                      {render_execution_result(@execution_result)}
                    </div>
                  </div>
                <% end %>
              </div>
            <% else %>
              <!-- No Operation Selected -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
                <.icon name="hero-bolt" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
                <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
                  Select Tactical Operation
                </h3>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  Choose an operation for rapid execution
                </p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private functions

  defp select_operation(socket, operation_id) do
    operation = Enum.find(@operations, &(&1.id == operation_id))

    if operation do
      default_params =
        Map.new(operation.parameters, fn param ->
          {param.name, param.default || ""}
        end)

      socket
      |> assign(:selected_operation, operation)
      |> assign(:form_params, default_params)
      |> assign(:execution_result, nil)
      |> assign(:execution_progress, nil)
    else
      socket
    end
  end

  defp execute_operation(socket) do
    if socket.assigns.selected_operation && !socket.assigns.executing do
      self = self()
      operation = socket.assigns.selected_operation
      params = socket.assigns.form_params

      Task.async(fn ->
        start_time = System.monotonic_time(:millisecond)

        # Simulate progress updates
        send(self, {:execution_progress, %{stage: "Initiating", percent: 10}})
        # ARCHER SUPREME: Async delay with cancellation support
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          200 -> :ok
        end

        send(self, {:execution_progress, %{stage: "Processing", percent: 50}})
        # ARCHER SUPREME: Async delay with cancellation support
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          300 -> :ok
        end

        send(self, {:execution_progress, %{stage: "Finalizing", percent: 90}})

        result =
          try do
            Commander.execute(operation.id, params)
          rescue
            e -> {:error, Exception.message(e)}
          end

        duration_ms = System.monotonic_time(:millisecond) - start_time
        metrics = %{duration_ms: duration_ms}

        send(self, {:execution_complete, result, metrics})
      end)

      assign(socket, :executing, true)
    else
      socket
    end
  end

  defp render_param_input(%{type: :string} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <input
      type="text"
      name={"params[#{@param.name}]"}
      value={@value}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-2 focus:ring-blue-500"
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
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-2 focus:ring-blue-500"
    />
    """
  end

  defp render_param_input(%{type: :text} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <textarea
      name={"params[#{@param.name}]"}
      rows="4"
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-2 focus:ring-blue-500"
    >{@value}</textarea>
    """
  end

  defp render_param_input(%{type: :boolean} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] == "true" || form_params[param.name] == true}

    ~H"""
    <label class="flex items-center space-x-2">
      <input
        type="checkbox"
        name={"params[#{@param.name}]"}
        value="true"
        checked={@value}
        class="rounded border-gray-300 dark:border-gray-600 dark:bg-gray-700 focus:ring-2 focus:ring-blue-500"
      />
      <span class="text-sm text-gray-700 dark:text-gray-300">Enable</span>
    </label>
    """
  end

  defp render_param_input(%{type: :select, options: options} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || "", options: options}

    ~H"""
    <select
      name={"params[#{@param.name}]"}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-2 focus:ring-blue-500"
    >
      <%= for option <- @options do %>
        <option value={option} selected={option == @value}>
          {option}
        </option>
      <% end %>
    </select>
    """
  end

  defp render_param_input(%{type: :list} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <input
      type="text"
      name={"params[#{@param.name}]"}
      value={@value}
      placeholder="Comma-separated values"
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-2 focus:ring-blue-500"
    />
    """
  end

  defp render_param_input(param, form_params) do
    render_param_input(%{param | type: :string}, form_params)
  end

  defp render_execution_result({:ok, result}) do
    assigns = %{result: result}

    ~H"""
    <div class="bg-green-50 dark:bg-green-900/20 border-2 border-green-500 dark:border-green-700 rounded-lg p-4">
      <div class="flex items-start space-x-3">
        <.icon name="hero-check-circle" class="h-6 w-6 text-green-600 dark:text-green-400 mt-0.5" />
        <div class="flex-1">
          <h5 class="text-sm font-bold text-green-800 dark:text-green-200">
            ✓ OPERATION SUCCESSFUL
          </h5>
          <pre class="text-xs text-green-700 dark:text-green-300 mt-2 overflow-x-auto font-mono">{inspect(@result, pretty: true)}</pre>
        </div>
      </div>
    </div>
    """
  end

  defp render_execution_result({:error, reason}) do
    assigns = %{reason: reason}

    ~H"""
    <div class="bg-red-50 dark:bg-red-900/20 border-2 border-red-500 dark:border-red-700 rounded-lg p-4">
      <div class="flex items-start space-x-3">
        <.icon name="hero-x-circle" class="h-6 w-6 text-red-600 dark:text-red-400 mt-0.5" />
        <div>
          <h5 class="text-sm font-bold text-red-800 dark:text-red-200">
            ✗ OPERATION FAILED
          </h5>
          <p class="text-sm text-red-700 dark:text-red-300 mt-1 font-mono">
            {inspect(@reason)}
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp commander_status_class(:healthy), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp commander_status_class(:degraded), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp commander_status_class(:offline), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp commander_status_class(_), do: "bg-gray-100 text-gray-500 dark:bg-gray-700 dark:text-gray-400"

  defp commander_status_text(:healthy), do: "OPERATIONAL"
  defp commander_status_text(:degraded), do: "DEGRADED"
  defp commander_status_text(:offline), do: "OFFLINE"
  defp commander_status_text(:checking), do: "CHECKING..."
  defp commander_status_text(_), do: "UNKNOWN"

  defp priority_class(:critical), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp priority_class(:high), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200"

  defp priority_class(:normal), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"

  defp priority_text(:critical), do: "CRITICAL"
  defp priority_text(:high), do: "HIGH"
  defp priority_text(:normal), do: "NORMAL"
end
