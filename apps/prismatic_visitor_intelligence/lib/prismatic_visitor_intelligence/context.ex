# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticVisitorIntelligence.Context do
  @moduledoc """
  Context module for Visitor Intelligence.

  Provides the full API for visitor intelligence operations:
  - Session management
  - Company profiles
  - Visitor analytics
  - Search and filtering
  - Data export (GDPR)
  - Relationship graphs
  """

  require Logger

  alias PrismaticVisitorIntelligence.{Cache, Telemetry}
  alias PrismaticVisitorIntelligence.Schemas.{
    VisitorSession,
    CompanyProfile
  }
  alias PrismaticVisitorIntelligence.Scoring.{EngagementScorer, IntentAnalyzer}
  alias PrismaticVisitorIntelligence.Enrichment.{
    IPIntelligence,
    CompanyLookup,
    GeoIntelligence
  }

  @cache_table :visitor_sessions
  @company_cache :visitor_company_profiles
  @enrichment_cache :visitor_enrichment_cache

  # Session Management

  @doc """
  Get or create a visitor session.

  ## Examples

      {:ok, session} = Context.get_or_create_session(%{
        session_id: "sess_abc123",
        visitor_fingerprint: "fp_xyz",
        ip_address: "203.0.113.42"
      })

  """
  @spec get_or_create_session(map()) :: {:ok, VisitorSession.t()} | {:error, term()}
  def get_or_create_session(attrs) do
    session_id = Map.get(attrs, :session_id) || generate_session_id()
    cache_key = "session:#{session_id}"

    case Cache.get(@cache_table, cache_key) do
      {:ok, session} ->
        {:ok, session}

      {:error, :not_found} ->
        now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
        fingerprint = Map.get(attrs, :visitor_fingerprint) || generate_fingerprint(attrs)
        session = %VisitorSession{
          session_id: session_id,
          fingerprint: fingerprint,
          ip_address: Map.get(attrs, :ip_address),
          user_agent: Map.get(attrs, :user_agent),
          device_type: detect_device_type(Map.get(attrs, :user_agent)),
          first_seen_at: now,
          last_activity_at: now,
          page_views: 0,
          total_duration_ms: 0,
          engagement_score: 0.0,
          intent_score: 0.0,
          is_active: true,
          referrer_domain: Map.get(attrs, :referrer_domain),
          metadata: %{
            is_bot: detect_bot(Map.get(attrs, :user_agent)),
            pages_visited: []
          }
        }

        Cache.put(@cache_table, cache_key, session, ttl: :timer.hours(24))
        {:ok, session}
    end
  end

  @doc """
  Update session with new event data.
  """
  @spec update_session(VisitorSession.t(), map()) :: {:ok, VisitorSession.t()}
  def update_session(%VisitorSession{} = session, event_data) do
    # Calculate scores
    engagement_score = EngagementScorer.calculate(event_data)
    intent_score = IntentAnalyzer.calculate(event_data)

    # Update pages_visited in metadata
    pages_visited = get_in(session.metadata || %{}, [:pages_visited]) || []
    updated_pages = [Map.get(event_data, :page_url) | pages_visited] |> Enum.uniq() |> Enum.take(100)
    updated_metadata = Map.put(session.metadata || %{}, :pages_visited, updated_pages)

    updated_session = %{session |
      last_activity_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second),
      page_views: session.page_views + 1,
      engagement_score: engagement_score,
      intent_score: intent_score,
      metadata: updated_metadata
    }

    # Update cache
    cache_key = "session:#{session.session_id}"
    Cache.put(@cache_table, cache_key, updated_session, ttl: :timer.hours(24))

    # Emit telemetry
    Telemetry.emit_score(:engagement, engagement_score)
    Telemetry.emit_score(:intent, intent_score)

    {:ok, updated_session}
  end

  @doc """
  Get session by ID.
  """
  @spec get_session(String.t()) :: {:ok, VisitorSession.t()} | {:error, :not_found}
  def get_session(session_id) do
    cache_key = "session:#{session_id}"
    Cache.get(@cache_table, cache_key)
  end

  @doc """
  List active sessions.
  """
  @spec list_active_sessions(keyword()) :: [VisitorSession.t()]
  def list_active_sessions(opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    min_engagement = Keyword.get(opts, :min_engagement, 0.0)

    # Get from cache (in production, would query database)
    # Handle both {key, session} tuples and {key, session, timestamp} tuples
    :ets.tab2list(@cache_table)
    |> Enum.map(fn
      {_key, session} -> session
      {_key, session, _timestamp} -> session
    end)
    |> Enum.filter(fn session ->
      is_struct(session, VisitorSession) and session.engagement_score >= min_engagement
    end)
    |> Enum.sort_by(& &1.last_activity_at, {:desc, NaiveDateTime})
    |> Enum.take(limit)
  end

  # Visitor Intelligence

  @doc """
  Get comprehensive visitor intelligence for a session.
  """
  @spec get_visitor_intelligence(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_visitor_intelligence(session_id) do
    with {:ok, session} <- get_session(session_id) do
      # Get enrichment data
      enrichment = get_enrichment(session.ip_address)

      # Get company profile if identified
      company = if session.company_profile_id do
        case get_company_profile(session.company_profile_id) do
          {:ok, profile} -> profile
          _ -> nil
        end
      end

      # Extract metadata fields
      metadata = session.metadata || %{}

      # Get role inference from session metadata (set by Broadway pipeline)
      role_inference = Map.get(metadata, :role_inference, %{})

      # Check for abstention in role inference
      abstention = Map.get(role_inference, :abstention)

      intel = build_intelligence_response(
        session_id,
        session,
        metadata,
        company,
        enrichment,
        role_inference,
        abstention
      )

      {:ok, intel}
    end
  end

  # Helper function to build intelligence response with abstention handling
  defp build_intelligence_response(
         session_id,
         session,
         metadata,
         company,
         enrichment,
         role_inference,
         abstention
       ) do
    base_response = %{
      session_id: session_id,
      visitor: %{
        fingerprint: session.fingerprint,
        ip_address: session.ip_address,
        user_agent: session.user_agent,
        device_type: session.device_type || Map.get(metadata, :device_type, "unknown"),
        is_bot: Map.get(metadata, :is_bot, false),
        first_seen: session.first_seen_at,
        last_seen: session.last_activity_at,
        page_views: session.page_views,
        pages_visited: Map.get(metadata, :pages_visited, [])
      },
      company: company,
      enrichment: enrichment,
      intent_score: session.intent_score,
      engagement_score: session.engagement_score,
      intent_classification: IntentAnalyzer.classify_intent(session.intent_score),
      recommended_actions: IntentAnalyzer.recommended_actions(session.intent_score),
      geo: Map.get(enrichment, :geo)
    }

    # Add role inference or abstention information
    response_with_role =
      case abstention do
        %{state: abstention_state}
        when abstention_state in [:unknown, :insufficient_confidence, :legal_risk_threshold] ->
          # Hard abstention - no role inference available
          Map.merge(base_response, %{
            abstention: %{
              state: abstention_state,
              reason: abstention.reason,
              signal_density: abstention.signal_density,
              quality_score: abstention.quality_score,
              conflicts: abstention.conflicts,
              entropy: abstention.entropy,
              epistemic_status: abstention.epistemic_status
            },
            role_inference: nil,
            primary_role: nil
          })

        %{state: :role_cluster_only} ->
          # Partial abstention - cluster available but not specific role
          Map.merge(base_response, %{
            abstention: %{
              state: :role_cluster_only,
              reason: abstention.reason,
              role_cluster: abstention.role_cluster,
              candidate_roles: abstention.candidate_roles,
              signal_density: abstention.signal_density,
              entropy: abstention.entropy,
              epistemic_status: abstention.epistemic_status
            },
            role_inference: nil,
            primary_role: nil,
            role_cluster: abstention.role_cluster,
            candidate_roles: abstention.candidate_roles
          })

        _ ->
          # No abstention or :proceed - include role inference if available
          if role_inference != %{} and Map.get(role_inference, :primary_role) do
            Map.merge(base_response, %{
              abstention: Map.get(role_inference, :abstention),
              role_inference: role_inference,
              primary_role: Map.get(role_inference, :primary_role),
              role_confidence: Map.get(role_inference.primary_role, :confidence),
              role_indicators: Map.get(role_inference, :indicators),
              role_recommendations: Map.get(role_inference, :recommendations)
            })
          else
            # No role inference yet (data still being processed)
            Map.put(base_response, :role_inference, :processing)
          end
      end

    # Add epistemic provenance metadata
    Map.put(response_with_role, :_provenance, build_provenance(company, enrichment, abstention, role_inference))
  end

  defp build_provenance(company, enrichment, abstention, role_inference) do
    base_provenance = %{
      company_data: %{
        source: "ip_lookup",
        reliability: "tier_3_heuristic",
        accuracy: "~40-50%",
        method: "IP address geolocation + business registry match",
        epistemic_status: (company && "inferred") || "unavailable",
        notes: "Company association based on IP lookup. Not confirmed identification."
      },
      intent_score: %{
        source: "behavioral_heuristics",
        reliability: "tier_3_heuristic",
        method: "Fixed-weight scoring algorithm (not ML)",
        epistemic_status: "heuristic_calculation",
        notes: "Score derived from page visit patterns. Not validated with ground truth."
      },
      engagement_score: %{
        source: "behavioral_heuristics",
        reliability: "tier_3_heuristic",
        method: "Time-on-site + interaction patterns",
        epistemic_status: "heuristic_calculation",
        notes: "Calculated from observable behavior. Cannot determine actual interest."
      },
      enrichment_data: %{
        source: (enrichment && "external_api") || "unavailable",
        reliability: (enrichment && "tier_2_external_api") || "tier_4_abstain",
        provider: enrichment && Map.get(enrichment, :provider),
        epistemic_status: (enrichment && "external_claim") || "unavailable",
        notes: "Third-party data. Not independently verified."
      },
      generated_at: DateTime.utc_now()
    }

    # Add role inference provenance if available
    role_provenance =
      cond do
        abstention && abstention.state != :proceed ->
          %{
            source: "abstention_engine",
            reliability: "tier_4_abstain",
            epistemic_status: "abstained",
            abstention_reason: abstention.reason,
            abstention_state: abstention.state,
            signal_density: abstention.signal_density,
            quality_score: abstention.quality_score,
            notes:
              "Insufficient data quality for role inference. System abstained to prevent false claims."
          }

        role_inference != %{} and Map.get(role_inference, :primary_role) ->
          %{
            source: "role_hypothesis_engine",
            reliability: "tier_3_heuristic",
            method: "Fixed-weight behavioral pattern matching (not ML)",
            epistemic_status: "heuristic_hypothesis",
            confidence: Map.get(role_inference.primary_role, :confidence),
            notes:
              "Role hypothesis from behavioral patterns. Not validated. Cannot identify individuals or verify job titles."
          }

        true ->
          %{
            source: "role_hypothesis_engine",
            reliability: "tier_4_abstain",
            epistemic_status: "processing",
            notes: "Role inference not yet available - data still being processed."
          }
      end

    Map.put(base_provenance, :role_inference, role_provenance)
  end

  # Company Profiles

  @doc """
  Get or create company profile.
  """
  @spec get_or_create_company(map()) :: {:ok, CompanyProfile.t()} | {:error, term()}
  def get_or_create_company(attrs) do
    domain = Map.get(attrs, :domain)
    cache_key = "company:#{domain}"

    case Cache.get(@company_cache, cache_key) do
      {:ok, company} ->
        {:ok, company}

      {:error, :not_found} ->
        now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
        company = %CompanyProfile{
          company_id: CompanyProfile.generate_company_id(domain),
          domain: domain,
          name: Map.get(attrs, :name, domain),
          industry: Map.get(attrs, :industry),
          employee_count: Map.get(attrs, :employee_count),
          revenue_range: Map.get(attrs, :revenue_range),
          technologies: Map.get(attrs, :technologies, []),
          lead_score: calculate_lead_score(attrs),
          metadata: %{
            first_seen: now,
            last_seen: now,
            total_sessions: 1
          }
        }

        Cache.put(@company_cache, cache_key, company, ttl: :timer.hours(168))
        {:ok, company}
    end
  end

  @doc """
  Get company profile by ID or domain.
  """
  @spec get_company_profile(String.t()) :: {:ok, CompanyProfile.t()} | {:error, :not_found}
  def get_company_profile(id_or_domain) do
    # Try by domain first
    cache_key = "company:#{id_or_domain}"
    case Cache.get(@company_cache, cache_key) do
      {:ok, company} -> {:ok, company}
      _ -> {:error, :not_found}
    end
  end

  @doc """
  List visitors by company.
  """
  @spec list_visitors_by_company(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def list_visitors_by_company(company_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)

    # Get all sessions associated with this company
    sessions = :ets.tab2list(@cache_table)
      |> Enum.map(fn {_key, session} -> session end)
      |> Enum.filter(fn session ->
        is_struct(session, VisitorSession) and session.company_profile_id == company_id
      end)
      |> Enum.sort_by(& &1.last_activity_at, {:desc, NaiveDateTime})
      |> Enum.take(limit)
      |> Enum.map(&session_to_visitor_summary/1)

    {:ok, sessions}
  end

  # Analytics

  @doc """
  Get real-time analytics.
  """
  @spec get_realtime_analytics(keyword()) :: {:ok, map()}
  def get_realtime_analytics(opts \\ []) do
    time_window = Keyword.get(opts, :time_window, :timer.minutes(30))
    cutoff = NaiveDateTime.add(NaiveDateTime.utc_now(), -div(time_window, 1000), :second)

    sessions = list_active_sessions(limit: 10_000)

    active_sessions = Enum.filter(sessions, fn s ->
      NaiveDateTime.compare(s.last_activity_at, cutoff) == :gt
    end)

    analytics = %{
      active_visitors: length(active_sessions),
      total_sessions: length(sessions),
      avg_engagement_score: calculate_avg(sessions, :engagement_score),
      avg_intent_score: calculate_avg(sessions, :intent_score),
      high_intent_visitors: Enum.count(active_sessions, & &1.intent_score >= 0.6),
      companies_identified: count_unique_companies(sessions),
      top_pages: get_top_pages(sessions),
      traffic_sources: get_traffic_sources(sessions),
      device_breakdown: get_device_breakdown(sessions),
      intent_distribution: get_intent_distribution(sessions)
    }

    {:ok, analytics}
  end

  # Search

  @doc """
  Search visitors using full-text search.
  """
  @spec search_visitors(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_visitors(query, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    # Simple search implementation (in production, use Meilisearch)
    sessions = list_active_sessions(limit: 1000)

    results = sessions
      |> Enum.filter(fn session ->
        metadata = session.metadata || %{}
        pages_visited = Map.get(metadata, :pages_visited, [])
        searchable = "#{session.ip_address} #{session.user_agent} #{Enum.join(pages_visited, " ")}"
        String.contains?(String.downcase(searchable), String.downcase(query))
      end)
      |> Enum.take(limit)
      |> Enum.map(&session_to_visitor_summary/1)

    {:ok, results}
  end

  # Graph Queries

  @doc """
  Get visitor relationship graph.
  """
  @spec get_visitor_relationship_graph(String.t()) :: {:ok, map()} | {:error, term()}
  def get_visitor_relationship_graph(visitor_id) do
    # Get visitor session
    case get_session(visitor_id) do
      {:ok, session} ->
        # Extract fingerprint from metadata
        metadata = session.metadata || %{}
        fingerprint = Map.get(metadata, :fingerprint)

        # Build relationship graph
        graph = %{
          visitor: %{
            id: fingerprint,
            ip: session.ip_address,
            sessions: 1
          },
          company: if(session.company_profile_id, do: %{id: session.company_profile_id}, else: nil),
          related_visitors: find_related_visitors(session),
          connection_strength: 0.75
        }

        {:ok, graph}

      error ->
        error
    end
  end

  # Data Export (GDPR)

  @doc """
  Export company data for GDPR compliance.
  """
  @spec export_data(String.t(), keyword()) :: {:ok, binary()} | {:error, term()}
  def export_data(company_id, opts \\ []) do
    format = Keyword.get(opts, :format, :json)

    with {:ok, company} <- get_company_profile(company_id),
         {:ok, visitors} <- list_visitors_by_company(company_id) do
      export = %{
        company: company,
        visitors: visitors,
        exported_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second) |> NaiveDateTime.to_iso8601(),
        format_version: "1.0"
      }

      case format do
        :json -> {:ok, Jason.encode!(export)}
        :csv -> {:ok, export_to_csv(export)}
        _ -> {:error, :unsupported_format}
      end
    end
  end

  @doc """
  Delete visitor data (GDPR right to erasure).
  """
  @spec delete_visitor(String.t()) :: :ok | {:error, term()}
  def delete_visitor(visitor_id) do
    # Delete from cache
    cache_key = "session:#{visitor_id}"
    Cache.delete(@cache_table, cache_key)

    # Delete enrichment data
    enrichment_key = "enrichment:#{visitor_id}"
    Cache.delete(@enrichment_cache, enrichment_key)

    Logger.info("[Context] Deleted visitor data: #{visitor_id}")
    :ok
  end

  # Enrichment

  @doc """
  Get enrichment data for an IP address.
  """
  @spec get_enrichment(String.t()) :: map()
  def get_enrichment(ip_address) do
    cache_key = "enrichment:#{ip_address}"

    case Cache.get(@enrichment_cache, cache_key) do
      {:ok, enrichment} ->
        enrichment

      {:error, :not_found} ->
        # Perform enrichment
        enrichment = perform_enrichment(ip_address)
        Cache.put(@enrichment_cache, cache_key, enrichment, ttl: :timer.hours(24))
        enrichment
    end
  end

  # Private Functions

  defp generate_session_id do
    "sess_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)
  end

  defp generate_fingerprint(%{ip_address: ip, user_agent: ua}) do
    hash = :crypto.hash(:sha256, "#{ip}:#{ua}")
    "fp_" <> Base.encode16(binary_part(hash, 0, 12), case: :lower)
  end

  defp generate_fingerprint(_) do
    "fp_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)
  end

  defp detect_bot(nil), do: false
  defp detect_bot(user_agent) do
    bot_patterns = ~w(bot spider crawler scrapy googlebot bingbot)
    ua_lower = String.downcase(user_agent)
    Enum.any?(bot_patterns, &String.contains?(ua_lower, &1))
  end

  defp detect_device_type(nil), do: "unknown"
  defp detect_device_type(user_agent) do
    ua_lower = String.downcase(user_agent)
    cond do
      String.contains?(ua_lower, ["iphone", "android", "mobile"]) -> "mobile"
      String.contains?(ua_lower, ["ipad", "tablet"]) -> "tablet"
      true -> "desktop"
    end
  end

  defp calculate_lead_score(attrs) do
    base_score = 0.3

    score = base_score
    |> add_score_if(Map.get(attrs, :employee_count) && Map.get(attrs, :employee_count) > 50, 0.2)
    |> add_score_if(Map.get(attrs, :industry) in ["technology", "finance", "healthcare"], 0.15)
    |> add_score_if(not is_nil(Map.get(attrs, :revenue_range)), 0.1)
    |> add_score_if(length(Map.get(attrs, :technologies, [])) > 3, 0.1)

    Float.round(min(1.0, score), 2)
  end

  defp add_score_if(score, true, amount), do: score + amount
  defp add_score_if(score, false, _amount), do: score
  defp add_score_if(score, nil, _amount), do: score

  defp session_to_visitor_summary(session) do
    metadata = session.metadata || %{}
    %{
      session_id: session.session_id,
      fingerprint: session.fingerprint,
      ip_address: session.ip_address,
      device_type: session.device_type || Map.get(metadata, :device_type, "unknown"),
      first_seen: session.first_seen_at,
      last_seen: session.last_activity_at,
      page_views: session.page_views,
      engagement_score: session.engagement_score,
      intent_score: session.intent_score,
      intent_level: IntentAnalyzer.classify_intent(session.intent_score)
    }
  end

  defp calculate_avg([], _field), do: 0.0
  defp calculate_avg(sessions, field) do
    total = Enum.reduce(sessions, 0.0, fn s, acc -> acc + Map.get(s, field, 0.0) end)
    Float.round(total / length(sessions), 3)
  end

  defp count_unique_companies(sessions) do
    sessions
    |> Enum.map(& &1.company_profile_id)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> length()
  end

  defp get_top_pages(sessions) do
    sessions
    |> Enum.flat_map(fn s ->
      metadata = s.metadata || %{}
      Map.get(metadata, :pages_visited, [])
    end)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_page, count} -> count end, :desc)
    |> Enum.take(10)
    |> Map.new()
  end

  defp get_traffic_sources(sessions) do
    sessions
    |> Enum.map(& &1.referrer_domain)
    |> Enum.reject(&is_nil/1)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_source, count} -> count end, :desc)
    |> Enum.take(10)
    |> Map.new()
  end

  defp get_device_breakdown(sessions) do
    sessions
    |> Enum.map(fn s ->
      metadata = s.metadata || %{}
      Map.get(metadata, :device_type, "unknown")
    end)
    |> Enum.frequencies()
  end

  defp get_intent_distribution(sessions) do
    sessions
    |> Enum.map(fn s -> IntentAnalyzer.classify_intent(s.intent_score) end)
    |> Enum.frequencies()
  end

  defp find_related_visitors(session) do
    # Find visitors from same company or similar patterns
    if session.company_profile_id do
      case list_visitors_by_company(session.company_profile_id, limit: 5) do
        {:ok, visitors} -> Enum.reject(visitors, & &1.session_id == session.session_id)
        _ -> []
      end
    else
      []
    end
  end

  defp perform_enrichment(ip_address) do
    # Parallel enrichment
    tasks = [
      Task.async(fn -> {:ip, IPIntelligence.lookup(ip_address)} end),
      Task.async(fn -> {:company, CompanyLookup.lookup(ip_address)} end),
      Task.async(fn -> {:geo, GeoIntelligence.lookup(ip_address)} end)
    ]

    results = Task.await_many(tasks, 10_000)

    Enum.reduce(results, %{}, fn
      {:ip, {:ok, data}}, acc -> Map.put(acc, :ip, data)
      {:company, {:ok, data}}, acc -> Map.put(acc, :company, data)
      {:geo, {:ok, data}}, acc -> Map.put(acc, :geo, data)
      _, acc -> acc
    end)
  end

  defp export_to_csv(export) do
    headers = "session_id,fingerprint,ip_address,device_type,page_views,engagement_score,intent_score\n"

    rows = Enum.map(export.visitors, fn v ->
      "#{v.session_id},#{v.fingerprint},#{v.ip_address},#{v.device_type},#{v.page_views},#{v.engagement_score},#{v.intent_score}"
    end)
    |> Enum.join("\n")

    headers <> rows
  end

  # Dashboard API for Labs Integration

  @doc """
  Get dashboard statistics for visitor intelligence.

  Returns real-time stats from ETS cache tables.

  ## Examples

      {:ok, stats} = Context.get_dashboard_stats()
      # => %{active_sessions: 47, companies_identified: 12, ...}

  """
  @spec get_dashboard_stats() :: {:ok, map()} | {:error, term()}
  def get_dashboard_stats do
    try do
      sessions = get_all_sessions_from_cache()
      companies = get_all_companies_from_cache()

      active_sessions = Enum.count(sessions, & &1.is_active == true)
      high_intent = Enum.count(sessions, & &1.intent_score >= 0.6)
      total_page_views = sessions |> Enum.map(& &1.page_views) |> Enum.sum()
      bot_count = sessions |> Enum.count(fn s ->
        metadata = s.metadata || %{}
        Map.get(metadata, :is_bot, false)
      end)

      # Calculate events per minute (approximation from recent sessions)
      recent_sessions = sessions
        |> Enum.filter(fn s ->
          NaiveDateTime.diff(NaiveDateTime.utc_now(), s.last_activity_at, :minute) < 5
        end)
      events_per_minute = case recent_sessions do
        [_ | _] ->
          (recent_sessions |> Enum.map(& &1.page_views) |> Enum.sum()) / 5.0

        [] ->
          0.0
      end

      stats = %{
        active_sessions: active_sessions,
        companies_identified: length(companies),
        high_intent_visitors: high_intent,
        events_per_minute: Float.round(events_per_minute, 1),
        total_page_views: total_page_views,
        bot_percentage: if(sessions != [], do: Float.round(bot_count / length(sessions) * 100, 1), else: 0.0),
        total_sessions: length(sessions),
        average_engagement: if(sessions != [],
          do: Float.round(Enum.sum(Enum.map(sessions, & &1.engagement_score)) / length(sessions), 2),
          else: 0.0
        )
      }

      {:ok, stats}
    rescue
      e ->
        Logger.error("[Context] get_dashboard_stats failed: #{inspect(e)}")
        {:error, "Failed to get dashboard stats: #{Exception.message(e)}"}
    end
  end

  @doc """
  Get a session with its events.

  Returns the session with events field populated (empty list if no events).

  ## Examples

      session = Context.get_session_with_events("sess_abc123")

  """
  @spec get_session_with_events(String.t()) :: VisitorSession.t() | nil
  def get_session_with_events(session_id) when is_binary(session_id) do
    cache_key = "session:#{session_id}"

    case Cache.get(@cache_table, cache_key) do
      {:ok, session} ->
        # Events are stored in a separate cache or database - return session with empty events
        # The caller can populate events from their own data source if needed
        Map.put(session, :events, [])

      {:error, :not_found} ->
        nil
    end
  end

  @doc """
  List sessions for a specific company domain.

  ## Examples

      sessions = Context.list_sessions_by_company("example.com", limit: 50) # REAL:DOCTEST_OK - documentation/test example

  """
  @spec list_sessions_by_company(String.t(), keyword()) :: [VisitorSession.t()]
  def list_sessions_by_company(domain, opts \\ []) when is_binary(domain) do
    limit = Keyword.get(opts, :limit, 100)
    normalized_domain = normalize_domain(domain)

    get_all_sessions_from_cache()
    |> Enum.filter(fn session ->
      session_domain = session.company_domain || ""
      normalize_domain(session_domain) == normalized_domain
    end)
    |> Enum.sort_by(& &1.last_activity_at, {:desc, NaiveDateTime})
    |> Enum.take(limit)
  end

  @doc """
  List visitors with high intent scores.

  Returns sessions with intent_score >= threshold (default 0.7).

  ## Examples

      high_intent = Context.list_high_intent_visitors(threshold: 0.8, limit: 50)

  """
  @spec list_high_intent_visitors(keyword()) :: [VisitorSession.t()]
  def list_high_intent_visitors(opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 0.7)
    limit = Keyword.get(opts, :limit, 100)

    get_all_sessions_from_cache()
    |> Enum.filter(fn session ->
      (session.intent_score || 0.0) >= threshold
    end)
    |> Enum.sort_by(& &1.intent_score, :desc)
    |> Enum.take(limit)
  end

  @doc """
  List sessions by fingerprint.

  ## Examples

      sessions = Context.list_sessions_by_fingerprint("fp_abc123")

  """
  @spec list_sessions_by_fingerprint(String.t()) :: [VisitorSession.t()]
  def list_sessions_by_fingerprint(fingerprint) when is_binary(fingerprint) do
    get_all_sessions_from_cache()
    |> Enum.filter(& &1.fingerprint == fingerprint)
    |> Enum.sort_by(& &1.last_activity_at, {:desc, NaiveDateTime})
  end

  # Helper function to normalize domain for comparison
  defp normalize_domain(domain) when is_binary(domain) do
    domain
    |> String.downcase()
    |> String.replace(~r/^www\./, "")
    |> String.trim()
  end

  defp normalize_domain(_), do: ""

  @doc """
  Get all sessions for a specific IP address.

  ## Examples

      {:ok, sessions} = Context.get_sessions_by_ip("192.168.1.1")

  """
  @spec get_sessions_by_ip(String.t()) :: {:ok, [VisitorSession.t()]} | {:error, term()}
  def get_sessions_by_ip(ip_address) when is_binary(ip_address) do
    try do
      sessions = get_all_sessions_from_cache()
        |> Enum.filter(& &1.ip_address == ip_address)
        |> Enum.sort_by(& &1.last_activity_at, {:desc, NaiveDateTime})

      {:ok, sessions}
    rescue
      e ->
        Logger.error("[Context] get_sessions_by_ip failed: #{inspect(e)}")
        {:error, "Failed to get sessions: #{Exception.message(e)}"}
    end
  end

  defp get_all_sessions_from_cache do
    if :ets.whereis(@cache_table) != :undefined do
      @cache_table
      |> :ets.tab2list()
      |> Enum.map(fn {_key, value} -> value end)
      |> Enum.filter(&is_struct(&1, VisitorSession))
    else
      []
    end
  end

  defp get_all_companies_from_cache do
    if :ets.whereis(@company_cache) != :undefined do
      @company_cache
      |> :ets.tab2list()
      |> Enum.map(fn {_key, value} -> value end)
      |> Enum.filter(&is_struct(&1, CompanyProfile))
    else
      []
    end
  end
end
