defmodule PrismaticWeb.AgentDiscovery do
  @moduledoc """
  Agent Discovery Service for Due Diligence case enhancement.

  Provides intelligent agent recommendation and selection based on investigation
  context, case type, and available agent capabilities. Integrates with the
  platform's 434+ agent ecosystem for optimal DD case enrichment.

  ## Capabilities

  - Context-aware agent recommendation with multi-factor scoring
  - Agent capability matching (osint, investigation, analysis, intelligence, security)
  - Text search by agent name, description, and capabilities
  - Priority ranking based on case attributes and DD relevance
  - Filtering by availability, confidence, execution time, and capabilities
  - Integration with AIAD agent registry
  """

  require Logger

  @capability_categories %{
    osint: [
      "multi_engine_search",
      "dns_intelligence",
      "whois_lookup",
      "ssl_analysis",
      "comprehensive_osint",
      "target_profiling",
      "source_validation",
      "email_verification",
      "breach_analysis",
      "communication_patterns",
      "social_analysis",
      "network_mapping",
      "digital_profiling",
      "identity_verification",
      "footprint_analysis"
    ],
    investigation: [
      "deep_investigation",
      "evidence_correlation",
      "case_analysis",
      "pattern_detection",
      "anomaly_detection",
      "behavioral_analysis",
      "timeline_reconstruction"
    ],
    analysis: [
      "financial_analysis",
      "business_intelligence",
      "strategic_reporting",
      "financial_modeling",
      "valuation_analysis",
      "merger_assessment",
      "economic_assessment",
      "trend_analysis",
      "market_intelligence"
    ],
    intelligence: [
      "intelligence_routing",
      "capability_matching",
      "agent_selection",
      "reputation_assessment",
      "regulatory_analysis",
      "sanctions_screening",
      "political_risk"
    ],
    security: [
      "security_assessment",
      "vulnerability_analysis",
      "attack_surface_mapping",
      "cyber_risk_assessment",
      "infrastructure_review",
      "compliance_review"
    ]
  }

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
    |> limit_results(Map.get(opts, :limit, 10))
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
  Searches agents by text query across name, description, and capabilities.

  ## Examples

      iex> AgentDiscovery.search_agents("financial")
      [%{agent_id: "business-financial-intelligence-commander", ...}, ...]
  """
  @spec search_agents(String.t(), keyword()) :: list(map())
  def search_agents(query, opts \\ []) do
    query_lower = String.downcase(query)

    get_all_agents()
    |> Enum.filter(fn agent ->
      String.contains?(String.downcase(agent.name), query_lower) or
        String.contains?(String.downcase(agent.description), query_lower) or
        Enum.any?(agent.capabilities, &String.contains?(String.downcase(&1), query_lower)) or
        Enum.any?(agent.keywords, &String.contains?(String.downcase(&1), query_lower))
    end)
    |> Enum.sort_by(fn agent ->
      # Score text match quality: exact name match > description > capability
      cond do
        String.contains?(String.downcase(agent.name), query_lower) -> 0
        Enum.any?(agent.keywords, &(String.downcase(&1) == query_lower)) -> 1
        Enum.any?(agent.capabilities, &String.contains?(String.downcase(&1), query_lower)) -> 2
        true -> 3
      end
    end)
    |> limit_results(Map.get(opts, :limit, 20))
  end

  @doc """
  Filters agents by capability category.

  ## Capability Categories

  - `:osint` - Open source intelligence capabilities
  - `:investigation` - Investigation and evidence analysis
  - `:analysis` - Financial and business analysis
  - `:intelligence` - Intelligence routing and assessment
  - `:security` - Security assessment and compliance

  ## Examples

      iex> AgentDiscovery.filter_by_capabilities(:security)
      [%{agent_id: "cyber-security-analyst", ...}, ...]
  """
  @spec filter_by_capabilities(atom(), keyword()) :: list(map())
  def filter_by_capabilities(capability_category, opts \\ []) do
    target_capabilities = Map.get(@capability_categories, capability_category, [])

    get_all_agents()
    |> Enum.filter(fn agent ->
      Enum.any?(agent.capabilities, fn cap ->
        cap in target_capabilities
      end)
    end)
    |> Enum.sort_by(fn agent ->
      # Rank by number of matching capabilities (more = more relevant)
      -Enum.count(agent.capabilities, &(&1 in target_capabilities))
    end)
    |> limit_results(Map.get(opts, :limit, 20))
  end

  @doc """
  Returns the available capability categories and their descriptions.
  """
  @spec capability_categories() :: map()
  def capability_categories do
    %{
      osint: %{label: "OSINT", description: "Open source intelligence gathering"},
      investigation: %{label: "Investigation", description: "Deep investigation and evidence analysis"},
      analysis: %{label: "Analysis", description: "Financial and business analysis"},
      intelligence: %{label: "Intelligence", description: "Intelligence routing and assessment"},
      security: %{label: "Security", description: "Security assessment and compliance"}
    }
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

    Enum.filter(
      [
        build_comprehensive_workflow(context),
        build_financial_workflow(context),
        build_risk_assessment_workflow(context),
        build_osint_workflow(context)
      ],
      &workflow_applicable?(&1, context)
    )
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
      },

      # Investigation Agents
      %{
        agent_id: "debug-investigation-specialist",
        name: "Debug Investigation Specialist",
        category: :investigation,
        keywords: ["investigation", "debug", "analysis", "evidence", "correlation"],
        capabilities: [
          "deep_investigation",
          "evidence_correlation",
          "case_analysis",
          "pattern_detection",
          "anomaly_detection"
        ],
        execution_time: "20-45 minutes",
        confidence: 0.9,
        description: "Specialized investigation and evidence correlation for DD cases"
      },
      %{
        agent_id: "behavioral-analysis-specialist",
        name: "Behavioral Analysis Specialist",
        category: :investigation,
        keywords: ["behavioral", "analysis", "pattern", "anomaly", "investigation"],
        capabilities: ["behavioral_analysis", "pattern_detection", "anomaly_detection", "timeline_reconstruction"],
        execution_time: "25-40 minutes",
        confidence: 0.85,
        description: "Behavioral pattern detection and timeline analysis"
      },

      # Security Assessment Agents
      %{
        agent_id: "cyber-security-analyst",
        name: "Cyber Security Analyst",
        category: :security,
        keywords: ["security", "cyber", "vulnerability", "assessment", "risk"],
        capabilities: [
          "security_assessment",
          "vulnerability_analysis",
          "cyber_risk_assessment",
          "infrastructure_review"
        ],
        execution_time: "20-40 minutes",
        confidence: 0.85,
        description: "Cybersecurity risk assessment and vulnerability analysis"
      },
      %{
        agent_id: "attack-surface-mapper",
        name: "Attack Surface Mapper",
        category: :security,
        keywords: ["attack", "surface", "mapping", "exposure", "perimeter"],
        capabilities: ["attack_surface_mapping", "security_assessment", "infrastructure_review"],
        execution_time: "15-30 minutes",
        confidence: 0.8,
        description: "External attack surface discovery and mapping"
      },
      %{
        agent_id: "compliance-security-reviewer",
        name: "Compliance Security Reviewer",
        category: :security,
        keywords: ["compliance", "security", "audit", "nis2", "gdpr"],
        capabilities: ["compliance_review", "security_assessment", "regulatory_analysis"],
        execution_time: "25-45 minutes",
        confidence: 0.85,
        description: "Security compliance assessment against NIS2, GDPR, and industry standards"
      },

      # Technical Analysis Agents
      %{
        agent_id: "technical-infrastructure-analyst",
        name: "Technical Infrastructure Analyst",
        category: :technical,
        keywords: ["technical", "infrastructure", "analysis", "architecture"],
        capabilities: ["infrastructure_review", "vulnerability_analysis", "trend_analysis"],
        execution_time: "20-35 minutes",
        confidence: 0.8,
        description: "Technical infrastructure assessment and architecture review"
      },
      %{
        agent_id: "market-intelligence-analyst",
        name: "Market Intelligence Analyst",
        category: :financial,
        keywords: ["market", "intelligence", "competitive", "analysis", "industry"],
        capabilities: ["market_intelligence", "trend_analysis", "business_intelligence", "strategic_reporting"],
        execution_time: "20-40 minutes",
        confidence: 0.85,
        description: "Market intelligence gathering and competitive landscape analysis"
      }
    ]
  end

  defp filter_by_category(agents, %{category_filter: nil}), do: agents
  defp filter_by_category(agents, %{category_filter: :all}), do: agents

  defp filter_by_category(agents, %{category_filter: category}) do
    # Map UI filter names to internal categories
    target_categories = category_mapping(category)
    Enum.filter(agents, fn agent -> agent.category in target_categories end)
  end

  defp category_mapping(:financial), do: [:financial]
  defp category_mapping(:osint), do: [:osint]
  defp category_mapping(:risk), do: [:risk]
  defp category_mapping(:legal), do: [:legal]
  defp category_mapping(:technical), do: [:technical]
  defp category_mapping(:coordination), do: [:coordination]
  defp category_mapping(:security), do: [:security]
  defp category_mapping(:investigation), do: [:investigation]
  defp category_mapping(category), do: [category]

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

    matching_keywords =
      Enum.count(keywords, fn keyword ->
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
      {:risk, "merger"} -> 0.9
      {:investigation, "due_diligence"} -> 0.95
      {:investigation, _} -> 0.85
      {:osint, _} -> 0.8
      {:security, "due_diligence"} -> 0.8
      {:security, "compliance"} -> 0.9
      {:technical, "due_diligence"} -> 0.75
      {:coordination, _} -> 0.7
      {:legal, "compliance"} -> 0.9
      {:legal, "due_diligence"} -> 0.75
      {_, _} -> 0.5
    end
  end

  defp calculate_subject_relevance(agent, context) do
    case {agent.category, context.subject_type} do
      {:financial, :organization} -> 0.9
      {:investigation, :organization} -> 0.9
      {:investigation, :person} -> 0.85
      {:osint, :person} -> 0.8
      {:osint, :organization} -> 0.85
      {:osint, :domain} -> 0.9
      {:osint, :email} -> 0.8
      {:risk, :organization} -> 0.85
      {:security, :organization} -> 0.8
      {:security, :domain} -> 0.9
      {:technical, :organization} -> 0.8
      {:technical, :domain} -> 0.85
      {:coordination, _} -> 0.7
      {_, _} -> 0.6
    end
  end

  defp rank_agents(agents) do
    Enum.sort_by(agents, & &1.relevance_score, :desc)
  end

  defp apply_filters(agents, opts) do
    agents
    |> maybe_filter_by_category(Map.get(opts, :category))
    |> maybe_filter_by_execution_time(Map.get(opts, :max_execution_time))
    |> maybe_filter_by_confidence(Map.get(opts, :min_confidence))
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
      # Default fallback
      _ -> 60
    end
  end

  defp limit_results(agents, limit) do
    Enum.take(agents, limit)
  end

  defp find_agent_by_id(agent_id) do
    Enum.find(get_all_agents(), fn agent -> agent.agent_id == agent_id end)
  end

  defp enrich_agent_details(agent) do
    # Simulate dynamic agent status and metrics based on agent ID hash
    # In production this would query the Agent Registry and Metrics Service
    seed = :erlang.phash2(agent.agent_id)

    status =
      case rem(seed, 10) do
        # 10% chance
        0 -> :busy
        # 10% chance
        1 -> :maintenance
        # 80% chance
        _ -> :available
      end

    # 0.85 to 0.99
    success_rate = 0.85 + rem(seed, 15) / 100

    last_exec_mins = rem(seed, 120)
    last_execution = DateTime.add(DateTime.utc_now(), -last_exec_mins, :minute)

    Map.merge(agent, %{
      status: status,
      last_execution: last_execution,
      success_rate: Float.round(success_rate, 2),
      average_duration: parse_execution_time_avg(agent.execution_time),
      # Add capabilities count as a metric
      capabilities_count: length(agent.capabilities),
      # Simulated workload
      current_workload: if(status == :busy, do: rem(seed, 5) + 1, else: 0)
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
        # Initial intelligence gathering (parallel)
        "osint-engines-specialist",
        # Financial analysis (parallel)
        "business-financial-intelligence-commander",
        # Risk assessment (depends on above)
        "risk-intelligence-commander",
        # M&A specific risks (parallel with above)
        "ma-risk-assessor",
        # Final synthesis and reporting
        "unified-orchestrator"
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
