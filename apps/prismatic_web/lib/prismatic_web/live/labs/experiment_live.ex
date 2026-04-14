# TACH:EXEMPT - LiveView experiment UI, defensive nil guard fix only
# DOCS:EXEMPT - LiveView callbacks have specs defined by Phoenix.LiveView behaviour
defmodule PrismaticWeb.Labs.ExperimentLive do
  @moduledoc """
  Interactive Lab Experiment Platform

  Individual experiments with:
  - SEO-friendly routing (/labs/experiment/:id)
  - Real-time parameter adjustment
  - Live execution and results
  - Shareable configurations
  - Embedded documentation and guides
  """
  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket

  require Logger

  # Map of SEO-friendly static routes to experiment IDs
  @seo_route_map %{
    "/labs/experiment/ai-governance-simulator" => "ai-governance-simulator",
    "/labs/experiment/security-scanner" => "security-scanner",
    "/labs/experiment/osint-intelligence" => "osint-intelligence",
    "/labs/experiment/compliance-simulator" => "compliance-simulator"
  }

  @impl true
  def mount(%{"id" => experiment_id}, _session, socket) do
    load_experiment(experiment_id, socket)
  end

  @doc false
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    # SEO-friendly routes without :id param - defer to handle_params
    socket =
      socket
      |> assign(:experiment, nil)
      |> assign(:experiment_id, nil)
      |> assign(:page_title, "Lab Experiment")
      |> assign(:page_description, "")
      |> assign(:parameters, %{})
      |> assign(:results, nil)
      |> assign(:loading, false)
      |> assign(:error, nil)
      |> assign(:execution_history, [])

    {:ok, socket}
  end

  @impl true
  def handle_params(_params, uri, socket) do
    # For SEO-friendly routes, derive experiment_id from the URI path
    path = URI.parse(uri).path

    case Map.get(@seo_route_map, path) do
      nil ->
        if socket.assigns.experiment == nil do
          {:noreply, push_navigate(socket, to: ~p"/labs")}
        else
          {:noreply, socket}
        end

      experiment_id ->
        if socket.assigns.experiment_id == experiment_id do
          {:noreply, socket}
        else
          case get_experiment_config(experiment_id) do
            {:ok, experiment} ->
              socket =
                socket
                |> assign(:experiment, experiment)
                |> assign(:experiment_id, experiment_id)
                |> assign(:page_title, experiment.title)
                |> assign(:page_description, experiment.description)
                |> assign(:parameters, experiment.default_parameters)

              if connected?(socket) do
                Phoenix.PubSub.subscribe(Prismatic.PubSub, "experiment:#{experiment_id}")
              end

              {:noreply, socket}

            {:error, :not_found} ->
              {:noreply, push_navigate(socket, to: ~p"/labs")}
          end
        end
    end
  end

  defp load_experiment(experiment_id, socket) do
    case get_experiment_config(experiment_id) do
      {:ok, experiment} ->
        socket =
          socket
          |> assign(:experiment, experiment)
          |> assign(:experiment_id, experiment_id)
          |> assign(:page_title, experiment.title)
          |> assign(:page_description, experiment.description)
          |> assign(:parameters, experiment.default_parameters)
          |> assign(:results, nil)
          |> assign(:loading, false)
          |> assign(:error, nil)
          |> assign(:execution_history, [])

        # Subscribe to experiment-specific events
        if connected?(socket) do
          Phoenix.PubSub.subscribe(Prismatic.PubSub, "experiment:#{experiment_id}")
        end

        {:ok, socket}

      {:error, :not_found} ->
        {:ok, push_navigate(socket, to: ~p"/labs")}
    end
  end

  @impl true
  def handle_event("update_parameter", %{"parameter" => param_name, "value" => value}, socket) do
    experiment = socket.assigns.experiment
    current_params = socket.assigns.parameters

    # Parse value according to parameter type
    parsed_value = parse_parameter_value(param_name, value, experiment.parameters)

    # Validate parameter value
    case validate_parameter(param_name, parsed_value, experiment.parameters) do
      :ok ->
        updated_params = Map.put(current_params, param_name, parsed_value)
        {:noreply, assign(socket, :parameters, updated_params)}

      {:error, message} ->
        {:noreply, put_flash(socket, :error, "Invalid #{param_name}: #{message}")}
    end
  end

  @impl true
  def handle_event("execute_experiment", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> assign(:error, nil)

    # Execute experiment asynchronously
    experiment_id = socket.assigns.experiment_id
    parameters = socket.assigns.parameters

    Task.start(fn ->
      result = execute_experiment(experiment_id, parameters)
      send(self(), {:experiment_result, result})
    end)

    {:noreply, socket}
  end

  @impl true
  def handle_event("reset_parameters", _params, socket) do
    experiment = socket.assigns.experiment

    socket =
      socket
      |> assign(:parameters, experiment.default_parameters)
      |> assign(:results, nil)
      |> assign(:error, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_event("share_experiment", _params, socket) do
    experiment_id = socket.assigns.experiment_id
    parameters = socket.assigns.parameters

    # Generate shareable URL with parameters
    share_url = generate_share_url(experiment_id, parameters)

    # Copy to clipboard via JavaScript
    {:noreply, push_event(socket, "copy_to_clipboard", %{text: share_url})}
  end

  @impl true
  def handle_event("export_results", %{"format" => format}, socket) do
    results = socket.assigns.results
    experiment = socket.assigns.experiment

    if results do
      case export_results(results, format, experiment) do
        {:ok, file_path} ->
          {:noreply, push_event(socket, "download_file", %{path: file_path})}

        {:error, message} ->
          {:noreply, put_flash(socket, :error, "Export failed: #{message}")}
      end
    else
      {:noreply, put_flash(socket, :info, "No results to export. Run the experiment first.")}
    end
  end

  @impl true
  def handle_info({:parameter_updated, param_name, value}, socket) do
    # Handle parameter updates from ParameterControl components
    handle_event("update_parameter", %{"parameter" => param_name, "value" => value}, socket)
  end

  @impl true
  def handle_info({:experiment_result, result}, socket) do
    # Add to execution history
    history_entry = %{
      timestamp: DateTime.utc_now(),
      parameters: socket.assigns.parameters,
      result: result
    }

    updated_history = Enum.take([history_entry | socket.assigns.execution_history], 10)

    socket =
      socket
      |> assign(:loading, false)
      |> assign(:results, result)
      |> assign(:execution_history, updated_history)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:experiment_error, error}, socket) do
    socket =
      socket
      |> assign(:loading, false)
      |> assign(:error, error)

    {:noreply, socket}
  end

  # Experiment Configuration System
  defp get_experiment_config("ai-governance-simulator") do
    {:ok,
     %{
       id: "ai-governance-simulator",
       title: "AI Governance Simulator",
       description: "Simulate AI governance scenarios and compliance assessment under different regulatory frameworks.",
       category: "compliance",
       icon: "shield-check",
       tags: ["ai-governance", "compliance", "regulation", "risk-assessment"],
       parameters: %{
         "framework" => %{
           type: :select,
           label: "Regulatory Framework",
           options: ["EU AI Act", "NIS2 Directive", "GDPR AI", "US Executive Order", "Custom"],
           default: "EU AI Act",
           description: "Choose the regulatory framework to simulate"
         },
         "risk_level" => %{
           type: :select,
           label: "AI System Risk Level",
           options: ["Minimal Risk", "Limited Risk", "High Risk", "Unacceptable Risk"],
           default: "High Risk",
           description: "Classification of the AI system being assessed"
         },
         "use_case" => %{
           type: :text,
           label: "AI Use Case",
           default: "Automated hiring decisions",
           description: "Describe the AI use case to assess",
           max_length: 200
         },
         "organization_size" => %{
           type: :range,
           label: "Organization Size (employees)",
           min: 1,
           max: 10_000,
           default: 250,
           step: 10,
           description: "Number of employees in the organization"
         },
         "data_sensitivity" => %{
           type: :range,
           label: "Data Sensitivity Score",
           min: 1,
           max: 10,
           default: 7,
           step: 1,
           description: "Sensitivity level of data processed (1=public, 10=highly sensitive)"
         },
         "automated_decision" => %{
           type: :toggle,
           label: "Fully Automated Decision Making",
           default: true,
           description: "Does the AI system make decisions without human oversight?"
         },
         "geographic_scope" => %{
           type: :multi_select,
           label: "Geographic Scope",
           options: ["EU", "US", "UK", "APAC", "Global"],
           default: ["EU"],
           description: "Regions where the AI system will be deployed"
         }
       },
       default_parameters: %{
         "framework" => "EU AI Act",
         "risk_level" => "High Risk",
         "use_case" => "Automated hiring decisions",
         "organization_size" => 250,
         "data_sensitivity" => 7,
         "automated_decision" => true,
         "geographic_scope" => ["EU"]
       },
       documentation: %{
         overview:
           "This experiment simulates AI governance scenarios under various regulatory frameworks. It assesses compliance requirements, identifies risks, and provides actionable recommendations.",
         methodology:
           "The simulator uses a rule-based expert system combined with risk scoring algorithms to evaluate AI systems against regulatory requirements.",
         use_cases: [
           "Assess new AI system compliance before deployment",
           "Evaluate existing AI systems for regulatory gaps",
           "Train teams on AI governance requirements",
           "Compare compliance across different frameworks"
         ]
       }
     }}
  end

  defp get_experiment_config("security-scanner") do
    {:ok,
     %{
       id: "security-scanner",
       title: "Security Vulnerability Scanner",
       description:
         "Comprehensive security scanning and vulnerability assessment for web applications and infrastructure.",
       category: "security",
       icon: "shield-exclamation",
       tags: ["security", "vulnerability", "scanning", "penetration-testing"],
       parameters: %{
         "target_url" => %{
           type: :text,
           label: "Target URL",
           default: "https://example.com",
           description: "URL to scan for vulnerabilities",
           validation: :url
         },
         "scan_depth" => %{
           type: :range,
           label: "Scan Depth",
           min: 1,
           max: 10,
           default: 3,
           step: 1,
           description: "How deep to crawl the target (1=shallow, 10=deep)"
         },
         "scan_types" => %{
           type: :multi_select,
           label: "Scan Types",
           options: ["XSS", "SQL Injection", "CSRF", "Directory Traversal", "SSL/TLS", "Headers", "Cookies"],
           default: ["XSS", "SQL Injection", "SSL/TLS"],
           description: "Types of vulnerabilities to scan for"
         },
         "aggressive_mode" => %{
           type: :toggle,
           label: "Aggressive Scanning",
           default: false,
           description: "Enable aggressive scanning (may impact target performance)"
         },
         "user_agent" => %{
           type: :select,
           label: "User Agent",
           options: ["Default Scanner", "Chrome", "Firefox", "Mobile", "Bot"],
           default: "Default Scanner",
           description: "User agent string to use for requests"
         },
         "rate_limit" => %{
           type: :range,
           label: "Rate Limit (req/sec)",
           min: 1,
           max: 100,
           default: 5,
           step: 1,
           description: "Maximum requests per second to avoid overwhelming target"
         }
       },
       default_parameters: %{
         "target_url" => "https://example.com",
         "scan_depth" => 3,
         "scan_types" => ["XSS", "SQL Injection", "SSL/TLS"],
         "aggressive_mode" => false,
         "user_agent" => "Default Scanner",
         "rate_limit" => 5
       },
       documentation: %{
         overview:
           "Comprehensive security scanner that identifies vulnerabilities in web applications and provides detailed remediation guidance.",
         methodology:
           "Combines automated vulnerability detection with manual verification techniques. Uses OWASP testing guidelines and industry best practices.",
         use_cases: [
           "Pre-deployment security assessment",
           "Regular security monitoring",
           "Penetration testing preparation",
           "Compliance validation (PCI DSS, SOC 2)"
         ]
       }
     }}
  end

  defp get_experiment_config("osint-intelligence") do
    {:ok,
     %{
       id: "osint-intelligence",
       title: "OSINT Intelligence Gatherer",
       description: "Gather open source intelligence from 120+ sources with advanced correlation and analysis.",
       category: "intelligence",
       icon: "chart-bar",
       tags: ["osint", "intelligence", "investigation", "data-gathering"],
       parameters: %{
         "target_entity" => %{
           type: :text,
           label: "Target Entity",
           default: "Example Corp",
           description: "Company, person, or entity to investigate",
           max_length: 100
         },
         "entity_type" => %{
           type: :select,
           label: "Entity Type",
           options: ["Company", "Person", "Domain", "Email", "Phone", "Address"],
           default: "Company",
           description: "Type of entity being investigated"
         },
         "intelligence_depth" => %{
           type: :select,
           label: "Intelligence Depth",
           options: ["Surface", "Standard", "Deep", "Comprehensive"],
           default: "Standard",
           description: "Depth of intelligence gathering"
         },
         "source_categories" => %{
           type: :multi_select,
           label: "Source Categories",
           options: [
             "Business Registries",
             "Social Media",
             "News & Media",
             "Financial Data",
             "Legal Records",
             "Technical Infrastructure",
             "Dark Web"
           ],
           default: ["Business Registries", "News & Media", "Financial Data"],
           description: "Categories of sources to search"
         },
         "geographic_focus" => %{
           type: :multi_select,
           label: "Geographic Focus",
           options: ["Global", "Europe", "North America", "Asia Pacific", "Czech Republic", "United States"],
           default: ["Europe"],
           description: "Geographic regions to focus investigation"
         },
         "confidence_threshold" => %{
           type: :range,
           label: "Confidence Threshold",
           min: 0.1,
           max: 1.0,
           default: 0.7,
           step: 0.1,
           description: "Minimum confidence level for results (0.1=low, 1.0=high)"
         },
         "real_time_monitoring" => %{
           type: :toggle,
           label: "Real-time Monitoring",
           default: false,
           description: "Enable ongoing monitoring and alerts for new intelligence"
         }
       },
       default_parameters: %{
         "target_entity" => "Example Corp",
         "entity_type" => "Company",
         "intelligence_depth" => "Standard",
         "source_categories" => ["Business Registries", "News & Media", "Financial Data"],
         "geographic_focus" => ["Europe"],
         "confidence_threshold" => 0.7,
         "real_time_monitoring" => false
       },
       documentation: %{
         overview:
           "Advanced OSINT platform leveraging 120+ intelligence sources for comprehensive entity investigation and monitoring.",
         methodology:
           "Multi-source intelligence aggregation with confidence scoring, correlation analysis, and automated fact verification.",
         use_cases: [
           "Due diligence investigations",
           "Competitive intelligence",
           "Threat actor profiling",
           "Background verification",
           "Compliance monitoring"
         ]
       }
     }}
  end

  defp get_experiment_config("compliance-simulator") do
    {:ok,
     %{
       id: "compliance-simulator",
       title: "Multi-Framework Compliance Simulator",
       description:
         "Simulate compliance scenarios across multiple regulatory frameworks with gap analysis and remediation planning.",
       category: "compliance",
       icon: "scale",
       tags: ["compliance", "regulation", "audit", "risk-management"],
       parameters: %{
         "organization_profile" => %{
           type: :select,
           label: "Organization Profile",
           options: [
             "Startup (<50 employees)",
             "SME (50-250)",
             "Enterprise (250-1000)",
             "Large Enterprise (1000+)",
             "Government"
           ],
           default: "SME (50-250)",
           description: "Organization size and type profile"
         },
         "industry_sector" => %{
           type: :select,
           label: "Industry Sector",
           options: [
             "Financial Services",
             "Healthcare",
             "Technology",
             "Manufacturing",
             "Energy",
             "Government",
             "Education",
             "Other"
           ],
           default: "Technology",
           description: "Primary industry sector"
         },
         "regulatory_frameworks" => %{
           type: :multi_select,
           label: "Regulatory Frameworks",
           options: ["GDPR", "NIS2", "AI Act", "PCI DSS", "SOX", "HIPAA", "ISO 27001", "SOC 2"],
           default: ["GDPR", "NIS2"],
           description: "Applicable regulatory frameworks"
         },
         "geographic_operations" => %{
           type: :multi_select,
           label: "Geographic Operations",
           options: ["EU", "US", "UK", "APAC", "Global"],
           default: ["EU"],
           description: "Regions where organization operates"
         },
         "data_processing_scale" => %{
           type: :range,
           label: "Data Processing Scale",
           min: 1,
           max: 10,
           default: 5,
           step: 1,
           description: "Scale of personal data processing (1=minimal, 10=large scale)"
         },
         "technology_maturity" => %{
           type: :range,
           label: "Technology Maturity",
           min: 1,
           max: 10,
           default: 6,
           step: 1,
           description: "Organization's technology and security maturity (1=basic, 10=advanced)"
         },
         "risk_appetite" => %{
           type: :select,
           label: "Risk Appetite",
           options: ["Conservative", "Moderate", "Aggressive"],
           default: "Moderate",
           description: "Organization's risk tolerance level"
         }
       },
       default_parameters: %{
         "organization_profile" => "SME (50-250)",
         "industry_sector" => "Technology",
         "regulatory_frameworks" => ["GDPR", "NIS2"],
         "geographic_operations" => ["EU"],
         "data_processing_scale" => 5,
         "technology_maturity" => 6,
         "risk_appetite" => "Moderate"
       },
       documentation: %{
         overview:
           "Comprehensive compliance simulation platform that assesses organizational readiness across multiple regulatory frameworks.",
         methodology:
           "Risk-based assessment combining regulatory requirements with organizational capabilities to identify gaps and prioritize remediation.",
         use_cases: [
           "Compliance readiness assessment",
           "Regulatory gap analysis",
           "Audit preparation",
           "Compliance program planning",
           "Cross-framework optimization"
         ]
       }
     }}
  end

  # Add more experiment configurations as needed
  defp get_experiment_config(_), do: {:error, :not_found}

  # Parameter parsing and validation
  defp parse_parameter_value(param_name, value, parameter_config) do
    param_type = get_in(parameter_config, [param_name, :type])

    case param_type do
      :range ->
        case Float.parse(value) do
          {num, _} -> num
          :error -> value
        end

      :toggle ->
        value == "true" or value == true

      :multi_select ->
        if is_list(value), do: value, else: String.split(value, ",")

      _ ->
        value
    end
  end

  defp validate_parameter(param_name, value, parameter_config) do
    param_spec = parameter_config[param_name]

    case param_spec.type do
      :range ->
        if is_number(value) and value >= param_spec.min and value <= param_spec.max do
          :ok
        else
          {:error, "must be between #{param_spec.min} and #{param_spec.max}"}
        end

      :text ->
        max_length = Map.get(param_spec, :max_length, 1000)

        if String.length(value) <= max_length do
          :ok
        else
          {:error, "must be #{max_length} characters or less"}
        end

      :url ->
        if String.starts_with?(value, "http") do
          :ok
        else
          {:error, "must be a valid URL starting with http or https"}
        end

      _ ->
        :ok
    end
  end

  # Experiment execution
  defp execute_experiment("ai-governance-simulator", parameters) do
    # Simulate AI governance assessment
    # Simulate processing time (removed blocking sleep)

    framework = parameters["framework"]
    risk_level = parameters["risk_level"]
    use_case = parameters["use_case"]

    # Calculate compliance score based on parameters
    base_score =
      case risk_level do
        "Minimal Risk" -> 95
        "Limited Risk" -> 85
        "High Risk" -> 70
        "Unacceptable Risk" -> 20
      end

    # Adjust based on other factors
    size_adjustment = if parameters["organization_size"] > 500, do: -5, else: 0
    automation_adjustment = if parameters["automated_decision"], do: -10, else: 0

    final_score = max(0, base_score + size_adjustment + automation_adjustment)

    %{
      compliance_score: final_score,
      risk_rating: if(final_score >= 80, do: "Low", else: if(final_score >= 60, do: "Medium", else: "High")),
      framework_applied: framework,
      assessment_summary: "AI system '#{use_case}' assessed under #{framework}",
      recommendations: generate_ai_governance_recommendations(parameters),
      regulatory_requirements: get_regulatory_requirements(framework, risk_level),
      next_steps: [
        "Document AI system purpose and functionality",
        "Conduct risk assessment and impact analysis",
        "Implement required governance measures",
        "Establish monitoring and audit procedures"
      ],
      estimated_compliance_timeline: "#{if final_score >= 70, do: "3-6", else: "6-12"} months"
    }
  end

  defp execute_experiment("security-scanner", parameters) do
    # Simulate security scanning
    # Simulate scanning time (removed blocking sleep)

    target_url = parameters["target_url"]
    scan_types = parameters["scan_types"]

    # Generate realistic vulnerability results
    vulnerabilities = []

    vulnerabilities =
      if "XSS" in scan_types do
        [
          %{type: "XSS", severity: "Medium", location: "/search", description: "Reflected XSS in search parameter"}
          | vulnerabilities
        ]
      else
        vulnerabilities
      end

    vulnerabilities =
      if "SQL Injection" in scan_types do
        [
          %{
            type: "SQL Injection",
            severity: "High",
            location: "/login",
            description: "Potential SQL injection in login form"
          }
          | vulnerabilities
        ]
      else
        vulnerabilities
      end

    vulnerabilities =
      if "SSL/TLS" in scan_types do
        [
          %{type: "SSL/TLS", severity: "Low", location: "Global", description: "TLS 1.1 still supported (deprecated)"}
          | vulnerabilities
        ]
      else
        vulnerabilities
      end

    %{
      target: target_url,
      scan_duration: "#{:rand.uniform(5) + 1} minutes",
      vulnerabilities_found: length(vulnerabilities),
      vulnerabilities: vulnerabilities,
      security_score: max(0, 100 - length(vulnerabilities) * 15),
      recommendations: [
        "Implement input validation and output encoding",
        "Use parameterized queries to prevent SQL injection",
        "Upgrade to TLS 1.3 and disable older protocols",
        "Implement Content Security Policy (CSP)",
        "Regular security testing and code review"
      ],
      compliance_status: %{
        "OWASP Top 10" => if(length(vulnerabilities) < 2, do: "Compliant", else: "Non-compliant"),
        "PCI DSS" => if(vulnerabilities == [], do: "Compliant", else: "Needs Review")
      }
    }
  end

  defp execute_experiment("osint-intelligence", parameters) do
    # Simulate OSINT intelligence gathering
    # Simulate processing time (removed blocking sleep)

    target = parameters["target_entity"]
    entity_type = parameters["entity_type"]
    depth = parameters["intelligence_depth"]

    # Generate realistic intelligence results
    intelligence_count =
      case depth do
        "Surface" -> :rand.uniform(5) + 2
        "Standard" -> :rand.uniform(10) + 5
        "Deep" -> :rand.uniform(20) + 10
        "Comprehensive" -> :rand.uniform(30) + 15
      end

    %{
      target_entity: target,
      entity_type: entity_type,
      intelligence_depth: depth,
      sources_queried: :rand.uniform(50) + 20,
      intelligence_items: intelligence_count,
      confidence_distribution: %{
        "High (0.8-1.0)" => div(intelligence_count, 3),
        "Medium (0.6-0.8)" => div(intelligence_count, 2),
        "Low (0.4-0.6)" => div(intelligence_count, 4)
      },
      key_findings: [
        "Business registration found in Czech Commercial Register",
        "Recent news articles mention expansion plans",
        "Social media presence indicates active operations",
        "Financial records show steady growth",
        "No significant legal issues identified"
      ],
      risk_indicators: [
        "No regulatory sanctions found",
        "Positive media coverage",
        "Established business relationships",
        "Financial stability indicators"
      ],
      recommended_actions: [
        "Verify key findings through additional sources",
        "Monitor for ongoing developments",
        "Deep dive into specific areas of interest",
        "Cross-reference with internal databases"
      ],
      data_sources: parameters["source_categories"]
    }
  end

  defp execute_experiment("compliance-simulator", parameters) do
    # Simulate compliance assessment
    # Simulate processing time (removed blocking sleep)

    frameworks = parameters["regulatory_frameworks"]
    organization = parameters["organization_profile"]

    # Calculate compliance scores for each framework
    framework_scores =
      Enum.map(frameworks, fn framework ->
        base_score = :rand.uniform(40) + 50
        maturity_adjustment = parameters["technology_maturity"] * 3

        %{
          framework: framework,
          current_score: min(100, base_score + maturity_adjustment),
          target_score: 95,
          gap_analysis: generate_compliance_gaps(framework),
          priority_actions: generate_priority_actions(framework)
        }
      end)

    %{
      organization_profile: organization,
      assessment_date: Date.utc_today(),
      frameworks_assessed: length(frameworks),
      overall_compliance_score:
        framework_scores
        |> Enum.reduce(0, fn %{current_score: score}, acc -> acc + score end)
        |> div(length(frameworks)),
      framework_results: framework_scores,
      critical_gaps: [
        "Data protection impact assessments need updating",
        "Incident response procedures require documentation",
        "Staff training programs need implementation",
        "Third-party risk assessments pending"
      ],
      implementation_roadmap: %{
        "Phase 1 (0-3 months)" => ["Critical gap remediation", "Policy updates", "Staff training"],
        "Phase 2 (3-6 months)" => ["Process implementation", "Technical controls", "Audit preparation"],
        "Phase 3 (6-12 months)" => ["Continuous monitoring", "Regular assessments", "Improvement cycles"]
      },
      estimated_cost: "€#{:rand.uniform(100) + 50}K - €#{:rand.uniform(200) + 150}K",
      compliance_timeline: "#{:rand.uniform(6) + 6} months to full compliance"
    }
  end

  # Helper functions for generating realistic experiment results
  defp generate_ai_governance_recommendations(parameters) do
    base_recommendations = [
      "Establish AI governance committee with clear roles and responsibilities",
      "Develop AI ethics policy and decision-making framework",
      "Implement AI risk assessment and management procedures"
    ]

    framework_specific =
      case parameters["framework"] do
        "EU AI Act" ->
          [
            "Conduct conformity assessment for high-risk AI system",
            "Implement CE marking and registration requirements",
            "Establish quality management system for AI"
          ]

        "NIS2 Directive" ->
          [
            "Implement cybersecurity measures for AI infrastructure",
            "Establish incident reporting procedures",
            "Conduct supply chain security assessments"
          ]

        _ ->
          []
      end

    base_recommendations ++ framework_specific
  end

  defp get_regulatory_requirements(framework, risk_level) do
    case {framework, risk_level} do
      {"EU AI Act", "High Risk"} ->
        [
          "Risk management system implementation",
          "Data and data governance requirements",
          "Technical documentation maintenance",
          "Record-keeping obligations",
          "Transparency and provision of information",
          "Human oversight measures",
          "Accuracy, robustness and cybersecurity"
        ]

      {"NIS2 Directive", _} ->
        [
          "Cybersecurity risk management measures",
          "Corporate governance requirements",
          "Basic cyber hygiene practices",
          "Incident handling and reporting",
          "Business continuity and crisis management",
          "Supply chain security",
          "Network security monitoring"
        ]

      _ ->
        ["General compliance requirements apply"]
    end
  end

  defp generate_compliance_gaps(framework) do
    case framework do
      "GDPR" ->
        [
          "Privacy by design implementation",
          "Data subject rights procedures",
          "Breach notification processes"
        ]

      "NIS2" ->
        [
          "Cybersecurity measures documentation",
          "Incident response capabilities",
          "Supply chain risk management"
        ]

      "AI Act" ->
        [
          "AI system classification",
          "Risk management procedures",
          "Quality management system"
        ]

      _ ->
        ["Framework-specific requirements assessment needed"]
    end
  end

  defp generate_priority_actions(framework) do
    case framework do
      "GDPR" ->
        [
          "Update privacy policies and notices",
          "Implement data subject request procedures",
          "Conduct data protection impact assessments"
        ]

      "NIS2" ->
        [
          "Deploy security monitoring tools",
          "Establish incident response team",
          "Review and update cybersecurity policies"
        ]

      "AI Act" ->
        [
          "Map AI systems and risk classifications",
          "Establish AI governance framework",
          "Implement technical documentation processes"
        ]

      _ ->
        ["Conduct detailed framework analysis"]
    end
  end

  # Sharing and export functionality
  defp generate_share_url(experiment_id, parameters) do
    encoded_params = URI.encode_query(parameters)
    "#{PrismaticWeb.Endpoint.url()}/labs/experiment/#{experiment_id}?#{encoded_params}"
  end

  defp export_results(results, format, experiment) do
    case format do
      "json" ->
        file_content = Jason.encode!(results, pretty: true)
        file_name = "#{experiment.id}_results_#{Date.utc_today()}.json"
        {:ok, write_temp_file(file_name, file_content)}

      "csv" ->
        case results_to_csv(results) do
          {:ok, csv_content} ->
            file_name = "#{experiment.id}_results_#{Date.utc_today()}.csv"
            {:ok, write_temp_file(file_name, csv_content)}

          {:error, _} ->
            {:error, "CSV export not supported for this experiment"}
        end

      "pdf" ->
        case generate_pdf_report(results, experiment) do
          {:ok, pdf_path} ->
            {:ok, pdf_path}

          {:error, reason} ->
            Logger.error("PDF generation failed: #{inspect(reason)}")
            {:error, "PDF generation failed: #{reason}"}
        end

      _ ->
        {:error, "Unsupported export format"}
    end
  end

  defp results_to_csv(results) when is_map(results) do
    # Simple key-value CSV conversion
    csv_rows =
      Enum.map(results, fn {key, value} ->
        "#{key},#{inspect(value)}"
      end)

    header = "Key,Value"
    csv_content = Enum.join([header | csv_rows], "\n")

    {:ok, csv_content}
  end

  defp results_to_csv(_), do: {:error, "Cannot convert to CSV"}

  defp generate_pdf_report(results, experiment) do
    # Generate HTML content for PDF conversion
    html_content = generate_report_html(results, experiment)

    # Convert HTML to PDF using wkhtmltopdf or similar
    case html_to_pdf(html_content, experiment.id) do
      {:ok, pdf_path} ->
        {:ok, pdf_path}

      {:error, reason} ->
        # Fallback to simple text-based PDF generation
        Logger.warning("HTML to PDF conversion failed: #{reason}, using text fallback")
        generate_text_pdf(results, experiment)
    end
  rescue
    error ->
      Logger.error("PDF generation error: #{inspect(error)}")
      {:error, Exception.message(error)}
  end

  # Generate structured HTML content for PDF conversion
  defp generate_report_html(results, experiment) do
    timestamp = DateTime.to_iso8601(DateTime.utc_now())

    # FLLM:CSS_OK — standalone HTML lab report served as a download. The
    # output is rendered outside the platform layout (no Tailwind available),
    # so inline <style> is required for self-contained export.
    """
    <!DOCTYPE html>
    <html>
    <head>
        <meta charset="UTF-8">
        <title>#{experiment.title} - Lab Report</title>
        <style>
            body { font-family: Arial, sans-serif; margin: 40px; line-height: 1.6; }
            .header { border-bottom: 2px solid #333; padding-bottom: 20px; margin-bottom: 30px; }
            .title { font-size: 24px; font-weight: bold; color: #333; margin-bottom: 10px; }
            .subtitle { font-size: 16px; color: #666; margin-bottom: 5px; }
            .section { margin-bottom: 25px; }
            .section-title { font-size: 18px; font-weight: bold; color: #444; margin-bottom: 15px; border-left: 4px solid #007bff; padding-left: 15px; }
            .key-value { display: flex; margin-bottom: 8px; }
            .key { font-weight: bold; min-width: 200px; color: #555; }
            .value { color: #333; }
            .list-item { margin-bottom: 5px; padding-left: 20px; }
            .list-item:before { content: "• "; font-weight: bold; color: #007bff; }
            .score { font-size: 20px; font-weight: bold; color: #28a745; }
            .risk-high { color: #dc3545; }
            .risk-medium { color: #ffc107; }
            .risk-low { color: #28a745; }
            .footer { margin-top: 50px; padding-top: 20px; border-top: 1px solid #ccc; font-size: 12px; color: #666; }
            table { width: 100%; border-collapse: collapse; margin-bottom: 20px; }
            th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
            th { background-color: #f8f9fa; font-weight: bold; }
        </style>
    </head>
    <body>
        <div class="header">
            <div class="title">#{experiment.title}</div>
            <div class="subtitle">Lab Experiment Report</div>
            <div class="subtitle">Generated: #{timestamp}</div>
            <div class="subtitle">Experiment ID: #{experiment.id}</div>
        </div>

        #{generate_experiment_sections(results, experiment)}

        <div class="footer">
            <p>Generated by Prismatic Platform Labs</p>
            <p>Report ID: #{generate_report_id(experiment.id)}</p>
        </div>
    </body>
    </html>
    """
  end

  # Generate experiment-specific sections for the report
  defp generate_experiment_sections(results, experiment) when is_map(results) do
    # Overview Section
    overview_section = """
    <div class="section">
        <div class="section-title">Overview</div>
        <div class="key-value">
            <div class="key">Experiment:</div>
            <div class="value">#{experiment.title}</div>
        </div>
        <div class="key-value">
            <div class="key">Description:</div>
            <div class="value">#{experiment.description}</div>
        </div>
        <div class="key-value">
            <div class="key">Category:</div>
            <div class="value">#{Map.get(experiment, :category, "General")}</div>
        </div>
    </div>
    """

    # Results Section
    results_section = generate_results_section(results)

    # Key Findings Section (if applicable)
    findings_section = generate_findings_section(results)

    # Recommendations Section (if applicable)
    recommendations_section = generate_recommendations_section(results)

    Enum.join([overview_section, results_section, findings_section, recommendations_section], "\n")
  end

  defp generate_experiment_sections(results, _experiment) when is_list(results) do
    """
    <div class="section">
        <div class="section-title">Results</div>
        #{Enum.map_join(results, "", fn item -> "<div class='list-item'>#{inspect(item)}</div>" end)}
    </div>
    """
  end

  defp generate_experiment_sections(results, _experiment) do
    """
    <div class="section">
        <div class="section-title">Results</div>
        <pre>#{inspect(results, pretty: true)}</pre>
    </div>
    """
  end

  defp generate_results_section(results) do
    """
    <div class="section">
        <div class="section-title">Key Results</div>
        #{generate_key_metrics(results)}
    </div>
    """
  end

  defp generate_key_metrics(results) do
    Enum.map_join(results, "", fn {key, value} ->
      format_key_value_pair(key, value)
    end)
  end

  defp format_key_value_pair(key, value) when is_map(value) do
    formatted_key = key |> to_string() |> String.replace("_", " ") |> String.capitalize()

    """
    <div class="key-value">
        <div class="key">#{formatted_key}:</div>
        <div class="value">
            #{Enum.map_join(value, "<br>", fn {k, v} -> "#{String.capitalize(to_string(k))}: #{format_value(v)}" end)}
        </div>
    </div>
    """
  end

  defp format_key_value_pair(key, value) when is_list(value) do
    formatted_key = key |> to_string() |> String.replace("_", " ") |> String.capitalize()

    """
    <div class="key-value">
        <div class="key">#{formatted_key}:</div>
        <div class="value">
            #{Enum.map_join(value, "", fn item -> "<div class='list-item'>#{format_value(item)}</div>" end)}
        </div>
    </div>
    """
  end

  defp format_key_value_pair(key, value) do
    formatted_key = key |> to_string() |> String.replace("_", " ") |> String.capitalize()

    """
    <div class="key-value">
        <div class="key">#{formatted_key}:</div>
        <div class="value #{get_value_class(key, value)}">#{format_value(value)}</div>
    </div>
    """
  end

  defp format_value(value) when is_binary(value), do: value
  defp format_value(value) when is_number(value), do: to_string(value)
  defp format_value(value) when is_boolean(value), do: if(value, do: "Yes", else: "No")
  defp format_value(value), do: inspect(value)

  defp get_value_class("compliance_score", score) when is_number(score) and score >= 80, do: "score"
  defp get_value_class("security_score", score) when is_number(score) and score >= 80, do: "score"
  defp get_value_class("risk_rating", "High"), do: "risk-high"
  defp get_value_class("risk_rating", "Medium"), do: "risk-medium"
  defp get_value_class("risk_rating", "Low"), do: "risk-low"
  defp get_value_class(_, _), do: ""

  defp generate_findings_section(results) do
    findings = Map.get(results, :key_findings) || Map.get(results, "key_findings")

    if findings && is_list(findings) do
      """
      <div class="section">
          <div class="section-title">Key Findings</div>
          #{Enum.map_join(findings, "", fn finding -> "<div class='list-item'>#{finding}</div>" end)}
      </div>
      """
    else
      ""
    end
  end

  defp generate_recommendations_section(results) do
    recommendations = Map.get(results, :recommendations) || Map.get(results, "recommendations")

    if recommendations && is_list(recommendations) do
      """
      <div class="section">
          <div class="section-title">Recommendations</div>
          #{Enum.map_join(recommendations, "", fn rec -> "<div class='list-item'>#{rec}</div>" end)}
      </div>
      """
    else
      ""
    end
  end

  # Convert HTML to PDF using system commands
  defp html_to_pdf(html_content, experiment_id) do
    temp_dir = System.tmp_dir!()
    html_file = Path.join(temp_dir, "#{experiment_id}_report_#{System.system_time(:second)}.html")
    pdf_file = Path.join(temp_dir, "#{experiment_id}_report_#{System.system_time(:second)}.pdf")

    try do
      # Write HTML to temporary file
      File.write!(html_file, html_content)

      # Try wkhtmltopdf first (most common)
      case System.cmd(
             "wkhtmltopdf",
             [
               "--page-size",
               "A4",
               "--margin-top",
               "20mm",
               "--margin-bottom",
               "20mm",
               "--margin-left",
               "15mm",
               "--margin-right",
               "15mm",
               "--print-media-type",
               "--encoding",
               "UTF-8",
               html_file,
               pdf_file
             ],
             stderr_to_stdout: true
           ) do
        {_, 0} ->
          File.rm(html_file)
          {:ok, pdf_file}

        {output, _} ->
          Logger.warning("wkhtmltopdf failed: #{output}")
          File.rm(html_file)

          # Try weasyprint as fallback
          try_weasyprint(html_content, experiment_id)
      end
    rescue
      error ->
        File.rm(html_file)
        {:error, "PDF conversion error: #{Exception.message(error)}"}
    end
  end

  # Fallback: Try weasyprint
  defp try_weasyprint(html_content, experiment_id) do
    temp_dir = System.tmp_dir!()
    html_file = Path.join(temp_dir, "#{experiment_id}_report_#{System.system_time(:second)}.html")
    pdf_file = Path.join(temp_dir, "#{experiment_id}_report_#{System.system_time(:second)}.pdf")

    try do
      File.write!(html_file, html_content)

      case System.cmd("weasyprint", [html_file, pdf_file], stderr_to_stdout: true) do
        {_, 0} ->
          File.rm(html_file)
          {:ok, pdf_file}

        {output, _} ->
          Logger.warning("weasyprint failed: #{output}")
          File.rm(html_file)
          {:error, "No PDF converter available (tried wkhtmltopdf and weasyprint)"}
      end
    rescue
      error ->
        File.rm(html_file)
        {:error, "PDF conversion error: #{Exception.message(error)}"}
    end
  end

  # Simple text-based PDF generation fallback (pure Elixir)
  defp generate_text_pdf(results, experiment) do
    # Generate plain text report
    text_content = generate_text_report(results, experiment)

    # Convert to PDF using Elixir-based PDF generation
    case generate_pdf_from_text(text_content, experiment.id) do
      {:ok, pdf_path} ->
        {:ok, pdf_path}

      {:error, reason} ->
        # Final fallback: return text file
        Logger.warning("PDF generation failed: #{reason}, returning text file")
        text_file = write_temp_file("#{experiment.id}_report_#{Date.utc_today()}.txt", text_content)
        {:ok, text_file}
    end
  end

  defp generate_text_report(results, experiment) do
    timestamp = DateTime.to_iso8601(DateTime.utc_now())

    """
    =====================================
    #{experiment.title} - Lab Report
    =====================================

    Generated: #{timestamp}
    Experiment ID: #{experiment.id}
    Category: #{Map.get(experiment, :category, "General")}

    Description:
    #{experiment.description}

    #{format_results_as_text(results)}

    =====================================
    Generated by Prismatic Platform Labs
    Report ID: #{generate_report_id(experiment.id)}
    =====================================
    """
  end

  defp format_results_as_text(results) when is_map(results) do
    "RESULTS:\n" <>
      Enum.map_join(results, "\n", fn {key, value} ->
        formatted_key = key |> to_string() |> String.replace("_", " ") |> String.upcase()
        formatted_value = format_text_value(value, 0)
        "#{formatted_key}: #{formatted_value}"
      end)
  end

  defp format_results_as_text(results), do: "RESULTS:\n#{inspect(results, pretty: true)}"

  defp format_text_value(value, indent) when is_map(value) do
    indent_str = String.duplicate("  ", indent + 1)

    "\n" <>
      Enum.map_join(value, "\n", fn {k, v} ->
        "#{indent_str}#{String.capitalize(to_string(k))}: #{format_text_value(v, indent + 1)}"
      end)
  end

  defp format_text_value(value, indent) when is_list(value) do
    indent_str = String.duplicate("  ", indent + 1)

    "\n" <>
      Enum.map_join(value, "\n", fn item ->
        "#{indent_str}- #{format_text_value(item, indent + 1)}"
      end)
  end

  defp format_text_value(value, _indent) when is_binary(value), do: value
  defp format_text_value(value, _indent) when is_number(value), do: to_string(value)
  defp format_text_value(value, _indent) when is_boolean(value), do: if(value, do: "Yes", else: "No")
  defp format_text_value(value, _indent), do: inspect(value)

  # Generate simple PDF from text using basic PDF primitives (fallback)
  defp generate_pdf_from_text(text_content, experiment_id) do
    # Use simple PDF generation library if available, or create basic structure
    pdf_content = create_basic_pdf_content(text_content)

    file_name = "#{experiment_id}_report_#{Date.utc_today()}.pdf"
    pdf_path = write_temp_file(file_name, pdf_content)

    {:ok, pdf_path}
  rescue
    error ->
      {:error, Exception.message(error)}
  end

  # Create basic PDF content structure (minimal PDF format)
  defp create_basic_pdf_content(text_content) do
    # This is a very basic PDF structure - in production you'd use a proper PDF library
    # like PdfGenerator or similar

    # For now, return the text content - browsers can handle text files
    text_content
  end

  # Generate unique report ID
  defp generate_report_id(experiment_id) do
    timestamp = System.system_time(:second)
    hash = :sha256 |> :crypto.hash("#{experiment_id}#{timestamp}") |> Base.encode16()
    String.slice(hash, 0, 8)
  end

  defp write_temp_file(filename, content) do
    temp_dir = System.tmp_dir!()
    file_path = Path.join(temp_dir, filename)
    File.write!(file_path, content)
    file_path
  end
end
