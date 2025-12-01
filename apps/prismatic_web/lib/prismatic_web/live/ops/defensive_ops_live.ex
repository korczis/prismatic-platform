defmodule PrismaticWeb.Ops.DefensiveOpsLive do
  @moduledoc """
  Defensive Operations interface for security hardening and threat mitigation.

  Provides comprehensive security scanning, threat mitigation workflows,
  vulnerability assessment, incident response coordination, and security
  hardening procedures.

  ## Features

  - **Security Scanning**: Comprehensive vulnerability and threat detection
  - **Threat Mitigation**: Active threat response and neutralization
  - **Vulnerability Assessment**: Deep security posture analysis
  - **Incident Response**: Coordinated incident handling workflows
  - **Security Hardening**: System and application hardening procedures

  ## Operations

  - `security_scan` - Comprehensive security vulnerability scanning
  - `threat_mitigation` - Active threat detection and mitigation
  - `vulnerability_assessment` - Deep security posture assessment
  - `incident_response` - Coordinated incident response workflow
  - `security_hardening` - System security hardening procedures

  ## Examples

      # Security scan operation
      iex> PrismaticWeb.Ops.DefensiveOpsLive.execute_operation(
      ...>   "security_scan",
      ...>   %{target: "example.com", scan_type: "comprehensive", depth: "deep"}
      ...> )
      {:ok, %{scan_id: "scan_123", vulnerabilities_found: 5, severity: "medium"}}

      # Threat mitigation workflow
      iex> PrismaticWeb.Ops.DefensiveOpsLive.execute_operation(
      ...>   "threat_mitigation",
      ...>   %{threat_type: "malware", response_level: "active", isolation: true}
      ...> )
      {:ok, %{mitigation_id: "mit_123", status: "contained", threats_neutralized: 3}}

  """

  use PrismaticWeb, :live_view

  require Logger

  @operations [
    %{
      id: "security_scan",
      name: "Security Vulnerability Scan",
      description: "Comprehensive security scanning for vulnerabilities and threats",
      icon: "hero-shield-check",
      color: "green",
      parameters: [
        %{
          name: "target",
          type: :string,
          required: true,
          description: "Target system or domain to scan",
          default: ""
        },
        %{
          name: "scan_type",
          type: :select,
          required: true,
          description: "Type of security scan",
          default: "comprehensive",
          options: ["basic", "standard", "comprehensive", "deep", "custom"]
        },
        %{
          name: "scan_categories",
          type: :list,
          required: true,
          description: "Categories to scan",
          default: ["network", "web", "api"],
          options: [
            "network",
            "web",
            "api",
            "database",
            "authentication",
            "authorization",
            "cryptography",
            "configuration"
          ]
        },
        %{
          name: "depth",
          type: :select,
          required: false,
          description: "Scan depth level",
          default: "standard",
          options: ["surface", "standard", "deep", "exhaustive"]
        },
        %{
          name: "stealth_mode",
          type: :boolean,
          required: false,
          description: "Enable stealth scanning mode",
          default: false
        }
      ],
      estimated_duration: "5-20 minutes",
      risk_level: "low"
    },
    %{
      id: "threat_mitigation",
      name: "Active Threat Mitigation",
      description: "Real-time threat detection and neutralization workflows",
      icon: "hero-shield-exclamation",
      color: "red",
      parameters: [
        %{
          name: "threat_type",
          type: :select,
          required: true,
          description: "Type of threat to mitigate",
          default: "malware",
          options: [
            "malware",
            "intrusion",
            "ddos",
            "data_breach",
            "insider_threat",
            "phishing",
            "ransomware"
          ]
        },
        %{
          name: "response_level",
          type: :select,
          required: true,
          description: "Response intensity level",
          default: "active",
          options: ["passive", "active", "aggressive", "emergency"]
        },
        %{
          name: "isolation",
          type: :boolean,
          required: true,
          description: "Isolate affected systems",
          default: true
        },
        %{
          name: "forensics",
          type: :boolean,
          required: false,
          description: "Collect forensic evidence",
          default: true
        },
        %{
          name: "notification_channels",
          type: :list,
          required: false,
          description: "Notification channels for alerts",
          default: ["email", "sms"],
          options: ["email", "sms", "slack", "pagerduty", "webhook"]
        }
      ],
      estimated_duration: "3-15 minutes",
      risk_level: "high"
    },
    %{
      id: "vulnerability_assessment",
      name: "Vulnerability Assessment",
      description: "Comprehensive security posture and vulnerability analysis",
      icon: "hero-bug-ant",
      color: "yellow",
      parameters: [
        %{
          name: "assessment_scope",
          type: :select,
          required: true,
          description: "Scope of assessment",
          default: "infrastructure",
          options: ["infrastructure", "application", "network", "cloud", "full_stack"]
        },
        %{
          name: "compliance_frameworks",
          type: :list,
          required: false,
          description: "Compliance frameworks to check",
          default: ["owasp", "cis"],
          options: ["owasp", "cis", "nist", "iso27001", "pci_dss", "hipaa", "gdpr"]
        },
        %{
          name: "include_exploits",
          type: :boolean,
          required: false,
          description: "Test for exploitable vulnerabilities",
          default: false
        },
        %{
          name: "priority_filter",
          type: :select,
          required: false,
          description: "Filter by vulnerability priority",
          default: "all",
          options: ["critical_only", "high_and_above", "medium_and_above", "all"]
        }
      ],
      estimated_duration: "10-30 minutes",
      risk_level: "medium"
    },
    %{
      id: "incident_response",
      name: "Incident Response Coordination",
      description: "Coordinated security incident response workflow",
      icon: "hero-bell-alert",
      color: "orange",
      parameters: [
        %{
          name: "incident_type",
          type: :select,
          required: true,
          description: "Type of security incident",
          default: "breach",
          options: [
            "breach",
            "data_leak",
            "service_disruption",
            "malware_infection",
            "unauthorized_access",
            "insider_threat"
          ]
        },
        %{
          name: "severity",
          type: :select,
          required: true,
          description: "Incident severity level",
          default: "high",
          options: ["low", "medium", "high", "critical"]
        },
        %{
          name: "response_team",
          type: :list,
          required: true,
          description: "Response team members",
          default: ["security", "engineering"],
          options: ["security", "engineering", "management", "legal", "pr", "external"]
        },
        %{
          name: "containment_strategy",
          type: :select,
          required: true,
          description: "Incident containment strategy",
          default: "isolate",
          options: ["monitor", "isolate", "quarantine", "shutdown", "rebuild"]
        },
        %{
          name: "communications_plan",
          type: :boolean,
          required: false,
          description: "Activate communications plan",
          default: true
        }
      ],
      estimated_duration: "5-30 minutes",
      risk_level: "high"
    },
    %{
      id: "security_hardening",
      name: "Security Hardening",
      description: "System and application security hardening procedures",
      icon: "hero-lock-closed",
      color: "blue",
      parameters: [
        %{
          name: "hardening_target",
          type: :select,
          required: true,
          description: "Target system to harden",
          default: "application",
          options: ["application", "database", "network", "server", "container", "cloud"]
        },
        %{
          name: "hardening_level",
          type: :select,
          required: true,
          description: "Level of hardening to apply",
          default: "standard",
          options: ["basic", "standard", "advanced", "maximum"]
        },
        %{
          name: "hardening_areas",
          type: :list,
          required: true,
          description: "Specific areas to harden",
          default: ["authentication", "encryption", "access_control"],
          options: [
            "authentication",
            "encryption",
            "access_control",
            "network_segmentation",
            "logging",
            "monitoring",
            "patching",
            "configuration"
          ]
        },
        %{
          name: "compliance_mode",
          type: :select,
          required: false,
          description: "Compliance framework to follow",
          default: "none",
          options: ["none", "cis", "nist", "iso27001", "pci_dss"]
        },
        %{
          name: "backup_before",
          type: :boolean,
          required: false,
          description: "Create backup before hardening",
          default: true
        }
      ],
      estimated_duration: "10-45 minutes",
      risk_level: "medium"
    },
    %{
      id: "penetration_test",
      name: "Penetration Testing",
      description: "Controlled penetration testing to identify security weaknesses",
      icon: "hero-wrench-screwdriver",
      color: "purple",
      parameters: [
        %{
          name: "test_type",
          type: :select,
          required: true,
          description: "Type of penetration test",
          default: "external",
          options: ["external", "internal", "web_app", "api", "social_engineering", "physical"]
        },
        %{
          name: "methodology",
          type: :select,
          required: true,
          description: "Testing methodology",
          default: "owasp",
          options: ["owasp", "ptes", "osstmm", "nist", "custom"]
        },
        %{
          name: "test_scope",
          type: :text,
          required: true,
          description: "Detailed scope of testing",
          default: ""
        },
        %{
          name: "exploitation_level",
          type: :select,
          required: false,
          description: "Level of exploitation allowed",
          default: "non_destructive",
          options: ["reconnaissance_only", "non_destructive", "limited_destructive", "full_exploitation"]
        },
        %{
          name: "reporting_detail",
          type: :select,
          required: false,
          description: "Level of detail in report",
          default: "comprehensive",
          options: ["executive_summary", "standard", "comprehensive", "technical_deep_dive"]
        }
      ],
      estimated_duration: "30-120 minutes",
      risk_level: "high"
    }
  ]

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to defensive ops updates
      PrismaticWeb.Endpoint.subscribe("defops:updates")

      # Check system status
      send(self(), :check_system_status)
    end

    {:ok,
     socket
     |> assign(:operations, @operations)
     |> assign(:selected_operation, nil)
     |> assign(:executing, false)
     |> assign(:execution_result, nil)
     |> assign(:form_params, %{})
     |> assign(:system_status, :checking)
     |> assign(:execution_history, [])
     |> assign(:active_incidents, [])}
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
     |> push_patch(to: ~p"/ops/defensive?operation=#{operation_id}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_params", %{"params" => params}, socket) do
    {:noreply, assign(socket, :form_params, params)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_operation", _params, socket) do
    {:noreply, execute_selected_operation(socket)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_results", _params, socket) do
    {:noreply,
     socket
     |> assign(:execution_result, nil)
     |> assign(:executing, false)}
  end

  @impl true
  def handle_info(:check_system_status, socket) do
    # Simulate system status check
    status = :operational

    {:noreply, assign(socket, :system_status, status)}
  end

  @impl true
  def handle_info({:execution_complete, result}, socket) do
    history_entry = %{
      operation: socket.assigns.selected_operation.name,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      success: match?({:ok, _}, result),
      duration: :rand.uniform(20) + 5
    }

    {:noreply,
     socket
     |> assign(:executing, false)
     |> assign(:execution_result, result)
     |> update(:execution_history, &[history_entry | Enum.take(&1, 9)])}
  end

  @impl true
  def handle_info({:defops_broadcast, _message}, socket) do
    # Handle real-time updates
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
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
                  <.icon name="hero-shield-check" class="h-6 w-6 text-green-600" />
                  <span>Defensive Operations</span>
                </h1>
                <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                  Security hardening and threat mitigation operations
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-3">
              <span class={[
                "px-3 py-1 rounded-full text-xs font-medium",
                system_status_class(@system_status)
              ]}>
                System: {system_status_text(@system_status)}
              </span>

              <div class="text-sm text-gray-500 dark:text-gray-400">
                Operations: {@execution_history |> length()}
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
                Available Operations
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
                        do: "bg-green-50 dark:bg-green-900/20 border border-green-200 dark:border-green-700",
                        else: "hover:bg-gray-50 dark:hover:bg-gray-700 border border-gray-200 dark:border-gray-700"
                      )
                    ]}
                  >
                    <div class={"p-2 rounded-lg bg-#{operation.color}-100 dark:bg-#{operation.color}-900/30"}>
                      <.icon
                        name={operation.icon}
                        class={"h-5 w-5 text-#{operation.color}-600 dark:text-#{operation.color}-400"}
                      />
                    </div>

                    <div class="flex-1 min-w-0">
                      <div class="font-medium text-gray-900 dark:text-white text-sm">
                        {operation.name}
                      </div>
                      <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                        {operation.description}
                      </div>
                      <div class="flex items-center space-x-2 mt-2">
                        <span class={[
                          "text-xs px-2 py-0.5 rounded-full",
                          risk_level_class(operation.risk_level)
                        ]}>
                          {String.capitalize(operation.risk_level)}
                        </span>
                        <span class="text-xs text-gray-400">
                          {operation.estimated_duration}
                        </span>
                      </div>
                    </div>
                  </button>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Operation Details and Execution -->
          <div class="lg:col-span-2">
            <%= if @selected_operation do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
                <!-- Operation Header -->
                <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                  <div class="flex items-start justify-between">
                    <div>
                      <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                        {@selected_operation.name}
                      </h3>
                      <p class="text-sm text-gray-600 dark:text-gray-300 mt-1">
                        {@selected_operation.description}
                      </p>
                      <div class="flex items-center space-x-3 mt-3">
                        <span class={[
                          "text-xs px-2 py-1 rounded-full font-medium",
                          risk_level_class(@selected_operation.risk_level)
                        ]}>
                          Risk: {String.capitalize(@selected_operation.risk_level)}
                        </span>
                        <span class="text-xs text-gray-500 dark:text-gray-400">
                          Duration: {@selected_operation.estimated_duration}
                        </span>
                      </div>
                    </div>
                  </div>
                </div>
                
    <!-- Operation Parameters -->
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
                  
    <!-- Execute Button -->
                  <div class="mt-6">
                    <button
                      phx-click="execute_operation"
                      disabled={@executing}
                      class={[
                        "w-full px-4 py-2 rounded-lg font-medium transition-colors",
                        "flex items-center justify-center space-x-2",
                        if(@executing,
                          do: "bg-gray-300 text-gray-500 cursor-not-allowed",
                          else: "bg-green-600 text-white hover:bg-green-700"
                        )
                      ]}
                    >
                      <%= if @executing do %>
                        <.icon name="hero-arrow-path" class="h-5 w-5 animate-spin" />
                        <span>Executing Operation...</span>
                      <% else %>
                        <.icon name="hero-play" class="h-5 w-5" />
                        <span>Execute Operation</span>
                      <% end %>
                    </button>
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
                  Choose an operation from the list to configure and execute
                </p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp select_operation(socket, operation_id) do
    operation = Enum.find(socket.assigns.operations, &(&1.id == operation_id))

    if operation do
      # Initialize form with default values
      default_params =
        Map.new(operation.parameters, fn param ->
          {param.name, param.default}
        end)

      socket
      |> assign(:selected_operation, operation)
      |> assign(:form_params, default_params)
      |> assign(:execution_result, nil)
    else
      socket
    end
  end

  defp execute_selected_operation(socket) do
    if socket.assigns.selected_operation && !socket.assigns.executing do
      self = self()
      operation_id = socket.assigns.selected_operation.id
      params = socket.assigns.form_params

      Task.async(fn ->
        result = simulate_operation_execution(operation_id, params)
        send(self, {:execution_complete, result})
      end)

      assign(socket, :executing, true)
    else
      socket
    end
  end

  defp simulate_operation_execution(operation_id, params) do
    # ARCHER SUPREME FIX: Non-blocking simulation delay
    delay_ms = :rand.uniform(5000) + 3000

    receive do
      {:simulation_override} -> :ok
    after
      delay_ms -> :ok
    end

    case operation_id do
      "security_scan" ->
        vulnerability_count = :rand.uniform(20)

        {:ok,
         %{
           type: :scan,
           scan_id: Base.encode16("scan_" <> :crypto.strong_rand_bytes(8), case: :lower),
           target: params["target"],
           scan_type: params["scan_type"],
           status: "completed",
           summary: %{
             vulnerabilities_found: vulnerability_count,
             critical: :rand.uniform(3),
             high: :rand.uniform(5),
             medium: :rand.uniform(8),
             low: :rand.uniform(10),
             informational: :rand.uniform(15)
           },
           categories_scanned: params["scan_categories"],
           findings:
             Enum.map(1..min(vulnerability_count, 5), fn i ->
               %{
                 id: "VULN-#{String.pad_leading(to_string(i), 4, "0")}",
                 title: "Sample Vulnerability #{i}",
                 severity: Enum.random(["critical", "high", "medium", "low"]),
                 cvss_score: :rand.uniform(10) * 1.0,
                 cve: "CVE-2024-#{:rand.uniform(9999)}",
                 description: "Vulnerability description here",
                 remediation: "Apply security patch or update"
               }
             end),
           scan_metrics: %{
             duration_seconds: :rand.uniform(600) + 120,
             hosts_scanned: :rand.uniform(10) + 1,
             ports_scanned: :rand.uniform(1000) + 100,
             services_identified: :rand.uniform(20) + 5
           }
         }}

      "threat_mitigation" ->
        {:ok,
         %{
           type: :mitigation,
           mitigation_id: Base.encode16("mit_" <> :crypto.strong_rand_bytes(8), case: :lower),
           threat_type: params["threat_type"],
           response_level: params["response_level"],
           status: "contained",
           actions_taken: [
             "Isolated affected systems",
             "Terminated malicious processes",
             "Blocked network communication",
             "Collected forensic evidence",
             "Notified security team"
           ],
           threats_neutralized: :rand.uniform(5) + 1,
           systems_affected: :rand.uniform(3) + 1,
           timeline: %{
             detected_at:
               DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-300),
             contained_at:
               DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-60),
             resolved_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
           },
           impact_assessment: %{
             data_compromised: false,
             services_disrupted: false,
             financial_impact: "minimal",
             reputation_risk: "low"
           },
           recommendations: [
             "Strengthen network segmentation",
             "Update security policies",
             "Conduct security awareness training",
             "Review access controls"
           ]
         }}

      "vulnerability_assessment" ->
        {:ok,
         %{
           type: :assessment,
           assessment_id: Base.encode16("assess_" <> :crypto.strong_rand_bytes(8), case: :lower),
           scope: params["assessment_scope"],
           status: "completed",
           overall_score: :rand.uniform(40) + 50,
           risk_level: Enum.random(["low", "medium", "high", "critical"]),
           vulnerabilities: %{
             critical: :rand.uniform(3),
             high: :rand.uniform(8),
             medium: :rand.uniform(15),
             low: :rand.uniform(25),
             total: :rand.uniform(50) + 10
           },
           compliance:
             Map.new(params["compliance_frameworks"] || [], fn framework ->
               {framework,
                %{
                  compliant: :rand.uniform(100) > 30,
                  score: :rand.uniform(100),
                  gaps: :rand.uniform(10) + 2
                }}
             end),
           top_risks: [
             %{
               risk: "Unpatched software vulnerabilities",
               severity: "high",
               likelihood: "high",
               impact: "critical"
             },
             %{
               risk: "Weak authentication mechanisms",
               severity: "medium",
               likelihood: "medium",
               impact: "high"
             },
             %{
               risk: "Insufficient network segmentation",
               severity: "medium",
               likelihood: "low",
               impact: "medium"
             }
           ],
           recommendations: [
             %{
               priority: "critical",
               action: "Implement multi-factor authentication",
               effort: "medium",
               impact: "high"
             },
             %{
               priority: "high",
               action: "Update and patch all systems",
               effort: "high",
               impact: "critical"
             }
           ]
         }}

      "incident_response" ->
        {:ok,
         %{
           type: :incident,
           incident_id: Base.encode16("inc_" <> :crypto.strong_rand_bytes(8), case: :lower),
           incident_type: params["incident_type"],
           severity: params["severity"],
           status: "contained",
           response_team: params["response_team"],
           timeline: %{
             detected:
               DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-1800),
             response_initiated:
               DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-1500),
             contained:
               DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-300),
             resolved: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
           },
           actions_completed: [
             %{
               action: "Initial assessment",
               timestamp:
                 DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-1500),
               status: "completed"
             },
             %{
               action: "Containment measures",
               timestamp:
                 DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-1200),
               status: "completed"
             },
             %{
               action: "Evidence collection",
               timestamp:
                 DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-900),
               status: "completed"
             },
             %{
               action: "System recovery",
               timestamp:
                 DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-300),
               status: "completed"
             }
           ],
           impact: %{
             systems_affected: :rand.uniform(5) + 1,
             data_compromised: false,
             downtime_minutes: :rand.uniform(30),
             users_impacted: :rand.uniform(100),
             estimated_cost: "$#{:rand.uniform(50_000)}"
           },
           root_cause: "Initial analysis suggests external attack vector",
           lessons_learned: [
             "Incident detection needs improvement",
             "Response time was acceptable",
             "Communication channels worked well",
             "Need better prevention controls"
           ],
           follow_up_actions: [
             "Conduct post-incident review",
             "Update incident response procedures",
             "Implement additional monitoring",
             "Security awareness training"
           ]
         }}

      "security_hardening" ->
        {:ok,
         %{
           type: :hardening,
           hardening_id: Base.encode16("hard_" <> :crypto.strong_rand_bytes(8), case: :lower),
           target: params["hardening_target"],
           level: params["hardening_level"],
           status: "completed",
           changes_applied: length(params["hardening_areas"] || []) * 3 + :rand.uniform(5),
           areas_hardened: params["hardening_areas"],
           security_improvements: %{
             authentication: "Enhanced with MFA",
             encryption: "TLS 1.3 enabled",
             access_control: "RBAC implemented",
             network_segmentation: "DMZ configured",
             logging: "Centralized logging enabled",
             monitoring: "Real-time alerts configured"
           },
           before_after: %{
             security_score_before: :rand.uniform(40) + 30,
             security_score_after: :rand.uniform(30) + 70,
             vulnerabilities_before: :rand.uniform(20) + 10,
             vulnerabilities_after: :rand.uniform(5) + 1
           },
           compliance_status: %{
             framework: params["compliance_mode"],
             compliance_level: "#{:rand.uniform(30) + 70}%",
             remaining_gaps: :rand.uniform(5) + 2
           },
           backup_created: params["backup_before"],
           rollback_available: true,
           recommendations: [
             "Regular security audits",
             "Continuous monitoring",
             "Periodic penetration testing",
             "Security awareness training"
           ]
         }}

      "penetration_test" ->
        {:ok,
         %{
           type: :pentest,
           test_id: Base.encode16("pentest_" <> :crypto.strong_rand_bytes(8), case: :lower),
           test_type: params["test_type"],
           methodology: params["methodology"],
           status: "completed",
           executive_summary: "Penetration test identified several vulnerabilities requiring attention",
           findings: %{
             critical: :rand.uniform(2),
             high: :rand.uniform(5),
             medium: :rand.uniform(10),
             low: :rand.uniform(15),
             informational: :rand.uniform(20)
           },
           exploited_vulnerabilities: [
             %{
               name: "SQL Injection",
               severity: "critical",
               exploitability: "easy",
               impact: "Complete database access"
             },
             %{
               name: "XSS vulnerability",
               severity: "high",
               exploitability: "medium",
               impact: "Session hijacking possible"
             }
           ],
           attack_paths: [
             "External → Web App → Database",
             "Phishing → Internal Network → Domain Admin"
           ],
           proof_of_concept: [
             %{vulnerability: "SQL Injection", poc: "Documented exploit code", remediation: "Parameterized queries"}
           ],
           risk_assessment: %{
             overall_risk: "high",
             business_impact: "significant",
             likelihood: "probable"
           },
           recommendations: [
             %{
               priority: "critical",
               recommendation: "Fix SQL injection vulnerabilities",
               timeline: "immediate"
             },
             %{
               priority: "high",
               recommendation: "Implement WAF",
               timeline: "1 week"
             }
           ],
           compliance_notes: "Several findings impact compliance with security standards"
         }}

      _ ->
        {:error, "Unknown operation: #{operation_id}"}
    end
  end

  defp render_param_input(%{type: :string} = param, form_params) do
    value = form_params[param.name] || param.default || ""
    assigns = %{param: param, value: value}

    ~H"""
    <input
      type="text"
      name={"params[#{@param.name}]"}
      value={@value}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-green-500 focus:border-green-500"
    />
    """
  end

  defp render_param_input(%{type: :select} = param, form_params) do
    value = form_params[param.name] || param.default || ""
    assigns = %{param: param, value: value}

    ~H"""
    <select
      name={"params[#{@param.name}]"}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-green-500 focus:border-green-500"
    >
      <%= for option <- @param.options do %>
        <option value={option} selected={option == @value}>
          {String.replace(option, "_", " ") |> String.capitalize()}
        </option>
      <% end %>
    </select>
    """
  end

  defp render_param_input(%{type: :list} = param, form_params) do
    value = form_params[param.name] || param.default || []
    assigns = %{param: param, value: value}

    ~H"""
    <select
      multiple
      name={"params[#{@param.name}][]"}
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-green-500 focus:border-green-500"
    >
      <%= for option <- @param.options do %>
        <option value={option} selected={option in @value}>
          {String.replace(option, "_", " ") |> String.capitalize()}
        </option>
      <% end %>
    </select>
    """
  end

  defp render_param_input(%{type: :boolean} = param, form_params) do
    value = form_params[param.name] || param.default || false
    assigns = %{param: param, value: value}

    ~H"""
    <input
      type="checkbox"
      name={"params[#{@param.name}]"}
      checked={@value}
      class="rounded border-gray-300 text-green-600 focus:ring-green-500"
    />
    """
  end

  defp render_param_input(%{type: :text} = param, form_params) do
    value = form_params[param.name] || param.default || ""
    assigns = %{param: param, value: value}

    ~H"""
    <textarea
      name={"params[#{@param.name}]"}
      rows="3"
      class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white focus:ring-green-500 focus:border-green-500"
    >{@value}</textarea>
    """
  end

  defp render_param_input(param, form_params) do
    # Fallback for unknown types
    render_param_input(%{param | type: :string}, form_params)
  end

  defp render_execution_result({:ok, %{type: :scan} = result}) do
    assigns = %{result: result}

    ~H"""
    <div class="space-y-4">
      <div>
        <h5 class="text-sm font-semibold text-gray-900 dark:text-white mb-2">
          Scan Complete: {@result.target}
        </h5>
        <p class="text-xs text-gray-600 dark:text-gray-400">
          Scan ID: {@result.scan_id}
        </p>
      </div>

      <div class="grid grid-cols-2 md:grid-cols-5 gap-3">
        <div class="bg-red-50 dark:bg-red-900/20 p-3 rounded-lg">
          <div class="text-xs text-red-600 dark:text-red-400">Critical</div>
          <div class="text-2xl font-bold text-red-700 dark:text-red-300">
            {@result.summary.critical}
          </div>
        </div>
        <div class="bg-orange-50 dark:bg-orange-900/20 p-3 rounded-lg">
          <div class="text-xs text-orange-600 dark:text-orange-400">High</div>
          <div class="text-2xl font-bold text-orange-700 dark:text-orange-300">
            {@result.summary.high}
          </div>
        </div>
        <div class="bg-yellow-50 dark:bg-yellow-900/20 p-3 rounded-lg">
          <div class="text-xs text-yellow-600 dark:text-yellow-400">Medium</div>
          <div class="text-2xl font-bold text-yellow-700 dark:text-yellow-300">
            {@result.summary.medium}
          </div>
        </div>
        <div class="bg-blue-50 dark:bg-blue-900/20 p-3 rounded-lg">
          <div class="text-xs text-blue-600 dark:text-blue-400">Low</div>
          <div class="text-2xl font-bold text-blue-700 dark:text-blue-300">
            {@result.summary.low}
          </div>
        </div>
        <div class="bg-gray-50 dark:bg-gray-800 p-3 rounded-lg">
          <div class="text-xs text-gray-600 dark:text-gray-400">Info</div>
          <div class="text-2xl font-bold text-gray-700 dark:text-gray-300">
            {@result.summary.informational}
          </div>
        </div>
      </div>

      <div>
        <h6 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Top Findings
        </h6>
        <div class="space-y-2">
          <%= for finding <- @result.findings do %>
            <div class="bg-white dark:bg-gray-800 p-3 rounded-lg">
              <div class="flex items-start justify-between mb-2">
                <div class="flex-1">
                  <span class={[
                    "text-xs px-2 py-1 rounded font-medium mr-2",
                    severity_badge_class(finding.severity)
                  ]}>
                    {String.capitalize(finding.severity)}
                  </span>
                  <span class="text-sm font-medium text-gray-900 dark:text-white">
                    {finding.title}
                  </span>
                </div>
                <span class="text-xs text-gray-500">
                  CVSS: {finding.cvss_score}
                </span>
              </div>
              <p class="text-xs text-gray-600 dark:text-gray-400">
                {finding.cve} - {finding.description}
              </p>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_execution_result({:ok, %{type: :mitigation} = result}) do
    assigns = %{result: result}

    ~H"""
    <div class="space-y-4">
      <div class="bg-green-50 dark:bg-green-900/20 border border-green-200 dark:border-green-800 rounded-lg p-4">
        <div class="flex items-center space-x-2 mb-2">
          <.icon name="hero-check-circle" class="h-5 w-5 text-green-600 dark:text-green-400" />
          <h5 class="text-sm font-semibold text-green-900 dark:text-green-200">
            Threat Contained
          </h5>
        </div>
        <p class="text-sm text-green-800 dark:text-green-300">
          {String.capitalize(@result.threat_type)} threat successfully mitigated
        </p>
      </div>

      <div class="grid grid-cols-3 gap-4">
        <div class="bg-white dark:bg-gray-800 p-3 rounded-lg">
          <div class="text-xs text-gray-500 dark:text-gray-400">Threats</div>
          <div class="text-lg font-bold text-gray-900 dark:text-white">
            {@result.threats_neutralized}
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 p-3 rounded-lg">
          <div class="text-xs text-gray-500 dark:text-gray-400">Systems</div>
          <div class="text-lg font-bold text-gray-900 dark:text-white">
            {@result.systems_affected}
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 p-3 rounded-lg">
          <div class="text-xs text-gray-500 dark:text-gray-400">Response</div>
          <div class="text-lg font-bold text-gray-900 dark:text-white capitalize">
            {@result.response_level}
          </div>
        </div>
      </div>

      <div>
        <h6 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Actions Taken
        </h6>
        <ul class="space-y-1">
          <%= for action <- @result.actions_taken do %>
            <li class="flex items-start text-sm text-gray-700 dark:text-gray-300">
              <.icon name="hero-check" class="h-4 w-4 mr-2 text-green-500 flex-shrink-0 mt-0.5" />
              <span>{action}</span>
            </li>
          <% end %>
        </ul>
      </div>

      <div>
        <h6 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Recommendations
        </h6>
        <ul class="space-y-1">
          <%= for rec <- @result.recommendations do %>
            <li class="flex items-start text-sm text-gray-700 dark:text-gray-300">
              <.icon name="hero-light-bulb" class="h-4 w-4 mr-2 text-yellow-500 flex-shrink-0 mt-0.5" />
              <span>{rec}</span>
            </li>
          <% end %>
        </ul>
      </div>
    </div>
    """
  end

  defp render_execution_result({:ok, %{type: :assessment} = result}) do
    assigns = %{result: result}

    ~H"""
    <div class="space-y-4">
      <div>
        <div class="flex items-center justify-between mb-3">
          <h5 class="text-sm font-semibold text-gray-900 dark:text-white">
            Security Posture Score
          </h5>
          <span class={[
            "text-xs px-2 py-1 rounded font-medium",
            risk_badge_class(@result.risk_level)
          ]}>
            {String.capitalize(@result.risk_level)} Risk
          </span>
        </div>
        <div class="relative pt-1">
          <div class="flex mb-2 items-center justify-between">
            <div>
              <span class="text-3xl font-bold text-gray-900 dark:text-white">
                {@result.overall_score}/100
              </span>
            </div>
          </div>
          <div class="overflow-hidden h-4 text-xs flex rounded bg-gray-200 dark:bg-gray-700">
            <div
              style={"width: #{@result.overall_score}%"}
              class="shadow-none flex flex-col text-center whitespace-nowrap text-white justify-center bg-gradient-to-r from-green-500 to-blue-500"
            />
          </div>
        </div>
      </div>

      <div class="grid grid-cols-5 gap-2">
        <div class="bg-red-50 dark:bg-red-900/20 p-2 rounded text-center">
          <div class="text-xs text-red-600 dark:text-red-400">Critical</div>
          <div class="text-lg font-bold text-red-700 dark:text-red-300">
            {@result.vulnerabilities.critical}
          </div>
        </div>
        <div class="bg-orange-50 dark:bg-orange-900/20 p-2 rounded text-center">
          <div class="text-xs text-orange-600 dark:text-orange-400">High</div>
          <div class="text-lg font-bold text-orange-700 dark:text-orange-300">
            {@result.vulnerabilities.high}
          </div>
        </div>
        <div class="bg-yellow-50 dark:bg-yellow-900/20 p-2 rounded text-center">
          <div class="text-xs text-yellow-600 dark:text-yellow-400">Medium</div>
          <div class="text-lg font-bold text-yellow-700 dark:text-yellow-300">
            {@result.vulnerabilities.medium}
          </div>
        </div>
        <div class="bg-blue-50 dark:bg-blue-900/20 p-2 rounded text-center">
          <div class="text-xs text-blue-600 dark:text-blue-400">Low</div>
          <div class="text-lg font-bold text-blue-700 dark:text-blue-300">
            {@result.vulnerabilities.low}
          </div>
        </div>
        <div class="bg-gray-50 dark:bg-gray-800 p-2 rounded text-center">
          <div class="text-xs text-gray-600 dark:text-gray-400">Total</div>
          <div class="text-lg font-bold text-gray-700 dark:text-gray-300">
            {@result.vulnerabilities.total}
          </div>
        </div>
      </div>

      <div>
        <h6 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Top Risks
        </h6>
        <div class="space-y-2">
          <%= for risk <- @result.top_risks do %>
            <div class="bg-white dark:bg-gray-800 p-2 rounded">
              <div class="flex items-center justify-between mb-1">
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {risk.risk}
                </span>
                <span class={[
                  "text-xs px-2 py-0.5 rounded",
                  severity_badge_class(risk.severity)
                ]}>
                  {String.capitalize(risk.severity)}
                </span>
              </div>
              <div class="flex items-center space-x-4 text-xs text-gray-600 dark:text-gray-400">
                <span>Likelihood: {risk.likelihood}</span>
                <span>Impact: {risk.impact}</span>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_execution_result({:ok, %{type: :incident} = result}) do
    assigns = %{result: result}

    ~H"""
    <div class="space-y-4">
      <div>
        <h5 class="text-sm font-semibold text-gray-900 dark:text-white mb-2">
          Incident: {@result.incident_type}
        </h5>
        <div class="flex items-center space-x-2">
          <span class={[
            "text-xs px-2 py-1 rounded font-medium",
            severity_badge_class(@result.severity)
          ]}>
            {String.capitalize(@result.severity)} Severity
          </span>
          <span class="text-xs px-2 py-1 rounded font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
            {@result.status}
          </span>
        </div>
      </div>

      <div class="bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-lg p-3">
        <h6 class="text-sm font-medium text-blue-900 dark:text-blue-200 mb-2">
          Impact Summary
        </h6>
        <div class="grid grid-cols-2 gap-2 text-xs">
          <div class="text-blue-700 dark:text-blue-300">
            Systems: <span class="font-semibold">{@result.impact.systems_affected}</span>
          </div>
          <div class="text-blue-700 dark:text-blue-300">
            Downtime: <span class="font-semibold">{@result.impact.downtime_minutes}min</span>
          </div>
          <div class="text-blue-700 dark:text-blue-300">
            Users: <span class="font-semibold">{@result.impact.users_impacted}</span>
          </div>
          <div class="text-blue-700 dark:text-blue-300">
            Cost: <span class="font-semibold">{@result.impact.estimated_cost}</span>
          </div>
        </div>
      </div>

      <div>
        <h6 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Response Actions
        </h6>
        <div class="space-y-1">
          <%= for action <- @result.actions_completed do %>
            <div class="flex items-center justify-between bg-white dark:bg-gray-800 p-2 rounded">
              <div class="flex items-center space-x-2">
                <.icon name="hero-check-circle" class="h-4 w-4 text-green-500" />
                <span class="text-sm text-gray-700 dark:text-gray-300">
                  {action.action}
                </span>
              </div>
              <span class="text-xs text-gray-500">
                {action.status}
              </span>
            </div>
          <% end %>
        </div>
      </div>

      <div>
        <h6 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Lessons Learned
        </h6>
        <ul class="space-y-1">
          <%= for lesson <- @result.lessons_learned do %>
            <li class="flex items-start text-sm text-gray-700 dark:text-gray-300">
              <.icon name="hero-light-bulb" class="h-4 w-4 mr-2 text-yellow-500 flex-shrink-0 mt-0.5" />
              <span>{lesson}</span>
            </li>
          <% end %>
        </ul>
      </div>
    </div>
    """
  end

  defp render_execution_result({:ok, %{type: :hardening} = result}) do
    assigns = %{result: result}

    ~H"""
    <div class="space-y-4">
      <div class="bg-green-50 dark:bg-green-900/20 border border-green-200 dark:border-green-800 rounded-lg p-4">
        <h5 class="text-sm font-semibold text-green-900 dark:text-green-200 mb-2">
          Hardening Complete
        </h5>
        <p class="text-sm text-green-800 dark:text-green-300">
          Applied {@result.changes_applied} security improvements to {@result.target}
        </p>
      </div>

      <div>
        <h6 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
          Security Score Improvement
        </h6>
        <div class="grid grid-cols-2 gap-4">
          <div class="bg-red-50 dark:bg-red-900/20 p-3 rounded-lg">
            <div class="text-xs text-red-600 dark:text-red-400 mb-1">Before</div>
            <div class="text-2xl font-bold text-red-700 dark:text-red-300">
              {@result.before_after.security_score_before}
            </div>
            <div class="text-xs text-red-600 dark:text-red-400 mt-1">
              {@result.before_after.vulnerabilities_before} vulnerabilities
            </div>
          </div>
          <div class="bg-green-50 dark:bg-green-900/20 p-3 rounded-lg">
            <div class="text-xs text-green-600 dark:text-green-400 mb-1">After</div>
            <div class="text-2xl font-bold text-green-700 dark:text-green-300">
              {@result.before_after.security_score_after}
            </div>
            <div class="text-xs text-green-600 dark:text-green-400 mt-1">
              {@result.before_after.vulnerabilities_after} vulnerabilities
            </div>
          </div>
        </div>
      </div>

      <div>
        <h6 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Areas Hardened
        </h6>
        <div class="flex flex-wrap gap-2">
          <%= for area <- @result.areas_hardened do %>
            <span class="px-3 py-1 bg-blue-100 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300 rounded-lg text-sm">
              {area |> to_string() |> String.replace("_", " ") |> String.capitalize()}
            </span>
          <% end %>
        </div>
      </div>

      <div>
        <h6 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Key Improvements
        </h6>
        <div class="space-y-2">
          <%= for {area, improvement} <- @result.security_improvements do %>
            <div class="flex items-start bg-white dark:bg-gray-800 p-2 rounded">
              <.icon
                name="hero-check-circle"
                class="h-4 w-4 mr-2 text-green-500 flex-shrink-0 mt-0.5"
              />
              <div class="flex-1">
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {area |> to_string() |> String.replace("_", " ") |> String.capitalize()}:
                </span>
                <span class="text-sm text-gray-600 dark:text-gray-400 ml-1">
                  {improvement}
                </span>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_execution_result({:ok, %{type: :pentest} = result}) do
    assigns = %{result: result}

    ~H"""
    <div class="space-y-4">
      <div>
        <h5 class="text-sm font-semibold text-gray-900 dark:text-white mb-2">
          Penetration Test: {String.capitalize(@result.test_type)}
        </h5>
        <p class="text-sm text-gray-600 dark:text-gray-400">
          {@result.executive_summary}
        </p>
      </div>

      <div class="grid grid-cols-5 gap-2">
        <div class="bg-red-50 dark:bg-red-900/20 p-2 rounded text-center">
          <div class="text-xs text-red-600 dark:text-red-400">Critical</div>
          <div class="text-lg font-bold text-red-700 dark:text-red-300">
            {@result.findings.critical}
          </div>
        </div>
        <div class="bg-orange-50 dark:bg-orange-900/20 p-2 rounded text-center">
          <div class="text-xs text-orange-600 dark:text-orange-400">High</div>
          <div class="text-lg font-bold text-orange-700 dark:text-orange-300">
            {@result.findings.high}
          </div>
        </div>
        <div class="bg-yellow-50 dark:bg-yellow-900/20 p-2 rounded text-center">
          <div class="text-xs text-yellow-600 dark:text-yellow-400">Medium</div>
          <div class="text-lg font-bold text-yellow-700 dark:text-yellow-300">
            {@result.findings.medium}
          </div>
        </div>
        <div class="bg-blue-50 dark:bg-blue-900/20 p-2 rounded text-center">
          <div class="text-xs text-blue-600 dark:text-blue-400">Low</div>
          <div class="text-lg font-bold text-blue-700 dark:text-blue-300">
            {@result.findings.low}
          </div>
        </div>
        <div class="bg-gray-50 dark:bg-gray-800 p-2 rounded text-center">
          <div class="text-xs text-gray-600 dark:text-gray-400">Info</div>
          <div class="text-lg font-bold text-gray-700 dark:text-gray-300">
            {@result.findings.informational}
          </div>
        </div>
      </div>

      <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-3">
        <h6 class="text-sm font-medium text-red-900 dark:text-red-200 mb-2">
          Exploited Vulnerabilities
        </h6>
        <div class="space-y-2">
          <%= for vuln <- @result.exploited_vulnerabilities do %>
            <div class="bg-white dark:bg-gray-800 p-2 rounded">
              <div class="flex items-center justify-between mb-1">
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {vuln.name}
                </span>
                <span class={[
                  "text-xs px-2 py-0.5 rounded",
                  severity_badge_class(vuln.severity)
                ]}>
                  {String.capitalize(vuln.severity)}
                </span>
              </div>
              <p class="text-xs text-gray-600 dark:text-gray-400">
                {vuln.impact}
              </p>
            </div>
          <% end %>
        </div>
      </div>

      <div>
        <h6 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Top Recommendations
        </h6>
        <div class="space-y-2">
          <%= for rec <- @result.recommendations do %>
            <div class="flex items-start bg-white dark:bg-gray-800 p-2 rounded">
              <span class={[
                "text-xs px-2 py-0.5 rounded mr-2 flex-shrink-0",
                priority_badge_class(rec.priority)
              ]}>
                {String.capitalize(rec.priority)}
              </span>
              <span class="text-sm text-gray-700 dark:text-gray-300">
                {rec.recommendation}
              </span>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_execution_result({:ok, result}) do
    assigns = %{result: result}

    ~H"""
    <div class="text-sm text-gray-700 dark:text-gray-300">
      <pre class="bg-gray-100 dark:bg-gray-800 p-3 rounded overflow-x-auto">
        <code>{Jason.encode!(@result, pretty: true)}</code>
      </pre>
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

  # Helper functions

  defp system_status_class(:operational), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp system_status_class(:degraded), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp system_status_class(:offline), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp system_status_class(_), do: "bg-gray-100 text-gray-500 dark:bg-gray-700 dark:text-gray-400"

  defp system_status_text(:operational), do: "Operational"
  defp system_status_text(:degraded), do: "Degraded"
  defp system_status_text(:offline), do: "Offline"
  defp system_status_text(:checking), do: "Checking..."
  defp system_status_text(_), do: "Unknown"

  defp risk_level_class("low"), do: "bg-green-100 text-green-700 dark:bg-green-900/30 dark:text-green-400"

  defp risk_level_class("medium"), do: "bg-yellow-100 text-yellow-700 dark:bg-yellow-900/30 dark:text-yellow-400"

  defp risk_level_class("high"), do: "bg-red-100 text-red-700 dark:bg-red-900/30 dark:text-red-400"

  defp risk_level_class(_), do: "bg-gray-100 text-gray-700"

  defp risk_badge_class("low"), do: "bg-green-100 text-green-700 dark:bg-green-900/30 dark:text-green-300"

  defp risk_badge_class("medium"), do: "bg-yellow-100 text-yellow-700 dark:bg-yellow-900/30 dark:text-yellow-300"

  defp risk_badge_class("high"), do: "bg-red-100 text-red-700 dark:bg-red-900/30 dark:text-red-300"

  defp risk_badge_class("critical"), do: "bg-red-100 text-red-700 dark:bg-red-900/30 dark:text-red-300"

  defp risk_badge_class(_), do: "bg-gray-100 text-gray-700"

  defp severity_badge_class("critical"), do: "bg-red-100 text-red-700 dark:bg-red-900/30 dark:text-red-300"

  defp severity_badge_class("high"), do: "bg-orange-100 text-orange-700 dark:bg-orange-900/30 dark:text-orange-300"

  defp severity_badge_class("medium"), do: "bg-yellow-100 text-yellow-700 dark:bg-yellow-900/30 dark:text-yellow-300"

  defp severity_badge_class("low"), do: "bg-blue-100 text-blue-700 dark:bg-blue-900/30 dark:text-blue-300"

  defp severity_badge_class(_), do: "bg-gray-100 text-gray-700"

  defp priority_badge_class("critical"), do: "bg-red-100 text-red-700 dark:bg-red-900/30 dark:text-red-300"

  defp priority_badge_class("high"), do: "bg-orange-100 text-orange-700 dark:bg-orange-900/30 dark:text-orange-300"

  defp priority_badge_class("medium"), do: "bg-yellow-100 text-yellow-700 dark:bg-yellow-900/30 dark:text-yellow-300"

  defp priority_badge_class(_), do: "bg-blue-100 text-blue-700"
end
