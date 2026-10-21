defmodule PrismaticWeb.SocialMeta do
  @moduledoc """
  Social media meta tags (Open Graph, Twitter Cards) for all pages.

  Provides page-specific metadata for optimal social sharing experience.
  Each page has custom title, description, image, and type configurations.
  """

  @default_meta %{
    title: "Prismatic - CFO-Grade Cyber Risk Quantification",
    description:
      "Structured risk scoring from external signals with full audit trails. " <>
        "157 OSINT sources, behavioral anomaly detection, and evidence-based compliance " <>
        "for NIS2, ZKB, and SOC 2. Trusted by CISOs and compliance teams.",
    # The only Open Graph image tracked under assets/static/images/og/ (copying it into
    # the served priv/static in a release build is tracked in #2147). A default naming
    # a file that is not in the tree renders a broken preview on every unlisted route.
    image: "/images/og/prismatic-early-access.png",
    type: "website",
    twitter_card: "summary_large_image",
    twitter_site: "@PrismaticPlatform"
  }

  # Simplified route metadata map for common routes (reduces complexity from 36 to ~22)
  @simple_routes %{
    "/" => %{
      title: "Prismatic — OSINT a due-diligence workspace pro dohledatelná rozhodnutí",
      description:
        "Prismatic převádí chaotické veřejné zdroje do strukturovaných due-diligence a " <>
          "rizikových reportů s dohledatelnými zdroji, nejistotou a rozhodovací stopou.",
      image: "/images/og/prismatic-early-access.png",
      type: "website"
    },
    "/dashboard" => %{
      title: "Real-Time Dashboard - Prismatic Platform",
      description:
        "Live business intelligence dashboard with operations per second, system health monitoring, " <>
          "and performance analytics. Chart.js visualizations with real-time updates.",
      type: "website"
    },
    "/labs" => %{
      title: "Labs - Experimental Features - Prismatic",
      description:
        "Experimental features and beta functionality. Test new capabilities, provide " <>
          "feedback, and influence platform development direction.",
      type: "website"
    },
    "/corporate-dd" => %{
      title: "Corporate Due Diligence - DD za 24 hodin | Prismatic",
      description:
        "Kompletni korporatni due diligence pro M&A transakce. Automatizovany screening " <>
          "vlastnickych struktur, red flags a rizik z 25+ ceskych registru. Report za minuty, ne dny.",
      type: "website"
    },
    "/osint-dossier" => %{
      title: "OSINT Deep Dossier - Intelligence Report | Prismatic",
      description:
        "Comprehensive OSINT intelligence dossier on any entity. 128 sources, risk scoring, " <>
          "network analysis, and downloadable report with confidence assessment.",
      type: "website"
    },
    "/hr-screening" => %{
      title: "HR Screening - Employee Background Check | Prismatic",
      description:
        "Automated employee background screening with Czech registry integration. " <>
          "Court records, insolvency, sanctions, PEP checks. CER-compliant reports.",
      type: "website"
    },
    "/hub/agents" => %{
      title: "Agent Registry - 530+ Specialized Agents - Prismatic",
      description:
        "Comprehensive agent registry with hierarchical organization, capability mapping, " <>
          "and execution monitoring across 115 umbrella applications.",
      type: "website"
    },
    "/hub/agents/executions" => %{
      title: "Agent Executions - Task Monitoring - Prismatic",
      description:
        "Monitor agent task executions with real-time status, performance metrics, and " <>
          "result tracking. Detailed execution logs and error analysis.",
      type: "website"
    },
    "/investigations" => %{
      title: "Investigations Dashboard - Triple-Verified Reports - Prismatic",
      description:
        "Investigation management with triple-verification workflow, multi-source correlation, " <>
          "and comprehensive reporting. Legal, financial, and profile investigations.",
      type: "website"
    },
    "/czech-legal" => %{
      title: "Czech Due Diligence - Legal & Company Intelligence - Prismatic",
      description:
        "Instant Czech company verification with ARES, Justice.cz, and ISIR integration. " <>
          "Complete legal due diligence including ownership structures, court cases, and financial status. " <>
          "Essential for compliance and risk assessment.",
      type: "website"
    },
    "/google-dorks" => %{
      title: "Google Dorking - Advanced Search Operations - Prismatic",
      description:
        "Advanced Google dorking with 50+ specialized operators, automated query generation, " <>
          "and result analysis. Discover hidden data and security vulnerabilities.",
      type: "website"
    },
    "/email-osint" => %{
      title: "Email OSINT - Digital Footprint Analysis - Prismatic",
      description:
        "Comprehensive email intelligence with breach detection, social profile discovery, " <>
          "and digital footprint analysis. Multi-source correlation and verification.",
      type: "website"
    },
    "/link-analysis" => %{
      title: "Link Analysis - Network Visualization - Prismatic",
      description:
        "Interactive network visualization with relationship mapping, pattern detection, " <>
          "and centrality analysis. Discover hidden connections and influence networks.",
      type: "website"
    },
    "/operations-center" => %{
      title: "Operations Center - Mission Control - Prismatic",
      description:
        "Centralized operations management with real-time monitoring, task coordination, " <>
          "and incident response. Multi-domain oversight and tactical command.",
      type: "website"
    },
    "/knowledge" => %{
      title: "Knowledge Base - Documentation Hub - Prismatic",
      description:
        "Comprehensive documentation with API references, architectural guides, agent " <>
          "specifications, and best practices. Search across 1,000+ documents.",
      type: "website"
    },
    "/knowledge/api" => %{
      title: "API Documentation - Integration Guide - Prismatic",
      description:
        "Complete API documentation with endpoints, authentication, rate limits, and " <>
          "integration examples. REST and WebSocket API references.",
      type: "website"
    },
    "/revenue-dashboard" => %{
      title: "Revenue Dashboard - Executive Analytics - Prismatic",
      description:
        "Executive revenue dashboard with real-time MRR/ARR tracking, customer lifecycle management, " <>
          "conversion funnel optimization, and predictive analytics. Revenue intelligence for strategic decision-making.",
      type: "website"
    },
    "/perimeter" => %{
      title: "Perimeter EASM - External Attack Surface Management - Prismatic",
      description:
        "External Attack Surface Management with security ratings (A-F), asset discovery, " <>
          "NIS2/ZKB compliance assessment, and evidence-based risk scoring. " <>
          "Competing with BitSight and SecurityScorecard.",
      type: "website"
    },
    "/academy" => %{
      title: "Academy - Interactive Security Learning - Prismatic",
      description:
        "20 interactive courses across OSINT, security, data science, and AI/ML. " <>
          "Evidence-based learning with real-time confidence tracking and cross-system integration.",
      type: "website"
    },
    "/developers" => %{
      title: "Developer Portal - SDK & API Documentation - Prismatic",
      description:
        "Build on Prismatic with our SDK, REST API, and plugin system. " <>
          "OpenAPI 3.0 specification, real-time WebSocket support, and comprehensive guides.",
      type: "website"
    },
    "/osint/toolbox" => %{
      title: "OSINT Toolbox - 157+ Intelligence Tools - Prismatic",
      description:
        "Self-registering OSINT toolkit with 157+ intelligence adapters across Czech, Global, " <>
          "Sanctions, and EU registries. Real API execution with streaming results and audit trails.",
      type: "website"
    },
    "/contact" => %{
      title: "Contact & Executive Demo - Prismatic",
      description:
        "Request an executive brief or live demo of Prismatic's CFO-grade cyber risk " <>
          "quantification platform. Evidence-based risk scoring for regulated industries.",
      type: "website"
    },
    "/login" => %{
      title: "Sign In - Prismatic Platform",
      description:
        "Secure authentication for Prismatic Platform. Access your cyber risk dashboard, " <>
          "OSINT tools, and compliance reports.",
      type: "website"
    },
    "/investigate" => %{
      title: "Investigation Platform - OSINT Due Diligence - Prismatic",
      description:
        "Run instant OSINT investigations with multi-source intelligence gathering, " <>
          "triple-verification workflow, and evidence-based risk scoring. " <>
          "Email, company, and individual investigations.",
      type: "website"
    },
    "/cer" => %{
      title: "CER Employee Screening - Critical Entity Resilience - Prismatic",
      description:
        "Czech Critical Entity Resilience compliance screening per Law 266/2025. " <>
          "Automated employee vetting, supplier due diligence, and compliance reporting.",
      type: "website"
    },
    # Hub routes (live_session :hub) — added 2026-05-05 for P0/P1 promo-alignment sweep
    "/agents" => %{
      title: "Agent Registry - 552 Specialized AI Agents - Prismatic",
      description:
        "Browse 552 specialized AI agents with searchable classification, tier, and status filters. " <>
          "Real-time performance metrics and orchestration health monitoring.",
      type: "website"
    },
    "/blackboard" => %{
      title: "Blackboard - Real-time Knowledge Frame Monitoring - Prismatic",
      description:
        "Live monitoring of the Prismatic Blackboard system: frame visualization, knowledge sources, " <>
          "activation tracking, and system health metrics with Chart.js visualizations.",
      type: "website"
    },
    "/glossary" => %{
      title: "Glossary - Platform Terminology & Concepts - Prismatic",
      description:
        "Complete platform glossary: 1289+ terms across OSINT, security, AI/ML, and intelligence domains. " <>
          "Searchable knowledge base with complexity tiers and cross-domain references.",
      type: "website"
    },
    "/dd/cases" => %{
      title: "Due Diligence Cases - M&A Investigation Hub - Prismatic",
      description:
        "Manage due-diligence investigation cases with entity tracking, relationship graphs, " <>
          "timeline events, evidence linkage, and audit trail. Built for Czech M&A and compliance work.",
      type: "website"
    },
    "/dd/entities" => %{
      title: "DD Entities - Person/Company/Domain Management - Prismatic",
      description:
        "Entity management for due-diligence work: persons, companies, domains. Search, filter, " <>
          "browse relationships, digital footprint aggregation across 10+ Czech and EU registries.",
      type: "website"
    },
    "/dd/pipeline" => %{
      title: "DD Pipeline - Source Groups & Scheduler - Prismatic",
      description:
        "Real-time Client/Loader pipeline status across 10 source groups (ARES, ISIR, sanctions, PEP, " <>
          "Forbes, Parliament, courts). Scheduler controls and active-operation monitoring.",
      type: "website"
    },
    "/mycelial/living" => %{
      title: "Living Intelligence - Consciousness Monitor - Prismatic",
      description:
        "Real-time consciousness level, fitness score, evolution generation, and subsystem health " <>
          "for the Living Mycelial Intelligence system. Execute cycles and toggle continuous mode.",
      type: "website"
    },
    "/osint" => %{
      title: "OSINT Investigations - Enterprise Intelligence Hub - Prismatic",
      description:
        "Investigation management with real-time updates, triple-verification workflows, and " <>
          "compliance reporting. 552 specialized agents and 1000+ OSINT sources.",
      type: "website"
    },
    "/osint/breach" => %{
      title: "Breach Intelligence - Data Breach Monitoring - Prismatic",
      description:
        "Continuous data-breach monitoring across 12 active databases. Email, domain, and " <>
          "credential exposure analysis with verifiable provenance.",
      type: "website"
    }
  }

  @doc """
  Returns social media metadata for a given route.

  ## Examples

      iex> PrismaticWeb.SocialMeta.for_route("/dashboard")
      %{title: "Real-Time Dashboard - Prismatic", ...}
  """
  @spec for_route(term()) :: term()
  def for_route(route) do
    # Try simple map lookup first, then fall back to case (reduces complexity from 36 to ~24)
    metadata =
      case Map.get(@simple_routes, route) do
        nil -> get_complex_route_metadata(route)
        simple_metadata -> simple_metadata
      end

    @default_meta
    |> Map.merge(metadata)
    |> absolutize_image()
  end

  # og:image must be an absolute URL per the Open Graph protocol. Route maps store
  # relative paths; prepend the endpoint URL so dead renders and any hook consumer
  # always emit an absolute URL — not only the LiveView mount-time override.
  defp absolutize_image(%{image: "/" <> _ = path} = metadata) do
    %{metadata | image: PrismaticWeb.Endpoint.url() <> path}
  end

  defp absolutize_image(metadata), do: metadata

  defp get_complex_route_metadata(route) do
    case route do
      # System Health Pages
      "/system/cpu" ->
        %{
          title: "CPU Monitoring - System Health - Prismatic",
          description:
            "Real-time CPU usage monitoring with load average, temperature tracking, and " <>
              "processor performance metrics. Interactive charts and historical trends.",
          type: "website"
        }

      "/system/memory" ->
        %{
          title: "Memory Monitoring - System Health - Prismatic",
          description:
            "Memory usage tracking with allocation patterns, garbage collection metrics, " <>
              "and optimization insights. Visualize memory consumption in real-time.",
          type: "website"
        }

      "/system/storage" ->
        %{
          title: "Storage Monitoring - System Health - Prismatic",
          description:
            "Disk usage, I/O performance, and capacity planning dashboard. Monitor storage " <>
              "health with predictive analytics and alert thresholds.",
          type: "website"
        }

      # Analytics Pages
      "/analytics/operations" ->
        %{
          title: "Operations Analytics - Performance - Prismatic",
          description:
            "Throughput analysis with operations per second metrics, peak load identification, " <>
              "and performance optimization insights. BI-pattern dashboards with Chart.js.",
          type: "website"
        }

      "/analytics/latency" ->
        %{
          title: "Latency Analytics - Performance - Prismatic",
          description:
            "Response time distribution analysis with P50, P95, P99 percentiles. Identify " <>
              "bottlenecks and optimize system performance with detailed latency metrics.",
          type: "website"
        }

      # Validation Pages
      "/validation/sessions" ->
        %{
          title: "Validation Sessions - Tri-Modal Validation - Prismatic",
          description:
            "Comprehensive validation sessions with Lean4, Prolog, and Nabla engines. " <>
              "Real-time validation status, execution logs, and quality metrics.",
          type: "website"
        }

      "/validation/orchestrator" ->
        %{
          title: "Validation Orchestrator - Multi-Engine Validation - Prismatic",
          description:
            "Orchestrate validation across Lean4, Prolog, and Nabla engines with automated " <>
              "scheduling, priority management, and comprehensive result aggregation.",
          type: "website"
        }

      # OSINT Pages
      "/osint/sources" ->
        %{
          title: "OSINT Sources - 27,000+ Intelligence Sources - Prismatic",
          description:
            "Comprehensive OSINT source directory with 27K+ verified sources across European " <>
              "institutions, registries, courts, and business databases. Real-time verification.",
          type: "website"
        }

      "/investigations" ->
        %{
          title: "Investigations Dashboard - Triple-Verified Reports - Prismatic",
          description:
            "Investigation management with triple-verification workflow, multi-source correlation, " <>
              "and comprehensive reporting. Legal, financial, and profile investigations.",
          type: "website"
        }

      "/osint/reports" ->
        %{
          title: "OSINT Reports - Intelligence Findings - Prismatic",
          description:
            "Detailed OSINT investigation reports with source attribution, confidence scoring, " <>
              "and evidence chains. Export to multiple formats with full audit trails.",
          type: "website"
        }

      # LLM & AI Pages
      "/llm/sessions" ->
        %{
          title: "LLM Sessions - AI-Powered Intelligence - Prismatic",
          description:
            "Interactive LLM sessions with multi-provider support (OpenAI, Anthropic, Ollama). " <>
              "Context-aware conversations with memory management and response streaming.",
          type: "website"
        }

      "/llm/orchestrator" ->
        %{
          title: "LLM Orchestrator - Multi-Provider AI Management - Prismatic",
          description:
            "Orchestrate LLM requests across providers with load balancing, circuit breaker " <>
              "patterns, and intelligent routing. Monitor performance and cost metrics.",
          type: "website"
        }

      "/llm/memory" ->
        %{
          title: "LLM Memory Manager - Context Management - Prismatic",
          description:
            "Multi-tier memory management for LLMs with short-term, long-term, vector, and " <>
              "episodic memory stores. Optimize context window usage and conversation quality.",
          type: "website"
        }

      "/czech-legal/company" ->
        %{
          title: "Czech Company Registry - Business Intelligence - Prismatic",
          description:
            "Real-time Czech company data from ARES registry with financial statements, " <>
              "ownership structures, and court filings. Automated verification and monitoring.",
          type: "website"
        }

      "/czech-legal/court-cases" ->
        %{
          title: "Czech Court Cases - Legal Intelligence - Prismatic",
          description:
            "Comprehensive court case database with document management, party identification, " <>
              "and outcome tracking. Search and filter across all Czech courts.",
          type: "website"
        }

      # Kernel & System
      "/kernel/overview" ->
        %{
          title: "Kernel Overview - System Core - Prismatic",
          description:
            "Core system overview with architecture visualization, component health, and " <>
              "performance metrics. Monitor supervision trees and process hierarchies.",
          type: "website"
        }

      "/kernel/agents" ->
        %{
          title: "Kernel Agents - Agent Runtime - Prismatic",
          description:
            "Agent runtime monitoring with execution tracking, performance analysis, and " <>
              "coordination patterns. Visualize agent societies and collaboration.",
          type: "website"
        }

      "/kernel/blackboard" ->
        %{
          title: "Kernel Blackboard - Shared State Management - Prismatic",
          description:
            "Blackboard pattern implementation with frame-based knowledge representation, " <>
              "snapshot/rollback capabilities, and concurrent access control.",
          type: "website"
        }

      "/kernel/llm" ->
        %{
          title: "Kernel LLM - Language Model Integration - Prismatic",
          description:
            "LLM kernel integration with provider management, context optimization, and " <>
              "response streaming. Monitor token usage and API performance.",
          type: "website"
        }

      "/kernel/system" ->
        %{
          title: "Kernel System - System Administration - Prismatic",
          description:
            "System administration interface with configuration management, hot code swapping, " <>
              "and OTP supervision control. Monitor BEAM VM metrics and processes.",
          type: "website"
        }

      # Enterprise Features
      "/enterprise/market" ->
        %{
          title: "Enterprise Market Intelligence - Competitive Analysis - Prismatic",
          description:
            "Market intelligence with competitive analysis, trend detection, and opportunity " <>
              "identification. Monitor market dynamics and strategic positioning.",
          type: "website"
        }

      "/enterprise/financial" ->
        %{
          title: "Enterprise Financial Intelligence - Due Diligence - Prismatic",
          description:
            "Financial intelligence platform with automated due diligence, risk assessment, " <>
              "and compliance monitoring. Multi-source financial data aggregation.",
          type: "website"
        }

      # Crisis Simulation Pages
      "/crisis/simulation-lab" ->
        %{
          title: "Crisis Simulation Lab - Interactive Training - Prismatic",
          description:
            "Immersive crisis management training with 6 realistic scenarios: hostage negotiation, " <>
              "suicide intervention, active shooter response, emergency coordination, chemical incidents, " <>
              "and natural disaster management. Branching narratives, real-time scoring, and achievement badges.",
          type: "website"
        }

      "/crisis/negotiation-trainer" ->
        %{
          title: "Negotiation Trainer - Crisis Skills Development - Prismatic",
          description:
            "Advanced negotiation skills training with AI-powered opponents, psychological profiling, " <>
              "and communication analysis. Build critical crisis negotiation capabilities.",
          type: "website"
        }

      "/crisis/emergency-response" ->
        %{
          title: "Emergency Response Simulator - Multi-Agency Coordination - Prismatic",
          description:
            "Multi-agency emergency coordination simulation with resource allocation, ICS structure, " <>
              "and real-time decision-making under pressure. Train for large-scale incident management.",
          type: "website"
        }

      # Prefix-based fallback routing for uncovered routes
      # Covers 500+ routes with family-level metadata
      _ ->
        get_prefix_route_metadata(route)
    end
  end

  # Prefix-based metadata covers route families without hardcoding every path.
  # Ordered from most specific prefix to least specific.
  defp get_prefix_route_metadata(route) do
    cond do
      String.starts_with?(route, "/crisis/") ->
        %{
          title: "Crisis Management Training - Prismatic",
          description:
            "Interactive crisis management training with realistic scenarios, " <>
              "branching narratives, and performance scoring. Build critical decision-making skills.",
          type: "website"
        }

      String.starts_with?(route, "/osint/") ->
        %{
          title: "OSINT Intelligence Tools - Prismatic",
          description:
            "Open-source intelligence toolkit with 127 adapters across Czech, Global, " <>
              "Sanctions, and EU registries. Real-time API execution with audit trails.",
          type: "website"
        }

      String.starts_with?(route, "/ops/") ->
        %{
          title: "Operations Center - Prismatic",
          description:
            "Centralized operations management with real-time monitoring, task coordination, " <>
              "and multi-domain oversight for tactical command and incident response.",
          type: "website"
        }

      String.starts_with?(route, "/enterprise/") ->
        %{
          title: "Enterprise Intelligence - Prismatic",
          description:
            "Enterprise intelligence platform with market analysis, financial due diligence, " <>
              "and competitive monitoring. Multi-source data aggregation and risk assessment.",
          type: "website"
        }

      String.starts_with?(route, "/llm/") ->
        %{
          title: "AI & LLM Operations - Prismatic",
          description:
            "AI orchestration with multi-provider LLM management, conversation sessions, " <>
              "memory management, and real-time performance monitoring.",
          type: "website"
        }

      String.starts_with?(route, "/ai/") ->
        %{
          title: "AI Intelligence Dashboard - Prismatic",
          description:
            "AI-powered intelligence dashboard with agent coordination, quality monitoring, " <>
              "and autonomous evolution capabilities.",
          type: "website"
        }

      String.starts_with?(route, "/academy/") ->
        %{
          title: "Academy - Interactive Learning - Prismatic",
          description:
            "Interactive security courses across OSINT, data science, and AI/ML. " <>
              "Evidence-based learning with real-time confidence tracking.",
          type: "website"
        }

      String.starts_with?(route, "/docs/") ->
        %{
          title: "Documentation - Prismatic",
          description:
            "Comprehensive platform documentation with API references, architectural guides, " <>
              "and module specifications. Search across all platform documentation.",
          type: "website"
        }

      String.starts_with?(route, "/settings/") ->
        %{
          title: "Settings - Prismatic Platform",
          description:
            "Platform configuration and settings management for security, " <>
              "LLM providers, system preferences, and user management.",
          type: "website"
        }

      String.starts_with?(route, "/system/") ->
        %{
          title: "System Monitoring - Prismatic",
          description:
            "Real-time system health monitoring with CPU, memory, storage, and " <>
              "performance analytics. Interactive dashboards with historical trends.",
          type: "website"
        }

      String.starts_with?(route, "/analytics/") ->
        %{
          title: "Analytics Dashboard - Prismatic",
          description:
            "Performance analytics with throughput metrics, latency distribution, " <>
              "and BI-pattern dashboards for operational intelligence.",
          type: "website"
        }

      String.starts_with?(route, "/kernel/") ->
        %{
          title: "Kernel Operations - Prismatic",
          description:
            "Platform kernel management with agent coordination, blackboard patterns, " <>
              "LLM integration, and system oversight capabilities.",
          type: "website"
        }

      String.starts_with?(route, "/hub/dd/graph") ->
        %{
          title: "DD Graph Explorer - Entity Relationships - Prismatic",
          description:
            "Interactive graph visualization of entity relationships. Explore ownership, " <>
              "directorships, and financial connections across persons, companies, and domains.",
          type: "website"
        }

      String.starts_with?(route, "/hub/dd/investigate") ->
        %{
          title: "Quick Investigation - OSINT Due Diligence - Prismatic",
          description:
            "Launch real-time OSINT investigations against any target: company ICO, person name, " <>
              "domain, email, or IP. Multi-source intelligence with risk scoring and audit trail.",
          type: "website"
        }

      String.starts_with?(route, "/hub/dd/") ->
        %{
          title: "Due Diligence - Prismatic",
          description:
            "Comprehensive due diligence platform with case management, entity investigations, " <>
              "graph exploration, and multi-source OSINT intelligence gathering.",
          type: "website"
        }

      String.starts_with?(route, "/hub/") ->
        %{
          title: "Platform Hub - Prismatic",
          description:
            "Central platform hub with due diligence, crisis management, and " <>
              "intelligence operations. Unified access to all platform capabilities.",
          type: "website"
        }

      String.starts_with?(route, "/mycelial/") ->
        %{
          title: "Mycelial Intelligence - Prismatic",
          description:
            "Living intelligence system with consciousness monitoring, self-evolution, " <>
              "subsystem coordination, and autonomous pattern propagation.",
          type: "website"
        }

      String.starts_with?(route, "/validation/") ->
        %{
          title: "Validation Engine - Prismatic",
          description:
            "Multi-engine validation with Lean4, Prolog, and Nabla engines. " <>
              "Real-time validation status and comprehensive quality metrics.",
          type: "website"
        }

      String.starts_with?(route, "/czech-legal/") ->
        %{
          title: "Czech Legal Intelligence - Prismatic",
          description:
            "Czech company verification with ARES, Justice.cz, and ISIR integration. " <>
              "Complete legal due diligence with ownership structures and court cases.",
          type: "website"
        }

      String.starts_with?(route, "/hub/agents/") ->
        %{
          title: "Agent Registry - Prismatic",
          description:
            "Comprehensive agent registry with hierarchical organization, capability mapping, " <>
              "execution monitoring, and performance analytics.",
          type: "website"
        }

      String.starts_with?(route, "/dashboard") ->
        %{
          title: "Dashboard - Prismatic Platform",
          description:
            "Real-time business intelligence dashboard with operations monitoring, " <>
              "system health, and performance analytics with Chart.js visualizations.",
          type: "website"
        }

      true ->
        %{}
    end
  end

  @doc """
  Renders Open Graph meta tags for given metadata.

  ## Examples

      iex> metadata = PrismaticWeb.SocialMeta.for_route("/dashboard")
      iex> PrismaticWeb.SocialMeta.og_tags(metadata)
  """
  @spec og_tags(term()) :: term()
  def og_tags(metadata) do
    [
      {:meta, [property: "og:title", content: metadata.title], []},
      {:meta, [property: "og:description", content: metadata.description], []},
      {:meta, [property: "og:image", content: metadata.image], []},
      {:meta, [property: "og:type", content: metadata.type], []},
      {:meta, [property: "og:site_name", content: "Prismatic Platform"], []}
    ]
  end

  @doc """
  Renders Twitter Card meta tags for given metadata.

  ## Examples

      iex> metadata = PrismaticWeb.SocialMeta.for_route("/dashboard")
      iex> PrismaticWeb.SocialMeta.twitter_tags(metadata)
  """
  @spec twitter_tags(term()) :: term()
  def twitter_tags(metadata) do
    [
      {:meta, [name: "twitter:card", content: metadata.twitter_card], []},
      {:meta, [name: "twitter:site", content: metadata.twitter_site], []},
      {:meta, [name: "twitter:title", content: metadata.title], []},
      {:meta, [name: "twitter:description", content: metadata.description], []},
      {:meta, [name: "twitter:image", content: metadata.image], []}
    ]
  end

  @doc """
  Returns all social meta tags (OG + Twitter) as a list of tuples.

  ## Examples

      iex> PrismaticWeb.SocialMeta.all_tags("/dashboard")
      [{:meta, [...], []}, ...]
  """
  @spec all_tags(term()) :: list()
  def all_tags(route) do
    metadata = for_route(route)
    og_tags(metadata) ++ twitter_tags(metadata)
  end

  @doc """
  Generates social meta tags from provided metadata map.

  ## Examples

      iex> PrismaticWeb.SocialMeta.generate_tags(%{title: "Test", description: "Test desc"})
      [{:meta, [...], []}, ...]
  """
  @spec generate_tags(map()) :: list()
  def generate_tags(custom_metadata) do
    metadata = Map.merge(@default_meta, custom_metadata)
    og_tags(metadata) ++ twitter_tags(metadata)
  end
end
