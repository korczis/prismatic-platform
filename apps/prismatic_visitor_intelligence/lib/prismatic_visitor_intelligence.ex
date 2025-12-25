defmodule PrismaticVisitorIntelligence do
  @moduledoc """
  HAWKEYE - B2B Visitor Intelligence System

  A production-ready visitor intelligence system for B2B analytics providing:

  - Real-time visitor tracking and session management
  - Company identification from IP intelligence
  - Engagement and intent scoring
  - Role hypothesis inference with epistemic guardrails
  - GDPR-compliant data handling with abstention protocols

  ## Architecture

  The system uses a Broadway pipeline for high-throughput event ingestion,
  with GenStage coordinators for multi-source enrichment and Flow
  transformations for parallel analytics.

  ## Epistemic Honesty

  This system implements the Nabla Infinity epistemic framework:
  - All inferences are marked as hypotheses, not verified facts
  - Abstention is preferred over false confidence manufacturing
  - Full provenance tracking for all data sources
  - GDPR-compliant PII handling based on confidence thresholds

  ## Usage

      # Start a visitor session
      {:ok, session} = PrismaticVisitorIntelligence.start_session(%{
        ip_address: "203.0.113.42",
        user_agent: "Mozilla/5.0...",
        referrer: "https://google.com"
      })

      # Record a page view
      {:ok, session} = PrismaticVisitorIntelligence.record_pageview(session.session_id, %{
        page_url: "/pricing",
        time_on_page_ms: 45000
      })

      # Get visitor intelligence
      {:ok, intel} = PrismaticVisitorIntelligence.get_intelligence(session.session_id)

  """

  alias PrismaticVisitorIntelligence.Context

  @doc """
  Start a new visitor session.
  """
  @spec start_session(map()) :: {:ok, map()} | {:error, term()}
  def start_session(attrs) do
    Context.get_or_create_session(attrs)
  end

  @doc """
  Record a page view for a session.
  """
  @spec record_pageview(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def record_pageview(session_id, event_data) do
    with {:ok, session} <- Context.get_session(session_id) do
      Context.update_session(session, event_data)
    end
  end

  @doc """
  Get comprehensive visitor intelligence.
  """
  @spec get_intelligence(String.t()) :: {:ok, map()} | {:error, term()}
  def get_intelligence(session_id) do
    Context.get_visitor_intelligence(session_id)
  end

  @doc """
  List active sessions with optional filters.
  """
  @spec list_active_sessions(keyword()) :: [map()]
  def list_active_sessions(opts \\ []) do
    Context.list_active_sessions(opts)
  end

  @doc """
  Get dashboard statistics.
  """
  @spec get_dashboard_stats() :: {:ok, map()} | {:error, term()}
  def get_dashboard_stats do
    Context.get_dashboard_stats()
  end

  @doc """
  Search visitors.
  """
  @spec search_visitors(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_visitors(query, opts \\ []) do
    Context.search_visitors(query, opts)
  end
end
