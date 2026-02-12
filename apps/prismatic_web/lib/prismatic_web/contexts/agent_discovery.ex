defmodule PrismaticWeb.AgentDiscovery do
  @moduledoc """
  Agent Discovery Service for Due Diligence case enhancement.

  Provides intelligent agent recommendation and selection based on investigation
  context, case type, and available agent capabilities. Integrates with the
  platform's 434+ agent ecosystem for optimal DD case enrichment.

  ## Capabilities

  - Context-aware agent recommendation
  - Agent capability matching
  - Priority ranking based on case attributes
  - Filtering by availability and performance
  - Integration with AIAD agent registry
  """

  require Logger

  @doc """
  Recommends agents for a due diligence investigation based on context.

  ## Parameters

  - `investigation` - The DD investigation struct or map
  - `opts` - Optional filters and parameters

  ## Returns

  List of recommended agents with metadata:
  - `agent_id` - Unique agent identifier
  - `name` - Human-readable agent name
  - `category` - Agent classification
  - `relevance_score` - 0.0-1.0 relevance to investigation
  - `capabilities` - List of applicable capabilities
  - `description` - Brief capability description
  - `execution_time` - Estimated execution duration

  ## Examples

      iex> investigation = %{subject: "TechCorp s.r.o.", subject_type: :organization}
      iex> AgentDiscovery.recommend_agents(investigation)
      [
        %{
          agent_id: "business-financial-intelligence-commander",
          name: "Business Financial Intelligence Specialist",
          category: :financial_analysis,
          relevance_score: 0.95,
          capabilities: ["financial_analysis", "business_intelligence"],
          description: "Specialized business financial intelligence operations",
          execution_time: "15-45 minutes"
        },
        ...
      ]
  """
  @spec recommend_agents(map(), keyword()) :: list(map())
  def recommend_agents(investigation, opts \\ []) do
    context = build_context(investigation)

    get_all_agents()
    |> filter_by_category(context)
    |> score_relevance(context)
    |> rank_agents()
    |> apply_filters(opts)
    |> limit_results(opts[:limit] || 10)
  end

  @doc """
  Gets agents filtered by specific category.

  ## Categories

  - `:financial` - Financial analysis and intelligence
  - `:osint` - Open source intelligence gathering
  - `:risk` - Risk assessment and analysis
  - `:legal` - Legal and compliance analysis
  - `:technical` - Technical investigation capabilities
  - `:coordination` - Multi-agent coordination and orchestration
  - `:all` - All available agents (default)

  ## Examples

      iex> AgentDiscovery.get_agents_by_category(:financial)
      [
        %{agent_id: "business-financial-intelligence-commander", ...},
        %{agent_id: "ma-financial-analyst", ...},
        ...
      ]
  """
  @spec get_agents_by_category(atom()) :: list(map())
  def get_agents_by_category(category \\ :all) do
    get_all_agents()
    |> filter_by_category(%{category_filter: category})
    |> Enum.sort_by(& &1.name)
  end

  @doc """
  Gets detailed information about a specific agent.
  """
  @spec get_agent_details(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_agent_details(agent_id) do
    case find_agent_by_id(agent_id) do
      nil -> {:error, :not_found}
      agent -> {:ok, enrich_agent_details(agent)}
    end
  end

  @doc """
  Gets agents that can be chained together for complex workflows.

  Returns suggested agent workflows for comprehensive DD analysis.
  """
  @spec get_agent_workflows(map()) :: list(map())
  def get_agent_workflows(investigation) do
    context = build_context(investigation)

    [
      build_comprehensive_workflow(context),
      build_financial_workflow(context),
      build_risk_assessment_workflow(context),
      build_osint_workflow(context)
    ]
    |> Enum.filter(&workflow_applicable?(&1, context))
  end

  # Private Functions

  defp build_context(investigation) do
    %{
      subject: Map.get(investigation, :subject, ""),
      subject_type: Map.get(investigation, :subject_type, :unknown),
      investigation_type: Map.get(investigation, :type, "due_diligence"),
      existing_findings: Map.get(investigation, :findings, []),
      priority: Map.get(investigation, :priority, :normal),
      geographic_scope: infer_geographic_scope(investigation),
      industry: infer_industry(investigation),
      category_filter: nil
    }
  end

  defp get_all_agents do
    [
      # Financial Analysis Agents
      %{
        agent_id: "business-financial-intelligence-commander",
        name: "Business Financial Intelligence Commander",
        category: :financial,
        keywords: ["financial", "business", "intelligence", "analysis"],
        capabilities: ["financial_analysis", "business_intelligence", "strategic_reporting"],
        execution_time: "15-45 minutes",
        confidence: 0.9,
        description: "Specialized business financial intelligence operations and analysis"
      },
      %{
        agent_id: "ma-financial-analyst",
        name: "M&A Financial Analyst",
        category: :financial,
        keywords: ["merger", "acquisition", "financial", "valuation", "due_diligence"],
        capabilities: ["financial_modeling", "valuation_analysis", "merger_assessment"],
        execution_time: "20-60 minutes",
        confidence: 0.95,
        description: "M&A-focused financial analysis and valuation modeling"
      },

      # OSINT and Intelligence Agents
      %{
        agent_id: "osint-engines-specialist",
        name: "OSINT Engines Specialist",
        category: :osint,
        keywords: ["osint", "search", "intelligence", "gathering", "investigation"],
        capabilities: ["multi_engine_search", "dns_intelligence", "whois_lookup", "ssl_analysis"],
        execution_time: "5-15 minutes",
        confidence: 0.85,
        description: "Multi-engine OSINT search orchestration with intelligence gathering"
      },
      %{
        agent_id: "email-intelligence-specialist",
        name: "Email Intelligence Specialist",
        category: :osint,
        keywords: ["email", "communication", "breach", "verification"],
        capabilities: ["email_verification", "breach_analysis", "communication_patterns"],
        execution_time: "10-20 minutes",
        confidence: 0.8,
        description: "Email and communication intelligence analysis"
      },
      %{
        agent_id: "osint-intelligence-operative",
        name: "OSINT Intelligence Operative",
        category: :osint,
        keywords: ["osint", "operative", "investigation", "intelligence"],
        capabilities: ["comprehensive_osint", "target_profiling", "source_validation"],
        execution_time: "20-40 minutes",
        confidence: 0.9,
        description: "Comprehensive OSINT operations and target profiling"
      },

      # Risk Assessment Agents
      %{
        agent_id: "risk-intelligence-commander",
        name: "Risk Intelligence Commander",
        category: :risk,
        keywords: ["risk", "assessment", "analysis", "intelligence"],
        capabilities: ["risk_assessment", "threat_analysis", "strategic_insights"],
        execution_time: "25-40 minutes",
        confidence: 0.9,
        description: "Specialized risk intelligence analysis and assessment"
      },
      %{
        agent_id: "ma-risk-assessor",
        name: "M&A Risk Assessor",
        category: :risk,
        keywords: ["merger", "acquisition", "risk", "assessment", "due_diligence"],
        capabilities: ["merger_risk_analysis", "integration_risk", "regulatory_risk"],
        execution_time: "30-45 minutes",
        confidence: 0.9,
        description: "M&A-specific risk assessment and analysis"
      },
      %{
        agent_id: "supplier-risk-specialist",
        name: "Supplier Risk Specialist",
        category: :risk,
        keywords: ["supplier", "vendor", "risk", "supply_chain"],
        capabilities: ["supplier_assessment", "supply_chain_risk", "vendor_evaluation"],
        execution_time: "20-35 minutes",
        confidence: 0.85,
        description: "Supply chain and vendor risk assessment"
      },
      %{
        agent_id: "geopolitical-risk-analyst",
        name: "Geopolitical Risk Analyst",
        category: :risk,
        keywords: ["geopolitical", "political", "regulatory", "compliance"],
        capabilities: ["political_risk", "regulatory_analysis", "sanctions_screening"],
        execution_time: "25-40 minutes",
        confidence: 0.8,
        description: "Political and regulatory risk analysis"
      },

      # Orchestration and Coordination Agents
      %{
        agent_id: "archer-supreme",
        name: "Archer Supreme Orchestrator",
        category: :coordination,
        keywords: ["orchestration", "coordination", "supreme", "complex"],
        capabilities: ["multi_agent_coordination", "complex_orchestration", "strategic_planning"],
        execution_time: "60-120 minutes",
        confidence: 0.95,
        description: "Supreme multi-agent orchestration for complex investigations"
      },
      %{
        agent_id: "unified-orchestrator",
        name: "Unified Orchestrator",
        category: :coordination,
        keywords: ["orchestration", "coordination", "unified", "workflow"],
        capabilities: ["workflow_coordination", "agent_chaining", "result_synthesis"],
        execution_time: "30-60 minutes",
        confidence: 0.9,
        description: "Unified agent coordination and workflow management"
      },
      %{
        agent_id: "aiad-intelligence-selector",
        name: "AIAD Intelligence Selector",
        category: :coordination,
        keywords: ["selection", "intelligence", "coordination", "aiad"],
        capabilities: ["agent_selection", "intelligence_routing", "capability_matching"],
        execution_time: "5-15 minutes",
        confidence: 0.85,
        description: "Intelligent agent selection and routing coordination"
      },

      # Supporting Analysis Agents
      %{
        agent_id: "osint-legal-economic-risk-specialist",
        name: "OSINT Legal Economic Risk Specialist",
        category: :legal,
        keywords: ["legal", "economic", "risk", "compliance"],
        capabilities: ["legal_analysis", "economic_assessment", "compliance_review"],
        execution_time: "25-40 minutes",
        confidence: 0.85,
        description: "Legal and economic risk analysis through OSINT"
      },
      %{
        agent_id: "social-media-network-analyst",
        name: "Social Media Network Analyst",
        category: :osint,
        keywords: ["social", "media", "network", "analysis"],
        capabilities: ["social_analysis", "network_mapping", "reputation_assessment"],
        execution_time: "15-30 minutes",
        confidence: 0.75,
        description: "Social media and network analysis"
      },
      %{
        agent_id: "osint-digital-profile-specialist",
        name: "OSINT Digital Profile Specialist",
        category: :osint,
        keywords: ["digital", "profile", "footprint", "identity"],
        capabilities: ["digital_profiling", "identity_verification", "footprint_analysis"],
        execution_time: "20-35 minutes",
        confidence: 0.8,
        description: "Digital footprint and profile analysis"
      }
    ]
  end

  defp filter_by_category(agents, %{category_filter: nil}), do: agents
  defp filter_by_category(agents, %{category_filter: :all}), do: agents
  defp filter_by_category(agents, %{category_filter: category}) do
    Enum.filter(agents, fn agent -> agent.category == category end)
  end

  defp score_relevance(agents, context) do
    Enum.map(agents, fn agent ->
      relevance_score = calculate_relevance_score(agent, context)
      Map.put(agent, :relevance_score, relevance_score)
    end)
  end

  defp calculate_relevance_score(agent, context) do
    base_score = agent.confidence

    # Boost score based on keyword matching
    keyword_score = calculate_keyword_relevance(agent.keywords, context)

    # Adjust for investigation type
    type_score = calculate_type_relevance(agent, context)

    # Adjust for subject type (organization vs person vs domain)
    subject_score = calculate_subject_relevance(agent, context)

    # Combine scores with weights
    (base_score * 0.4 + keyword_score * 0.3 + type_score * 0.2 + subject_score * 0.1)
    |> min(1.0)
    |> max(0.0)
  end

  defp calculate_keyword_relevance(keywords, context) do
    subject_lower = String.downcase(context.subject || "")
    investigation_type = String.downcase(context.investigation_type || "")

    search_text = subject_lower <> " " <> investigation_type

    matching_keywords = Enum.count(keywords, fn keyword ->
      String.contains?(search_text, String.downcase(keyword))
    end)

    if length(keywords) > 0 do
      matching_keywords / length(keywords)
    else
      0.0
    end
  end

  defp calculate_type_relevance(agent, context) do
    case {agent.category, context.investigation_type} do
      {:financial, "due_diligence"} -> 0.9
      {:financial, "merger"} -> 0.95
      {:financial, "acquisition"} -> 0.95
      {:risk, "due_diligence"} -> 0.85
      {:osint, _} -> 0.8
      {:coordination, _} -> 0.7
      {:legal, "compliance"} -> 0.9
      {:legal, "due_diligence"} -> 0.75
      {_, _} -> 0.5
    end
  end

  defp calculate_subject_relevance(agent, context) do
    case {agent.category, context.subject_type} do
      {:financial, :organization} -> 0.9
      {:osint, :person} -> 0.8
      {:osint, :organization} -> 0.85
      {:osint, :domain} -> 0.9
      {:osint, :email} -> 0.8
      {:risk, :organization} -> 0.85
      {:coordination, _} -> 0.7
      {_, _} -> 0.6
    end
  end

  defp rank_agents(agents) do
    Enum.sort_by(agents, & &1.relevance_score, :desc)
  end

  defp apply_filters(agents, opts) do
    agents
    |> maybe_filter_by_category(opts[:category])
    |> maybe_filter_by_execution_time(opts[:max_execution_time])
    |> maybe_filter_by_confidence(opts[:min_confidence])
  end

  defp maybe_filter_by_category(agents, nil), do: agents
  defp maybe_filter_by_category(agents, category) do
    Enum.filter(agents, fn agent -> agent.category == category end)
  end

  defp maybe_filter_by_execution_time(agents, nil), do: agents
  defp maybe_filter_by_execution_time(agents, max_time_minutes) do
    Enum.filter(agents, fn agent ->
      estimated_max = parse_execution_time_max(agent.execution_time)
      estimated_max <= max_time_minutes
    end)
  end

  defp maybe_filter_by_confidence(agents, nil), do: agents
  defp maybe_filter_by_confidence(agents, min_confidence) do
    Enum.filter(agents, fn agent -> agent.confidence >= min_confidence end)
  end

  defp parse_execution_time_max(time_string) do
    # Parse "15-45 minutes" -> 45
    case Regex.run(~r/(\d+)-(\d+)\s*minutes?/, time_string) do
      [_, _min, max] -> String.to_integer(max)
      _ -> 60  # Default fallback
    end
  end

  defp limit_results(agents, limit) do
    Enum.take(agents, limit)
  end

  defp find_agent_by_id(agent_id) do
    get_all_agents()
    |> Enum.find(fn agent -> agent.agent_id == agent_id end)
  end

  defp enrich_agent_details(agent) do
    Map.merge(agent, %{
      status: :available,  # TODO: Check actual agent availability
      last_execution: nil, # TODO: Get from execution history
      success_rate: 0.95,  # TODO: Calculate from historical data
      average_duration: parse_execution_time_avg(agent.execution_time)
    })
  end

  defp parse_execution_time_avg(time_string) do
    case Regex.run(~r/(\d+)-(\d+)\s*minutes?/, time_string) do
      [_, min, max] -> (String.to_integer(min) + String.to_integer(max)) / 2
      _ -> 30.0
    end
  end

  defp infer_geographic_scope(%{subject: subject}) when is_binary(subject) do
    cond do
      String.contains?(subject, ["s.r.o.", ".cz", "Czech"]) -> :czech_republic
      String.contains?(subject, [".com", ".org", ".net"]) -> :global
      String.match?(subject, ~r/\b[A-Z]{2}\b/) -> :regional
      true -> :unknown
    end
  end
  defp infer_geographic_scope(_), do: :unknown

  defp infer_industry(%{subject: subject}) when is_binary(subject) do
    cond do
      String.contains?(String.downcase(subject), ["tech", "software", "it", "digital"]) -> :technology
      String.contains?(String.downcase(subject), ["bank", "financial", "finance", "investment"]) -> :financial_services
      String.contains?(String.downcase(subject), ["manufact", "industrial", "production"]) -> :manufacturing
      String.contains?(String.downcase(subject), ["retail", "shop", "store", "commerce"]) -> :retail
      true -> :unknown
    end
  end
  defp infer_industry(_), do: :unknown

  # Workflow Builders

  defp build_comprehensive_workflow(_context) do
    %{
      workflow_id: "comprehensive_dd",
      name: "Comprehensive Due Diligence",
      description: "Full spectrum due diligence analysis with coordinated agent execution",
      estimated_duration: "90-150 minutes",
      agent_sequence: [
        "osint-engines-specialist",        # Initial intelligence gathering (parallel)
        "business-financial-intelligence-commander", # Financial analysis (parallel)
        "risk-intelligence-commander",     # Risk assessment (depends on above)
        "ma-risk-assessor",               # M&A specific risks (parallel with above)
        "unified-orchestrator"            # Final synthesis and reporting
      ],
      parallel_groups: [
        ["osint-engines-specialist", "business-financial-intelligence-commander"],
        ["risk-intelligence-commander", "ma-risk-assessor"]
      ]
    }
  end

  defp build_financial_workflow(_context) do
    %{
      workflow_id: "financial_focus",
      name: "Financial Analysis Focus",
      description: "Deep financial analysis and modeling",
      estimated_duration: "45-90 minutes",
      agent_sequence: [
        "business-financial-intelligence-commander",
        "ma-financial-analyst",
        "supplier-risk-specialist"
      ],
      parallel_groups: []
    }
  end

  defp build_risk_assessment_workflow(_context) do
    %{
      workflow_id: "risk_assessment",
      name: "Risk Assessment Focus",
      description: "Comprehensive risk analysis across multiple dimensions",
      estimated_duration: "60-120 minutes",
      agent_sequence: [
        "risk-intelligence-commander",
        "ma-risk-assessor",
        "geopolitical-risk-analyst",
        "supplier-risk-specialist"
      ],
      parallel_groups: [
        ["ma-risk-assessor", "geopolitical-risk-analyst", "supplier-risk-specialist"]
      ]
    }
  end

  defp build_osint_workflow(_context) do
    %{
      workflow_id: "osint_investigation",
      name: "OSINT Investigation",
      description: "Comprehensive open source intelligence gathering",
      estimated_duration: "30-75 minutes",
      agent_sequence: [
        "osint-engines-specialist",
        "osint-intelligence-operative",
        "email-intelligence-specialist",
        "social-media-network-analyst",
        "osint-digital-profile-specialist"
      ],
      parallel_groups: [
        ["email-intelligence-specialist", "social-media-network-analyst", "osint-digital-profile-specialist"]
      ]
    }
  end

  defp workflow_applicable?(_workflow, _context) do
    # All workflows are applicable for now
    # Future: Add logic to filter based on context
    true
  end
end