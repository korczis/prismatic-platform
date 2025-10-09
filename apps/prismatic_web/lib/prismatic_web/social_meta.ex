defmodule PrismaticWeb.SocialMeta do
  @moduledoc """
  Social media meta tags (Open Graph, Twitter Cards) for all pages.

  Provides page-specific metadata for optimal social sharing experience.
  Each page has custom title, description, image, and type configurations.
  """

  @default_meta %{
    title: "Prismatic Platform - Professional Intelligence & Data Management",
    description:
      "Enterprise-grade intelligence platform with OSINT, legal research, validation engines, " <>
        "real-time monitoring, and advanced analytics. Built with Elixir/Phoenix LiveView.",
    image: "/images/og-image.png",
    type: "website",
    twitter_card: "summary_large_image",
    twitter_site: "@PrismaticPlatform"
  }

  @doc """
  Returns social media metadata for a given route.

  ## Examples

      iex> PrismaticWeb.SocialMeta.for_route("/dashboard")
      %{title: "Real-Time Dashboard - Prismatic", ...}
  """
  def for_route(route) do
    metadata =
      case route do
        "/" ->
          %{
            title: "Prismatic Platform - Next-Gen Intelligence & Data Management",
            description:
              "Enterprise intelligence platform combining OSINT, legal research, validation engines, " <>
                "and real-time analytics. Built with fault-tolerant Elixir/Phoenix architecture.",
            type: "website"
          }

        "/dashboard" ->
          %{
            title: "Real-Time Dashboard - Prismatic Platform",
            description:
              "Live business intelligence dashboard with operations per second, system health monitoring, " <>
                "and performance analytics. Chart.js visualizations with real-time updates.",
            type: "website"
          }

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

        # Agent Management
        "/agents" ->
          %{
            title: "Agent Registry - 180+ Specialized Agents - Prismatic",
            description:
              "Comprehensive agent registry with hierarchical organization, capability mapping, " <>
                "and execution monitoring. From elite commandos to domain specialists.",
            type: "website"
          }

        "/agents/executions" ->
          %{
            title: "Agent Executions - Task Monitoring - Prismatic",
            description:
              "Monitor agent task executions with real-time status, performance metrics, and " <>
                "result tracking. Detailed execution logs and error analysis.",
            type: "website"
          }

        # Czech Legal Intelligence
        "/czech-legal" ->
          %{
            title: "Czech Legal Intelligence - Justice.cz Integration - Prismatic",
            description:
              "Comprehensive Czech legal data intelligence with Justice.cz, ARES, ISIR integration. " <>
                "Company registry, court cases, insolvency proceedings, and executor database.",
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

        # Knowledge Base
        "/knowledge" ->
          %{
            title: "Knowledge Base - Documentation Hub - Prismatic",
            description:
              "Comprehensive documentation with API references, architectural guides, agent " <>
                "specifications, and best practices. Search across 835+ documents.",
            type: "website"
          }

        "/knowledge/api" ->
          %{
            title: "API Documentation - Integration Guide - Prismatic",
            description:
              "Complete API documentation with endpoints, authentication, rate limits, and " <>
                "integration examples. REST and WebSocket API references.",
            type: "website"
          }

        # Specialized Features
        "/google-dorks" ->
          %{
            title: "Google Dorking - Advanced Search Operations - Prismatic",
            description:
              "Advanced Google dorking with 50+ specialized operators, automated query generation, " <>
                "and result analysis. Discover hidden data and security vulnerabilities.",
            type: "website"
          }

        "/email-osint" ->
          %{
            title: "Email OSINT - Digital Footprint Analysis - Prismatic",
            description:
              "Comprehensive email intelligence with breach detection, social profile discovery, " <>
                "and digital footprint analysis. Multi-source correlation and verification.",
            type: "website"
          }

        "/link-analysis" ->
          %{
            title: "Link Analysis - Network Visualization - Prismatic",
            description:
              "Interactive network visualization with relationship mapping, pattern detection, " <>
                "and centrality analysis. Discover hidden connections and influence networks.",
            type: "website"
          }

        "/operations-center" ->
          %{
            title: "Operations Center - Mission Control - Prismatic",
            description:
              "Centralized operations management with real-time monitoring, task coordination, " <>
                "and incident response. Multi-domain oversight and tactical command.",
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

        # Labs & Experiments
        "/labs" ->
          %{
            title: "Labs - Experimental Features - Prismatic",
            description:
              "Experimental features and beta functionality. Test new capabilities, provide " <>
                "feedback, and influence platform development direction.",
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

        # Default fallback
        _ ->
          %{}
      end

    Map.merge(@default_meta, metadata)
  end

  @doc """
  Renders Open Graph meta tags for given metadata.

  ## Examples

      iex> metadata = PrismaticWeb.SocialMeta.for_route("/dashboard")
      iex> PrismaticWeb.SocialMeta.og_tags(metadata)
  """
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
  def all_tags(route) do
    metadata = for_route(route)
    og_tags(metadata) ++ twitter_tags(metadata)
  end
end
