defmodule PrismaticVisitorIntelligence do
  @moduledoc """
  PrismaticVisitorIntelligence - B2B Visitor Intelligence System.

  ## Overview

  A high-performance, production-grade B2B visitor identification and analytics system
  that transforms anonymous website visitors into actionable business intelligence.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────────────┐
  │                    VISITOR INTELLIGENCE PIPELINE                                 │
  ├─────────────────────────────────────────────────────────────────────────────────┤
  │                                                                                  │
  │  ┌──────────────┐   ┌──────────────┐   ┌──────────────┐   ┌──────────────┐     │
  │  │   Tracking   │   │   Broadway   │   │   GenStage   │   │     Flow     │     │
  │  │    Pixel     │──▶│   Pipeline   │──▶│ Coordinator  │──▶│ Transformer  │     │
  │  │   Events     │   │  (Ingest)    │   │ (Enrich)     │   │  (Analyze)   │     │
  │  └──────────────┘   └──────────────┘   └──────────────┘   └──────────────┘     │
  │         │                  │                  │                  │              │
  │         ▼                  ▼                  ▼                  ▼              │
  │  ┌─────────────────────────────────────────────────────────────────────────┐   │
  │  │                         ENRICHMENT LAYER                                 │   │
  │  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐      │   │
  │  │  │    IP    │ │  Domain  │ │ Company  │ │  Reverse │ │   Geo    │      │   │
  │  │  │   Intel  │ │   Intel  │ │  Lookup  │ │    DNS   │ │   Intel  │      │   │
  │  │  └──────────┘ └──────────┘ └──────────┘ └──────────┘ └──────────┘      │   │
  │  └─────────────────────────────────────────────────────────────────────────┘   │
  │         │                                                                       │
  │         ▼                                                                       │
  │  ┌─────────────────────────────────────────────────────────────────────────┐   │
  │  │                        STORAGE LAYER                                     │   │
  │  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────┐                   │   │
  │  │  │PostgreSQL│ │Meilisearch│ │  KuzuDB  │ │   ETS    │                   │   │
  │  │  │ (Primary)│ │ (Search) │ │ (Graph)  │ │ (Cache)  │                   │   │
  │  │  └──────────┘ └──────────┘ └──────────┘ └──────────┘                   │   │
  │  └─────────────────────────────────────────────────────────────────────────┘   │
  │         │                                                                       │
  │         ▼                                                                       │
  │  ┌─────────────────────────────────────────────────────────────────────────┐   │
  │  │                       MYCELIAL NETWORK                                   │   │
  │  │  Cross-domain coordination, signal propagation, emergent intelligence    │   │
  │  └─────────────────────────────────────────────────────────────────────────┘   │
  │                                                                                  │
  └─────────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Features

  - **High-Throughput Ingestion**: Broadway pipeline handles 10K+ events/second
  - **Multi-Source Enrichment**: GenStage coordinates parallel lookups
  - **Flow Transformations**: Parallel data processing with backpressure
  - **GDPR Compliance**: Built-in consent management and data retention
  - **Real-time Analytics**: LiveView dashboard with streaming updates
  - **Mycelial Integration**: Cross-domain intelligence coordination

  ## Quick Start

      # Track a visitor event
      PrismaticVisitorIntelligence.track_event(%{
        ip_address: "203.0.113.42",
        user_agent: "Mozilla/5.0...",
        page_url: "/pricing",
        referrer: "https://google.com",
        timestamp: DateTime.utc_now()
      })

      # Get visitor intelligence
      {:ok, intel} = PrismaticVisitorIntelligence.get_visitor_intel("session_123")

      # Query company visitors
      {:ok, visitors} = PrismaticVisitorIntelligence.list_company_visitors("acme-corp")

  ## Configuration

      config :prismatic_visitor_intelligence,
        enable_enrichment: true,
        enrichment_providers: [:ip_api, :clearbit, :maxmind],
        compliance_mode: :gdpr,
        retention_days: 365,
        broadway_concurrency: 10,
        genstage_producers: 4

  """

  alias PrismaticVisitorIntelligence.{
    Context,
    Pipeline.BroadwayPipeline,
    Compliance.DecisionEngine
  }

  @type visitor_event :: %{
          ip_address: String.t(),
          user_agent: String.t(),
          page_url: String.t(),
          referrer: String.t() | nil,
          timestamp: DateTime.t(),
          metadata: map()
        }

  @type visitor_intel :: %{
          session_id: String.t(),
          visitor: map(),
          company: map() | nil,
          enrichment: map(),
          intent_score: float(),
          engagement_score: float()
        }

  @doc """
  Track a visitor event through the pipeline.

  Events are processed asynchronously through:
  1. Broadway ingestion (rate limiting, validation)
  2. Compliance check (consent, GDPR)
  3. GenStage enrichment (IP, company, domain lookup)
  4. Flow transformation (scoring, analytics)
  5. Storage (PostgreSQL, Meilisearch, KuzuDB)

  ## Examples

      iex> PrismaticVisitorIntelligence.track_event(%{
      ...>   ip_address: "203.0.113.42",
      ...>   user_agent: "Mozilla/5.0...",
      ...>   page_url: "/pricing",
      ...>   timestamp: DateTime.utc_now()
      ...> })
      {:ok, "evt_abc123"}

  """
  @spec track_event(visitor_event()) :: {:ok, String.t()} | {:error, term()}
  def track_event(event) do
    with {:ok, validated} <- validate_event(event),
         {:ok, :allowed} <- DecisionEngine.check_consent(validated),
         {:ok, event_id} <- BroadwayPipeline.push_event(validated) do
      {:ok, event_id}
    end
  end

  @doc """
  Track multiple visitor events in batch.

  Optimized for high-throughput ingestion with backpressure handling.

  ## Examples

      events = [event1, event2, event3]
      {:ok, count} = PrismaticVisitorIntelligence.track_events(events)

  """
  @spec track_events([visitor_event()]) :: {:ok, non_neg_integer()} | {:error, term()}
  def track_events(events) when is_list(events) do
    BroadwayPipeline.push_events(events)
  end

  @doc """
  Get comprehensive visitor intelligence for a session.

  ## Examples

      {:ok, intel} = PrismaticVisitorIntelligence.get_visitor_intel("session_123")
      intel.company.name
      # => "Acme Corporation"

  """
  @spec get_visitor_intel(String.t()) :: {:ok, visitor_intel()} | {:error, :not_found}
  def get_visitor_intel(session_id) do
    Context.get_visitor_intelligence(session_id)
  end

  @doc """
  List all visitors from a specific company.

  ## Examples

      {:ok, visitors} = PrismaticVisitorIntelligence.list_company_visitors("acme-corp")

  """
  @spec list_company_visitors(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_company_visitors(company_id, opts \\ []) do
    Context.list_visitors_by_company(company_id, opts)
  end

  @doc """
  Get real-time visitor analytics.

  ## Examples

      {:ok, analytics} = PrismaticVisitorIntelligence.get_analytics()
      analytics.active_visitors
      # => 142

  """
  @spec get_analytics(keyword()) :: {:ok, map()}
  def get_analytics(opts \\ []) do
    Context.get_realtime_analytics(opts)
  end

  @doc """
  Search visitors across all dimensions.

  Uses Meilisearch for full-text search with faceted filtering.

  ## Examples

      {:ok, results} = PrismaticVisitorIntelligence.search("technology", limit: 50)

  """
  @spec search(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search(query, opts \\ []) do
    Context.search_visitors(query, opts)
  end

  @doc """
  Get the relationship graph for a visitor.

  Returns company relationships, related visitors, and connection patterns
  using KuzuDB graph database.

  ## Examples

      {:ok, graph} = PrismaticVisitorIntelligence.get_visitor_graph("visitor_123")

  """
  @spec get_visitor_graph(String.t()) :: {:ok, map()} | {:error, term()}
  def get_visitor_graph(visitor_id) do
    Context.get_visitor_relationship_graph(visitor_id)
  end

  @doc """
  Export visitor data for a company (GDPR data portability).

  ## Examples

      {:ok, export} = PrismaticVisitorIntelligence.export_company_data("acme-corp")

  """
  @spec export_company_data(String.t(), keyword()) :: {:ok, binary()} | {:error, term()}
  def export_company_data(company_id, opts \\ []) do
    Context.export_data(company_id, opts)
  end

  @doc """
  Delete visitor data (GDPR right to erasure).

  ## Examples

      :ok = PrismaticVisitorIntelligence.delete_visitor_data("visitor_123")

  """
  @spec delete_visitor_data(String.t()) :: :ok | {:error, term()}
  def delete_visitor_data(visitor_id) do
    Context.delete_visitor(visitor_id)
  end

  # Private functions

  @spec validate_event(map()) :: {:ok, map()} | {:error, term()}
  defp validate_event(event) do
    required_fields = [:ip_address, :page_url, :timestamp]

    missing =
      required_fields
      |> Enum.reject(&Map.has_key?(event, &1))

    case missing do
      [] ->
        normalized = normalize_event(event)
        {:ok, normalized}

      missing_fields ->
        {:error, {:missing_fields, missing_fields}}
    end
  end

  @spec normalize_event(map()) :: map()
  defp normalize_event(event) do
    event
    |> Map.put_new(:event_id, generate_event_id())
    |> Map.put_new(:session_id, generate_session_id(event))
    |> Map.put_new(:metadata, %{})
    |> Map.put_new(:referrer, nil)
    |> Map.put_new(:user_agent, "Unknown")
    |> Map.update(:timestamp, DateTime.utc_now(), fn ts ->
      if is_struct(ts, DateTime), do: ts, else: DateTime.utc_now()
    end)
    |> Map.update(:timestamp, DateTime.utc_now(), &DateTime.truncate(&1, :second))
  end

  @spec generate_event_id() :: String.t()
  defp generate_event_id do
    "evt_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)
  end

  @spec generate_session_id(map()) :: String.t()
  defp generate_session_id(%{ip_address: ip, user_agent: ua}) do
    hash = :crypto.hash(:sha256, "#{ip}:#{ua}")
    "sess_" <> Base.encode16(binary_part(hash, 0, 8), case: :lower)
  end

  defp generate_session_id(_), do: "sess_" <> Base.encode32(:crypto.strong_rand_bytes(8), padding: false, case: :lower)
end
