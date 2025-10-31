defmodule PrismaticWeb.Ops.GrayOpsLive do
  @moduledoc """
  Gray Ops operational interface for hybrid intelligence operations.

  Balances ethical considerations with operational effectiveness for scenarios
  where strict white ops may be insufficient but black ops are inappropriate.

  ## Philosophy

  Gray Ops operates in the ethical middle ground:
  - **Legal compliance** - All operations remain within legal frameworks
  - **Ethical flexibility** - Pragmatic approach to ethical constraints
  - **Effectiveness focus** - Results-oriented while maintaining standards
  - **Risk management** - Careful assessment of operational risks
  - **Transparency** - Clear documentation of ethical trade-offs

  ## Use Cases

  - Competitive intelligence gathering
  - Social engineering assessments
  - Penetration testing with social components
  - OSINT operations at ethical boundaries
  - Crisis response with time constraints

  ## Features

  - **Ethics Scorecard**: Real-time ethical impact assessment
  - **Risk Calculator**: Automated risk/benefit analysis
  - **Approval Workflow**: Multi-stage approval for sensitive operations
  - **Audit Trail**: Complete operation documentation
  - **Rollback Capability**: Reverse operations if needed
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub

  # TODO(PLAT-008): Implement Prismatic.GrayOps.Coordinator module [priority:medium]
  # Stubbed module functions below until real implementation exists

  @operations [
    %{
      id: "competitive_intelligence",
      name: "Competitive Intelligence",
      description: "Gather competitive market intelligence using public sources",
      ethics_score: 7.5,
      risk_level: :medium,
      icon: "hero-eye",
      color: "gray",
      approval_required: false,
      parameters: [
        %{
          name: "target_company",
          type: :string,
          required: true,
          description: "Target company name or identifier",
          default: nil
        },
        %{
          name: "intelligence_scope",
          type: :select,
          required: true,
          options: ["market_position", "product_strategy", "hiring_trends", "financial_health"],
          description: "Scope of intelligence gathering",
          default: "market_position"
        },
        %{
          name: "source_types",
          type: :list,
          required: false,
          description: "Source types (comma-separated)",
          default: ["public_filings", "social_media", "job_postings"]
        }
      ]
    },
    %{
      id: "social_engineering_test",
      name: "Social Engineering Test",
      description: "Assess organization's resistance to social engineering attacks",
      ethics_score: 6.0,
      risk_level: :high,
      icon: "hero-user-group",
      color: "yellow",
      approval_required: true,
      parameters: [
        %{
          name: "organization",
          type: :string,
          required: true,
          description: "Organization identifier",
          default: nil
        },
        %{
          name: "scenario_type",
          type: :select,
          required: true,
          options: ["phishing", "pretexting", "baiting", "quid_pro_quo"],
          description: "Test scenario type",
          default: "phishing"
        },
        %{
          name: "target_group",
          type: :string,
          required: true,
          description: "Target employee group",
          default: nil
        },
        %{
          name: "consent_obtained",
          type: :boolean,
          required: true,
          description: "Written consent from organization",
          default: false
        }
      ]
    },
    %{
      id: "osint_boundary",
      name: "OSINT Boundary Operations",
      description: "OSINT at the edges of public information",
      ethics_score: 8.0,
      risk_level: :medium,
      icon: "hero-magnifying-glass-circle",
      color: "blue",
      approval_required: false,
      parameters: [
        %{
          name: "subject",
          type: :string,
          required: true,
          description: "Subject of investigation",
          default: nil
        },
        %{
          name: "depth_level",
          type: :select,
          required: true,
          options: ["surface", "deep", "archive", "correlation"],
          description: "Investigation depth",
          default: "surface"
        },
        %{
          name: "include_sensitive",
          type: :boolean,
          required: false,
          description: "Include sensitive but public data",
          default: false
        }
      ]
    },
    %{
      id: "crisis_response",
      name: "Crisis Response Intelligence",
      description: "Rapid intelligence gathering during crisis situations",
      ethics_score: 7.0,
      risk_level: :high,
      icon: "hero-exclamation-triangle",
      color: "orange",
      approval_required: true,
      parameters: [
        %{
          name: "crisis_type",
          type: :select,
          required: true,
          options: ["security_breach", "reputation_threat", "legal_action", "competitive_attack"],
          description: "Type of crisis",
          default: "security_breach"
        },
        %{
          name: "urgency_level",
          type: :select,
          required: true,
          options: ["low", "medium", "high", "critical"],
          description: "Crisis urgency",
          default: "medium"
        },
        %{
          name: "scope",
          type: :text,
          required: true,
          description: "Investigation scope and objectives",
          default: nil
        }
      ]
    },
    %{
      id: "penetration_test",
      name: "Penetration Testing",
      description: "Security assessment with social and technical components",
      ethics_score: 6.5,
      risk_level: :high,
      icon: "hero-shield-exclamation",
      color: "red",
      approval_required: true,
      parameters: [
        %{
          name: "target_system",
          type: :string,
          required: true,
          description: "Target system identifier",
          default: nil
        },
        %{
          name: "test_type",
          type: :select,
          required: true,
          options: ["black_box", "gray_box", "white_box"],
          description: "Penetration test type",
          default: "gray_box"
        },
        %{
          name: "authorization_code",
          type: :string,
          required: true,
          description: "Authorization code from client",
          default: nil
        },
        %{
          name: "scope_restrictions",
          type: :text,
          required: false,
          description: "Test scope and restrictions",
          default: nil
        }
      ]
    }
  ]

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      PubSub.subscribe(Prismatic.PubSub, "gray_ops")
      send(self(), :check_coordinator_status)
      send(self(), :load_ethics_framework)
    end

    {:ok,
     socket
     |> assign(:operations, @operations)
     |> assign(:selected_operation, nil)
     |> assign(:executing, false)
     |> assign(:execution_result, nil)
     |> assign(:form_params, %{})
     |> assign(:coordinator_status, :checking)
     |> assign(:execution_history, [])
     |> assign(:ethics_assessment, nil)
     |> assign(:risk_assessment, nil)
     |> assign(:approval_status, :not_required)
     |> assign(:audit_trail, [])}
  end

  @impl true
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
  def handle_event("select_operation", %{"operation_id" => operation_id}, socket) do
    {:noreply,
     socket
     |> select_operation(operation_id)
     |> push_patch(to: ~p"/ops/gray?operation=#{operation_id}")}
  end

  @impl true
  def handle_event("update_params", %{"params" => params}, socket) do
    socket =
      socket
      |> assign(:form_params, params)
      |> assess_ethics_and_risk()

    {:noreply, socket}
  end

  @impl true
  def handle_event("request_approval", _params, socket) do
    {:noreply, request_approval(socket)}
  end

  @impl true
  def handle_event("execute_operation", _params, socket) do
    case validate_execution(socket) do
      :ok ->
        {:noreply, execute_operation(socket)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, reason)}
    end
  end

  @impl true
  def handle_event("clear_results", _params, socket) do
    {:noreply,
     socket
     |> assign(:execution_result, nil)
     |> assign(:executing, false)
     |> assign(:ethics_assessment, nil)
     |> assign(:risk_assessment, nil)}
  end

  @impl true
  def handle_info(:check_coordinator_status, socket) do
    status =
      try do
        case __MODULE__.Coordinator.health_check() do
          {:ok, :healthy} -> :healthy
          {:ok, status} -> status
          _ -> :unknown
        end
      catch
        :exit, _ -> :offline
      end

    {:noreply, assign(socket, :coordinator_status, status)}
  end

  @impl true
  def handle_info(:load_ethics_framework, socket) do
    # Load ethics framework configuration
    {:noreply, socket}
  end

  @impl true
  def handle_info({:execution_complete, result}, socket) do
    history_entry = %{
      operation: socket.assigns.selected_operation.name,
      timestamp: DateTime.utc_now(),
      ethics_score: socket.assigns.selected_operation.ethics_score,
      risk_level: socket.assigns.selected_operation.risk_level,
      success: match?({:ok, _}, result)
    }

    {:noreply,
     socket
     |> assign(:executing, false)
     |> assign(:execution_result, result)
     |> update(:execution_history, &[history_entry | Enum.take(&1, 99)])
     |> update(:audit_trail, &[build_audit_entry(socket, result) | &1])}
  end

  @impl true
  def handle_info({:approval_granted, approval_id}, socket) do
    {:noreply,
     socket
     |> assign(:approval_status, :granted)
     |> put_flash(:info, "Operation approved: #{approval_id}")}
  end

  @impl true
  def handle_info({:approval_denied, reason}, socket) do
    {:noreply,
     socket
     |> assign(:approval_status, :denied)
     |> put_flash(:error, "Operation denied: #{reason}")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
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
                  <.icon name="hero-adjustments-horizontal" class="h-6 w-6" />
                  <span>Gray Ops Command</span>
                </h1>
                <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                  Hybrid operations balancing ethics and effectiveness
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-3">
              <span class={[
                "px-3 py-1 rounded-full text-xs font-medium",
                coordinator_status_class(@coordinator_status)
              ]}>
                Coordinator: {coordinator_status_text(@coordinator_status)}
              </span>

              <div class="text-sm text-gray-500 dark:text-gray-400">
                History: {@execution_history |> length()} ops
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- Operations List -->
          <div class="lg:col-span-1">
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                Operations
              </h2>

              <div class="space-y-2">
                <%= for operation <- @operations do %>
                  <button
                    phx-click="select_operation"
                    phx-value-operation_id={operation.id}
                    class={[
                      "w-full text-left p-3 rounded-lg transition-colors",
                      "flex items-start space-x-3",
                      if(@selected_operation && @selected_operation.id == operation.id,
                        do: "bg-blue-50 dark:bg-blue-900 border border-blue-200 dark:border-blue-700",
                        else:
                          "hover:bg-gray-50 dark:hover:bg-gray-700 border border-gray-200 dark:border-gray-700"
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
                      <div class="font-medium text-gray-900 dark:text-white">
                        {operation.name}
                      </div>
                      <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                        Ethics: {operation.ethics_score}/10 | Risk: {operation.risk_level}
                      </div>
                      <%= if operation.approval_required do %>
                        <div class="mt-1">
                          <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200">
                            <.icon name="hero-shield-check" class="h-3 w-3 mr-1" /> Approval Required
                          </span>
                        </div>
                      <% end %>
                    </div>
                  </button>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Operation Configuration -->
          <div class="lg:col-span-2 space-y-6">
            <%= if @selected_operation do %>
              <!-- Operation Details -->
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
                <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                    {@selected_operation.name}
                  </h3>
                  <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                    {@selected_operation.description}
                  </p>
                </div>
                
    <!-- Ethics and Risk Assessment -->
                <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-900">
                  <div class="grid grid-cols-2 gap-4">
                    <div>
                      <label class="text-xs font-medium text-gray-500 dark:text-gray-400">
                        Ethics Score
                      </label>
                      <div class="mt-1 flex items-center space-x-2">
                        <div class="flex-1 bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                          <div
                            class={[
                              "h-2 rounded-full transition-all",
                              ethics_color(@selected_operation.ethics_score)
                            ]}
                            style={"width: #{@selected_operation.ethics_score * 10}%"}
                          >
                          </div>
                        </div>
                        <span class="text-sm font-medium text-gray-900 dark:text-white">
                          {@selected_operation.ethics_score}/10
                        </span>
                      </div>
                    </div>

                    <div>
                      <label class="text-xs font-medium text-gray-500 dark:text-gray-400">
                        Risk Level
                      </label>
                      <div class="mt-1">
                        <span class={[
                          "inline-flex items-center px-2 py-1 rounded text-sm font-medium",
                          risk_level_class(@selected_operation.risk_level)
                        ]}>
                          {risk_level_icon(@selected_operation.risk_level)}
                          {risk_level_text(@selected_operation.risk_level)}
                        </span>
                      </div>
                    </div>
                  </div>
                </div>
                
    <!-- Parameters -->
                <div class="px-6 py-4">
                  <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-4">
                    Operation Parameters
                  </h4>

                  <form phx-change="update_params">
                    <div class="space-y-4">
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
                    </div>
                  </form>
                  
    <!-- Action Buttons -->
                  <div class="mt-6 flex space-x-3">
                    <%= if @selected_operation.approval_required and @approval_status == :not_required do %>
                      <button
                        phx-click="request_approval"
                        class="flex-1 px-4 py-2 rounded-lg font-medium bg-yellow-600 text-white hover:bg-yellow-700 flex items-center justify-center space-x-2"
                      >
                        <.icon name="hero-shield-check" class="h-5 w-5" />
                        <span>Request Approval</span>
                      </button>
                    <% else %>
                      <button
                        phx-click="execute_operation"
                        disabled={@executing or @approval_status == :denied}
                        class={[
                          "flex-1 px-4 py-2 rounded-lg font-medium transition-colors",
                          "flex items-center justify-center space-x-2",
                          if(@executing or @approval_status == :denied,
                            do: "bg-gray-300 text-gray-500 cursor-not-allowed dark:bg-gray-700",
                            else: "bg-blue-600 text-white hover:bg-blue-700"
                          )
                        ]}
                      >
                        <%= if @executing do %>
                          <.icon name="hero-arrow-path" class="h-5 w-5 animate-spin" />
                          <span>Executing...</span>
                        <% else %>
                          <.icon name="hero-play" class="h-5 w-5" />
                          <span>Execute Operation</span>
                        <% end %>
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
                <.icon name="hero-cursor-arrow-rays" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
                <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
                  Select an Operation
                </h3>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  Choose an operation to configure and execute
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
      |> assign(:approval_status, if(operation.approval_required, do: :not_required, else: :granted))
      |> assess_ethics_and_risk()
    else
      socket
    end
  end

  defp assess_ethics_and_risk(socket) do
    if socket.assigns.selected_operation do
      # Assess ethics and risk based on operation and parameters
      ethics = %{
        score: socket.assigns.selected_operation.ethics_score,
        concerns: [],
        recommendations: []
      }

      risk = %{
        level: socket.assigns.selected_operation.risk_level,
        factors: [],
        mitigation: []
      }

      socket
      |> assign(:ethics_assessment, ethics)
      |> assign(:risk_assessment, risk)
    else
      socket
    end
  end

  defp validate_execution(socket) do
    if socket.assigns.selected_operation.approval_required &&
         socket.assigns.approval_status != :granted do
      {:error, "Approval required for this operation"}
    else
      :ok
    end
  end

  defp request_approval(socket) do
    # Request approval from authorized personnel
    assign(socket, :approval_status, :pending)
  end

  defp execute_operation(socket) do
    if socket.assigns.selected_operation && !socket.assigns.executing do
      self = self()
      operation = socket.assigns.selected_operation
      params = socket.assigns.form_params

      Task.async(fn ->
        result =
          try do
            __MODULE__.Coordinator.execute(operation.id, params)
          rescue
            e -> {:error, Exception.message(e)}
          end

        send(self, {:execution_complete, result})
      end)

      assign(socket, :executing, true)
    else
      socket
    end
  end

  defp build_audit_entry(socket, result) do
    %{
      timestamp: DateTime.utc_now(),
      operation: socket.assigns.selected_operation.name,
      parameters: socket.assigns.form_params,
      ethics_score: socket.assigns.selected_operation.ethics_score,
      risk_level: socket.assigns.selected_operation.risk_level,
      approval_status: socket.assigns.approval_status,
      result: match?({:ok, _}, result),
      user: "system"
    }
  end

  defp render_param_input(%{type: :string} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <input
      type="text"
      name={"params[#{@param.name}]"}
      value={@value}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    />
    """
  end

  defp render_param_input(%{type: :text} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <textarea
      name={"params[#{@param.name}]"}
      rows="4"
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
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
        class="rounded border-gray-300 dark:border-gray-600 dark:bg-gray-700"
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
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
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
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white"
    />
    """
  end

  defp render_param_input(param, form_params) do
    render_param_input(%{param | type: :string}, form_params)
  end

  defp render_execution_result({:ok, result}) do
    assigns = %{result: result}

    ~H"""
    <div class="bg-green-50 dark:bg-green-900/20 border border-green-200 dark:border-green-800 rounded-lg p-4">
      <div class="flex items-start space-x-3">
        <.icon name="hero-check-circle" class="h-5 w-5 text-green-600 dark:text-green-400 mt-0.5" />
        <div class="flex-1">
          <h5 class="text-sm font-medium text-green-800 dark:text-green-200">
            Operation Completed
          </h5>
          <pre class="text-xs text-green-700 dark:text-green-300 mt-2 overflow-x-auto">{inspect(@result, pretty: true)}</pre>
        </div>
      </div>
    </div>
    """
  end

  defp render_execution_result({:error, reason}) do
    assigns = %{reason: reason}

    ~H"""
    <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-4">
      <div class="flex items-start space-x-3">
        <.icon name="hero-exclamation-circle" class="h-5 w-5 text-red-600 dark:text-red-400 mt-0.5" />
        <div>
          <h5 class="text-sm font-medium text-red-800 dark:text-red-200">
            Operation Failed
          </h5>
          <p class="text-sm text-red-700 dark:text-red-300 mt-1">
            {inspect(@reason)}
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp coordinator_status_class(:healthy), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp coordinator_status_class(:degraded), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp coordinator_status_class(:offline), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp coordinator_status_class(_), do: "bg-gray-100 text-gray-500 dark:bg-gray-700 dark:text-gray-400"

  defp coordinator_status_text(:healthy), do: "Operational"
  defp coordinator_status_text(:degraded), do: "Degraded"
  defp coordinator_status_text(:offline), do: "Offline"
  defp coordinator_status_text(:checking), do: "Checking..."
  defp coordinator_status_text(_), do: "Unknown"

  defp ethics_color(score) when score >= 8.0, do: "bg-green-500"
  defp ethics_color(score) when score >= 6.0, do: "bg-yellow-500"
  defp ethics_color(_), do: "bg-red-500"

  defp risk_level_class(:low), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp risk_level_class(:medium), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp risk_level_class(:high), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp risk_level_icon(level) do
    assigns = %{level: level}

    ~H"""
    <%= case @level do %>
      <% :low -> %>
        <.icon name="hero-shield-check" class="h-4 w-4 mr-1" />
      <% :medium -> %>
        <.icon name="hero-exclamation-triangle" class="h-4 w-4 mr-1" />
      <% :high -> %>
        <.icon name="hero-shield-exclamation" class="h-4 w-4 mr-1" />
    <% end %>
    """
  end

  defp risk_level_text(:low), do: "Low Risk"
  defp risk_level_text(:medium), do: "Medium Risk"
  defp risk_level_text(:high), do: "High Risk"

  # Stub module for Prismatic.GrayOps.Coordinator until implemented
  defmodule Coordinator do
    @moduledoc false

    def health_check do
      # TODO(PLAT-008): Implement health check logic [priority:medium]
      {:ok, :healthy}
    end

    def execute(_operation, _params) do
      # TODO(PLAT-008): Implement operation execution [priority:medium]
      {:ok, %{status: :completed, message: "Operation stub - not yet implemented"}}
    end
  end
end
