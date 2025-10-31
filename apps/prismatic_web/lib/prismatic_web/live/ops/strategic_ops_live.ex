defmodule PrismaticWeb.Ops.StrategicOpsLive do
  @moduledoc """
  Strategic Ops operational interface for long-term planning and intelligence coordination.

  Provides comprehensive strategic planning capabilities with:
  - Long-term intelligence gathering
  - Multi-phase campaign planning
  - Cross-domain coordination
  - Trend analysis and forecasting
  - Strategic resource allocation

  ## Philosophy

  Strategic Ops focuses on long-term objectives and comprehensive planning:
  - **Vision**: Long-term strategic goals and objectives
  - **Planning**: Multi-phase campaign development
  - **Coordination**: Cross-domain intelligence synthesis
  - **Analysis**: Trend identification and forecasting
  - **Optimization**: Resource allocation and prioritization

  ## Use Cases

  - Strategic intelligence campaigns
  - Long-term competitive analysis
  - Multi-domain investigation planning
  - Threat landscape assessment
  - Strategic decision support

  ## Features

  - **Campaign Planner**: Multi-phase operation planning
  - **Intelligence Synthesis**: Cross-source intelligence fusion
  - **Trend Analysis**: Historical data and forecasting
  - **Resource Optimizer**: Strategic resource allocation
  - **Decision Support**: Data-driven strategic recommendations
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub

  # TODO(PLAT-006): Implement Prismatic.StrategicOps.Planner module [priority:medium]
  # Stubbed module functions below until real implementation exists

  @operations [
    %{
      id: "intelligence_campaign",
      name: "Intelligence Campaign",
      description: "Plan and execute multi-phase intelligence gathering campaigns",
      duration_weeks: 4,
      icon: "hero-map",
      color: "blue",
      complexity: :high,
      parameters: [
        %{
          name: "campaign_name",
          type: :string,
          required: true,
          description: "Campaign identifier and name",
          default: nil
        },
        %{
          name: "objectives",
          type: :text,
          required: true,
          description: "Strategic objectives (one per line)",
          default: nil
        },
        %{
          name: "target_scope",
          type: :select,
          required: true,
          options: ["single_entity", "industry_sector", "geographic_region", "market_segment"],
          description: "Investigation scope",
          default: "single_entity"
        },
        %{
          name: "timeline_weeks",
          type: :integer,
          required: true,
          description: "Campaign duration in weeks",
          default: 12
        },
        %{
          name: "resource_allocation",
          type: :select,
          required: false,
          options: ["minimal", "standard", "extensive", "comprehensive"],
          description: "Resource commitment level",
          default: "standard"
        }
      ]
    },
    %{
      id: "competitive_landscape",
      name: "Competitive Landscape Analysis",
      description: "Comprehensive competitive intelligence and market analysis",
      duration_weeks: 8,
      icon: "hero-chart-bar-square",
      color: "green",
      complexity: :high,
      parameters: [
        %{
          name: "market_segment",
          type: :string,
          required: true,
          description: "Market segment or industry",
          default: nil
        },
        %{
          name: "competitors",
          type: :list,
          required: true,
          description: "Competitor identifiers (comma-separated)",
          default: []
        },
        %{
          name: "analysis_dimensions",
          type: :list,
          required: true,
          description: "Analysis dimensions (comma-separated)",
          default: ["market_share", "innovation", "financial", "strategy"]
        },
        %{
          name: "forecast_horizon",
          type: :select,
          required: false,
          options: ["6_months", "1_year", "2_years", "5_years"],
          description: "Forecasting time horizon",
          default: "1_year"
        }
      ]
    },
    %{
      id: "threat_landscape",
      name: "Threat Landscape Assessment",
      description: "Strategic threat analysis and risk forecasting",
      duration_weeks: 6,
      icon: "hero-shield-exclamation",
      color: "red",
      complexity: :medium,
      parameters: [
        %{
          name: "threat_categories",
          type: :list,
          required: true,
          description: "Threat categories to assess (comma-separated)",
          default: ["cyber", "physical", "reputational", "regulatory"]
        },
        %{
          name: "risk_tolerance",
          type: :select,
          required: true,
          options: ["conservative", "moderate", "aggressive"],
          description: "Organizational risk tolerance",
          default: "moderate"
        },
        %{
          name: "assessment_depth",
          type: :select,
          required: false,
          options: ["surface", "standard", "comprehensive", "exhaustive"],
          description: "Assessment comprehensiveness",
          default: "comprehensive"
        },
        %{
          name: "include_mitigation",
          type: :boolean,
          required: false,
          description: "Include mitigation strategies",
          default: true
        }
      ]
    },
    %{
      id: "strategic_synthesis",
      name: "Strategic Intelligence Synthesis",
      description: "Synthesize intelligence from multiple domains into strategic insights",
      duration_weeks: 3,
      icon: "hero-light-bulb",
      color: "yellow",
      complexity: :medium,
      parameters: [
        %{
          name: "intelligence_sources",
          type: :list,
          required: true,
          description: "Intelligence source types (comma-separated)",
          default: ["osint", "humint", "competitive", "technical"]
        },
        %{
          name: "synthesis_focus",
          type: :select,
          required: true,
          options: ["trends", "opportunities", "threats", "strategic_options"],
          description: "Primary synthesis focus",
          default: "strategic_options"
        },
        %{
          name: "stakeholders",
          type: :list,
          required: true,
          description: "Target stakeholder groups (comma-separated)",
          default: ["executives", "board", "operations"]
        },
        %{
          name: "output_format",
          type: :select,
          required: false,
          options: ["executive_summary", "detailed_report", "presentation", "dashboard"],
          description: "Output format preference",
          default: "executive_summary"
        }
      ]
    },
    %{
      id: "scenario_planning",
      name: "Strategic Scenario Planning",
      description: "Develop and analyze strategic scenarios and contingencies",
      duration_weeks: 5,
      icon: "hero-puzzle-piece",
      color: "purple",
      complexity: :high,
      parameters: [
        %{
          name: "planning_context",
          type: :text,
          required: true,
          description: "Strategic context and situation",
          default: nil
        },
        %{
          name: "scenario_count",
          type: :integer,
          required: true,
          description: "Number of scenarios to develop",
          default: 4
        },
        %{
          name: "uncertainty_factors",
          type: :list,
          required: true,
          description: "Key uncertainty factors (comma-separated)",
          default: []
        },
        %{
          name: "decision_criteria",
          type: :list,
          required: false,
          description: "Decision evaluation criteria (comma-separated)",
          default: ["financial_impact", "risk_level", "strategic_fit", "feasibility"]
        },
        %{
          name: "simulation_runs",
          type: :integer,
          required: false,
          description: "Monte Carlo simulation iterations",
          default: 1000
        }
      ]
    },
    %{
      id: "resource_optimization",
      name: "Strategic Resource Optimization",
      description: "Optimize resource allocation across strategic initiatives",
      duration_weeks: 2,
      icon: "hero-scale",
      color: "indigo",
      complexity: :medium,
      parameters: [
        %{
          name: "initiatives",
          type: :list,
          required: true,
          description: "Strategic initiatives (comma-separated)",
          default: []
        },
        %{
          name: "total_budget",
          type: :integer,
          required: true,
          description: "Total budget available",
          default: 1_000_000
        },
        %{
          name: "optimization_goal",
          type: :select,
          required: true,
          options: ["maximize_roi", "minimize_risk", "balanced", "strategic_priority"],
          description: "Optimization objective",
          default: "balanced"
        },
        %{
          name: "constraints",
          type: :text,
          required: false,
          description: "Budget constraints and requirements",
          default: nil
        }
      ]
    }
  ]

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      PubSub.subscribe(Prismatic.PubSub, "strategic_ops")
      send(self(), :check_planner_status)
      send(self(), :load_campaigns)
    end

    {:ok,
     socket
     |> assign(:operations, @operations)
     |> assign(:selected_operation, nil)
     |> assign(:executing, false)
     |> assign(:execution_result, nil)
     |> assign(:form_params, %{})
     |> assign(:planner_status, :checking)
     |> assign(:execution_history, [])
     |> assign(:active_campaigns, [])
     |> assign(:strategic_metrics, %{})
     |> assign(:planning_phases, [])}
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
     |> push_patch(to: ~p"/ops/strategic?operation=#{operation_id}")}
  end

  @impl true
  def handle_event("update_params", %{"params" => params}, socket) do
    {:noreply, assign(socket, :form_params, params)}
  end

  @impl true
  def handle_event("execute_operation", _params, socket) do
    {:noreply, execute_operation(socket)}
  end

  @impl true
  def handle_event("generate_plan", _params, socket) do
    {:noreply, generate_strategic_plan(socket)}
  end

  @impl true
  def handle_event("clear_results", _params, socket) do
    {:noreply,
     socket
     |> assign(:execution_result, nil)
     |> assign(:executing, false)
     |> assign(:planning_phases, [])}
  end

  @impl true
  def handle_info(:check_planner_status, socket) do
    status =
      try do
        case __MODULE__.Planner.health_check() do
          {:ok, :healthy} -> :healthy
          {:ok, status} -> status
          _ -> :unknown
        end
      catch
        :exit, _ -> :offline
      end

    {:noreply, assign(socket, :planner_status, status)}
  end

  @impl true
  def handle_info(:load_campaigns, socket) do
    campaigns =
      try do
        __MODULE__.Planner.list_active_campaigns()
      catch
        _ -> []
      end

    {:noreply, assign(socket, :active_campaigns, campaigns)}
  end

  @impl true
  def handle_info({:execution_complete, result}, socket) do
    history_entry = %{
      operation: socket.assigns.selected_operation.name,
      timestamp: DateTime.utc_now(),
      duration_weeks: socket.assigns.selected_operation.duration_weeks,
      complexity: socket.assigns.selected_operation.complexity,
      success: match?({:ok, _}, result)
    }

    {:noreply,
     socket
     |> assign(:executing, false)
     |> assign(:execution_result, result)
     |> update(:execution_history, &[history_entry | Enum.take(&1, 99)])}
  end

  @impl true
  def handle_info({:plan_generated, phases}, socket) do
    {:noreply, assign(socket, :planning_phases, phases)}
  end

  @impl true
  def handle_info({:strategic_broadcast, _message}, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-gradient-to-r from-indigo-600 to-blue-600 shadow-lg">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <.link navigate="/ops" class="text-white/80 hover:text-white">
                <.icon name="hero-arrow-left" class="h-5 w-5" />
              </.link>

              <div>
                <h1 class="text-2xl font-bold text-white flex items-center space-x-2">
                  <.icon name="hero-light-bulb" class="h-6 w-6" />
                  <span>Strategic Ops Command</span>
                </h1>
                <p class="text-sm text-indigo-100 mt-1">
                  Long-term planning and strategic intelligence coordination
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-3">
              <span class={[
                "px-3 py-1 rounded-full text-xs font-medium",
                planner_status_badge(@planner_status)
              ]}>
                Planner: {planner_status_text(@planner_status)}
              </span>

              <div class="text-white/80 text-sm">
                Active Campaigns: {@active_campaigns |> length()}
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
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-4">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                Strategic Operations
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
                        do:
                          "bg-indigo-50 dark:bg-indigo-900 border-2 border-indigo-500 dark:border-indigo-400",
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
                      <div class="text-xs text-gray-500 dark:text-gray-400 mt-1 space-y-0.5">
                        <div>Duration: {operation.duration_weeks} weeks</div>
                        <div class="flex items-center space-x-1">
                          <span>Complexity:</span>
                          <span class={[
                            "px-1.5 py-0.5 rounded text-xs font-medium",
                            complexity_class(operation.complexity)
                          ]}>
                            {complexity_text(operation.complexity)}
                          </span>
                        </div>
                      </div>
                    </div>
                  </button>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Operation Planning -->
          <div class="lg:col-span-2 space-y-6">
            <%= if @selected_operation do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg">
                <!-- Operation Header -->
                <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 bg-gradient-to-r from-indigo-50 to-blue-50 dark:from-indigo-900/20 dark:to-blue-900/20">
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                    {@selected_operation.name}
                  </h3>
                  <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                    {@selected_operation.description}
                  </p>

                  <div class="mt-3 flex items-center space-x-6 text-xs">
                    <div class="flex items-center space-x-2">
                      <.icon name="hero-clock" class="h-4 w-4 text-gray-500" />
                      <span class="text-gray-600 dark:text-gray-400">
                        {@selected_operation.duration_weeks} weeks duration
                      </span>
                    </div>

                    <div class="flex items-center space-x-2">
                      <.icon name="hero-chart-bar" class="h-4 w-4 text-gray-500" />
                      <span class="text-gray-600 dark:text-gray-400">
                        {complexity_text(@selected_operation.complexity)} complexity
                      </span>
                    </div>
                  </div>
                </div>
                
    <!-- Parameters -->
                <div class="px-6 py-4">
                  <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-4">
                    Strategic Parameters
                  </h4>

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
                      phx-click="generate_plan"
                      class="flex-1 px-4 py-2 rounded-lg font-medium bg-indigo-100 text-indigo-700 hover:bg-indigo-200 dark:bg-indigo-900 dark:text-indigo-200 dark:hover:bg-indigo-800 flex items-center justify-center space-x-2"
                    >
                      <.icon name="hero-document-text" class="h-5 w-5" />
                      <span>Generate Strategic Plan</span>
                    </button>

                    <button
                      phx-click="execute_operation"
                      disabled={@executing}
                      class={[
                        "flex-1 px-4 py-2 rounded-lg font-medium transition-all",
                        "flex items-center justify-center space-x-2",
                        if(@executing,
                          do: "bg-gray-300 text-gray-500 cursor-not-allowed dark:bg-gray-700",
                          else:
                            "bg-gradient-to-r from-indigo-600 to-blue-600 text-white hover:from-indigo-700 hover:to-blue-700 shadow-lg"
                        )
                      ]}
                    >
                      <%= if @executing do %>
                        <.icon name="hero-arrow-path" class="h-5 w-5 animate-spin" />
                        <span>Executing...</span>
                      <% else %>
                        <.icon name="hero-rocket-launch" class="h-5 w-5" />
                        <span>Launch Campaign</span>
                      <% end %>
                    </button>
                  </div>
                </div>
                
    <!-- Planning Phases -->
                <%= if @planning_phases != [] do %>
                  <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700 bg-gray-50 dark:bg-gray-900">
                    <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-4">
                      Strategic Plan Phases
                    </h4>

                    <div class="space-y-3">
                      <%= for {phase, index} <- Enum.with_index(@planning_phases) do %>
                        <div class="bg-white dark:bg-gray-800 rounded-lg p-4 border border-gray-200 dark:border-gray-700">
                          <div class="flex items-start justify-between">
                            <div class="flex-1">
                              <div class="flex items-center space-x-2">
                                <span class="flex items-center justify-center w-6 h-6 rounded-full bg-indigo-100 dark:bg-indigo-900 text-indigo-600 dark:text-indigo-400 text-xs font-bold">
                                  {index + 1}
                                </span>
                                <h5 class="font-medium text-gray-900 dark:text-white">
                                  {phase.name}
                                </h5>
                              </div>
                              <p class="text-sm text-gray-600 dark:text-gray-400 mt-2 ml-8">
                                {phase.description}
                              </p>
                              <div class="flex items-center space-x-4 mt-2 ml-8 text-xs text-gray-500 dark:text-gray-400">
                                <span>Duration: {phase.duration}</span>
                                <span>Resources: {phase.resources}</span>
                              </div>
                            </div>
                          </div>
                        </div>
                      <% end %>
                    </div>
                  </div>
                <% end %>
                
    <!-- Execution Results -->
                <%= if @execution_result do %>
                  <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700">
                    <div class="flex items-center justify-between mb-4">
                      <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300">
                        Campaign Results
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
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg p-12 text-center">
                <.icon name="hero-map" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
                <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
                  Select Strategic Operation
                </h3>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  Choose an operation to begin strategic planning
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
      |> assign(:planning_phases, [])
    else
      socket
    end
  end

  defp execute_operation(socket) do
    if socket.assigns.selected_operation && !socket.assigns.executing do
      self = self()
      _operation = socket.assigns.selected_operation
      _params = socket.assigns.form_params

      Task.async(fn ->
        result =
          try do
            # Note: Using stub implementation until proper campaign execution is available
            {:error, :not_implemented}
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

  defp generate_strategic_plan(socket) do
    if socket.assigns.selected_operation do
      # Generate multi-phase strategic plan
      phases = [
        %{
          name: "Phase 1: Intelligence Gathering",
          description: "Comprehensive data collection from identified sources",
          duration: "2-3 weeks",
          resources: "3-5 analysts"
        },
        %{
          name: "Phase 2: Analysis & Synthesis",
          description: "Deep analysis and cross-source intelligence fusion",
          duration: "1-2 weeks",
          resources: "2-3 analysts"
        },
        %{
          name: "Phase 3: Strategic Assessment",
          description: "Strategic implications and recommendations development",
          duration: "1 week",
          resources: "1-2 senior analysts"
        },
        %{
          name: "Phase 4: Presentation & Action",
          description: "Stakeholder briefings and action plan implementation",
          duration: "1 week",
          resources: "Executive team"
        }
      ]

      assign(socket, :planning_phases, phases)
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
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-2 focus:ring-indigo-500"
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
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-2 focus:ring-indigo-500"
    />
    """
  end

  defp render_param_input(%{type: :text} = param, form_params) do
    assigns = %{param: param, value: form_params[param.name] || ""}

    ~H"""
    <textarea
      name={"params[#{@param.name}]"}
      rows="4"
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-2 focus:ring-indigo-500"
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
        class="rounded border-gray-300 dark:border-gray-600 dark:bg-gray-700 focus:ring-2 focus:ring-indigo-500"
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
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-2 focus:ring-indigo-500"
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
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-2 focus:ring-indigo-500"
    />
    """
  end

  defp render_param_input(param, form_params) do
    render_param_input(%{param | type: :string}, form_params)
  end

  defp render_execution_result({:ok, result}) do
    assigns = %{result: result}

    ~H"""
    <div class="bg-green-50 dark:bg-green-900/20 border-l-4 border-green-500 dark:border-green-700 rounded-lg p-4">
      <div class="flex items-start space-x-3">
        <.icon name="hero-check-circle" class="h-6 w-6 text-green-600 dark:text-green-400 mt-0.5" />
        <div class="flex-1">
          <h5 class="text-sm font-bold text-green-800 dark:text-green-200">
            Campaign Launched Successfully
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
    <div class="bg-red-50 dark:bg-red-900/20 border-l-4 border-red-500 dark:border-red-700 rounded-lg p-4">
      <div class="flex items-start space-x-3">
        <.icon name="hero-x-circle" class="h-6 w-6 text-red-600 dark:text-red-400 mt-0.5" />
        <div>
          <h5 class="text-sm font-bold text-red-800 dark:text-red-200">
            Campaign Failed to Launch
          </h5>
          <p class="text-sm text-red-700 dark:text-red-300 mt-1">
            {inspect(@reason)}
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp planner_status_badge(:healthy), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp planner_status_badge(:degraded), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp planner_status_badge(:offline), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp planner_status_badge(_), do: "bg-gray-100 text-gray-500 dark:bg-gray-700 dark:text-gray-400"

  defp planner_status_text(:healthy), do: "Operational"
  defp planner_status_text(:degraded), do: "Degraded"
  defp planner_status_text(:offline), do: "Offline"
  defp planner_status_text(:checking), do: "Checking..."
  defp planner_status_text(_), do: "Unknown"

  defp complexity_class(:low), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp complexity_class(:medium), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp complexity_class(:high), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp complexity_text(:low), do: "Low"
  defp complexity_text(:medium), do: "Medium"
  defp complexity_text(:high), do: "High"

  # Stub module for Prismatic.StrategicOps.Planner until implemented
  defmodule Planner do
    @moduledoc false

    def health_check do
      # TODO(PLAT-006): Implement health check logic [priority:medium]
      {:ok, :healthy}
    end

    def list_active_campaigns do
      # TODO(PLAT-006): Implement campaign listing [priority:medium]
      []
    end

    def execute_campaign(_campaign_id, _params) do
      # TODO(PLAT-006): Implement campaign execution logic [priority:medium]
      {:ok, :campaign_stubbed}
    end
  end
end
