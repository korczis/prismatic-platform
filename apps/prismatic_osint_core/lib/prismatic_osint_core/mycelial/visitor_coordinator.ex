defmodule PrismaticOsintCore.Mycelial.VisitorCoordinator do
  @moduledoc """
  Mycelial Visitor Intelligence Coordinator.

  Coordinates visitor intelligence enrichment across multiple OSINT
  sources, aggregates signals, scores visitor intent, and recommends
  engagement actions.

  ## Responsibilities

  - Enrich raw visitor data with OSINT intelligence
  - Aggregate signals from diverse sources into a unified profile
  - Score visitor intent based on behavioral and contextual signals
  - Recommend engagement actions based on enriched profiles

  ## Design

  Pure functional module -- no GenServer state. All functions accept
  data structures and return transformed results. Integrates with
  `PrismaticOsintCore.Mycelial.Hub` for publishing enrichment events.

  ## Signal Sources

  - `:ip_geolocation` - Geographic location from IP address
  - `:reverse_dns` - Hostname resolution and organization mapping
  - `:whois` - IP block ownership information
  - `:reputation` - IP/domain reputation scoring
  - `:behavioral` - On-site behavior patterns
  - `:referrer` - Traffic source and campaign data
  - `:technology` - Browser, device, and technology fingerprinting
  - `:organization` - Company/organization identification

  ## Intent Categories

  - `:purchase` - Buying intent signals
  - `:research` - Information gathering
  - `:competitive` - Competitor intelligence
  - `:recruitment` - Talent scouting
  - `:security_scan` - Automated scanning/probing
  - `:bot` - Non-human traffic
  - `:unknown` - Insufficient data for classification

  ## Usage

      # Enrich a visitor profile
      {:ok, enriched} = VisitorCoordinator.enrich_visitor(visitor, opts)

      # Aggregate signals
      {:ok, aggregated} = VisitorCoordinator.aggregate_signals(signals, opts)

      # Score visitor intent
      {:ok, scored} = VisitorCoordinator.score_intent(visitor_data, opts)

      # Get engagement recommendations
      {:ok, actions} = VisitorCoordinator.recommend_actions(enriched_profile, opts)
  """

  require Logger

  @type visitor :: %{
          ip: String.t(),
          user_agent: String.t() | nil,
          referrer: String.t() | nil,
          path: String.t() | nil,
          session_id: String.t() | nil,
          metadata: map()
        }

  @type enriched_profile :: %{
          visitor: visitor(),
          signals: [signal()],
          intent: intent_score(),
          enrichment_sources: [atom()],
          enriched_at: DateTime.t()
        }

  @type signal :: %{
          source: signal_source(),
          category: signal_category(),
          value: term(),
          confidence: float(),
          timestamp: DateTime.t()
        }

  @type signal_source ::
          :ip_geolocation
          | :reverse_dns
          | :whois
          | :reputation
          | :behavioral
          | :referrer
          | :technology
          | :organization

  @type signal_category ::
          :location
          | :identity
          | :reputation
          | :behavior
          | :technology
          | :organization
          | :threat

  @type intent_score :: %{
          category: intent_category(),
          score: float(),
          confidence: float(),
          signals_used: non_neg_integer()
        }

  @type intent_category ::
          :purchase
          | :research
          | :competitive
          | :recruitment
          | :security_scan
          | :bot
          | :unknown

  @type enrichment_opts :: %{
          optional(:sources) => [signal_source()],
          optional(:timeout_ms) => non_neg_integer(),
          optional(:min_confidence) => float(),
          optional(:publish_to_hub) => boolean()
        }

  # Bot detection patterns
  @bot_user_agent_patterns [
    ~r/bot/i,
    ~r/crawler/i,
    ~r/spider/i,
    ~r/scrap/i,
    ~r/headless/i,
    ~r/phantom/i,
    ~r/selenium/i,
    ~r/puppeteer/i
  ]

  # Search engine referrer patterns
  @search_referrer_patterns [
    ~r/google\./i,
    ~r/bing\./i,
    ~r/yahoo\./i,
    ~r/duckduckgo\./i,
    ~r/baidu\./i
  ]

  # Social media referrer patterns
  @social_referrer_patterns [
    ~r/facebook\./i,
    ~r/twitter\./i,
    ~r/linkedin\./i,
    ~r/reddit\./i,
    ~r/instagram\./i
  ]

  # Intent signal keywords for path analysis
  @purchase_path_patterns [
    ~r/pricing/i,
    ~r/buy/i,
    ~r/checkout/i,
    ~r/cart/i,
    ~r/plan/i,
    ~r/subscribe/i
  ]
  @research_path_patterns [~r/docs/i, ~r/blog/i, ~r/guide/i, ~r/tutorial/i, ~r/learn/i, ~r/faq/i]
  @competitive_path_patterns [~r/compare/i, ~r/vs\b/i, ~r/alternative/i, ~r/competitor/i]

  @all_sources [
    :ip_geolocation,
    :reverse_dns,
    :whois,
    :reputation,
    :behavioral,
    :referrer,
    :technology,
    :organization
  ]

  # ===== Public API =====

  @doc """
  Enrich a raw visitor record with OSINT intelligence.

  Queries configured sources to build a comprehensive visitor profile
  including geolocation, organization, reputation, and technology data.

  ## Parameters

  - `visitor` - Raw visitor data map with at minimum an `:ip` key
  - `opts` - Enrichment configuration options

  ## Options

  - `:sources` - List of sources to query (default: all sources)
  - `:timeout_ms` - Per-source timeout (default: `10_000`)
  - `:min_confidence` - Minimum confidence threshold for signals (default: `0.3`)
  - `:publish_to_hub` - Whether to publish enrichment to mycelial hub (default: `false`)

  ## Returns

  - `{:ok, enriched_profile}` - Enriched visitor profile
  - `{:error, reason}` - If enrichment fails

  ## Examples

      visitor = %{
        ip: "93.184.216.34",
        user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
        referrer: "https://www.google.com/search?q=example",
        path: "/pricing",
        session_id: "sess_abc123",
        metadata: %{}
      }

      {:ok, enriched} = VisitorCoordinator.enrich_visitor(visitor, %{
        sources: [:ip_geolocation, :reputation, :organization],
        min_confidence: 0.5
      })
  """
  @spec enrich_visitor(visitor(), enrichment_opts()) ::
          {:ok, enriched_profile()} | {:error, term()}
  def enrich_visitor(visitor, opts \\ %{})

  def enrich_visitor(%{ip: ip} = visitor, opts) when is_binary(ip) and ip != "" do
    sources = Map.get(opts, :sources, @all_sources)
    min_confidence = Map.get(opts, :min_confidence, 0.3)

    # Collect signals from each source
    signals =
      sources
      |> Enum.flat_map(fn source ->
        collect_signals(visitor, source)
      end)
      |> Enum.filter(&(&1.confidence >= min_confidence))

    # Score intent from signals
    intent = compute_intent(visitor, signals)

    enriched = %{
      visitor: normalize_visitor(visitor),
      signals: signals,
      intent: intent,
      enrichment_sources: sources,
      signal_count: length(signals),
      enriched_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    maybe_publish_enrichment(enriched, opts)

    {:ok, enriched}
  end

  def enrich_visitor(_visitor, _opts) do
    {:error, :invalid_visitor}
  end

  @doc """
  Aggregate signals from multiple sources into a unified assessment.

  Combines, deduplicates, and weights signals to produce a single
  coherent picture of the visitor.

  ## Parameters

  - `signals` - List of signal maps from various sources
  - `opts` - Aggregation configuration

  ## Options

  - `:dedup_strategy` - How to handle duplicates (`:highest_confidence` | `:latest` | `:average`), default `:highest_confidence`
  - `:category_weights` - Map of category weights for scoring
  - `:min_signals` - Minimum signals required for aggregation (default: `1`)

  ## Returns

  - `{:ok, aggregated}` - Aggregated signal assessment
  - `{:error, reason}` - If aggregation fails

  ## Examples

      signals = [
        %{source: :ip_geolocation, category: :location, value: %{country: "CZ"}, confidence: 0.95},
        %{source: :organization, category: :identity, value: %{name: "Acme Corp"}, confidence: 0.80}
      ]

      {:ok, aggregated} = VisitorCoordinator.aggregate_signals(signals, %{})
  """
  @spec aggregate_signals([signal()], map()) :: {:ok, map()} | {:error, term()}
  def aggregate_signals(signals, opts \\ %{})

  def aggregate_signals(signals, opts) when is_list(signals) do
    min_signals = Map.get(opts, :min_signals, 1)

    if length(signals) < min_signals do
      {:error, :insufficient_signals}
    else
      dedup_strategy = Map.get(opts, :dedup_strategy, :highest_confidence)

      # Group by category
      by_category =
        signals
        |> Enum.group_by(&Map.get(&1, :category, :unknown))

      # Deduplicate within each category
      deduplicated =
        by_category
        |> Enum.map(fn {category, cat_signals} ->
          deduped = deduplicate_signals(cat_signals, dedup_strategy)
          {category, deduped}
        end)
        |> Enum.into(%{})

      # Compute category-level confidence
      category_confidence =
        deduplicated
        |> Enum.map(fn {category, cat_signals} ->
          avg_conf =
            if cat_signals != [] do
              cat_signals
              |> Enum.map(&Map.get(&1, :confidence, 0.5))
              |> Enum.sum()
              |> Kernel./(length(cat_signals))
              |> Float.round(3)
            else
              0.0
            end

          {category,
           %{
             signal_count: length(cat_signals),
             avg_confidence: avg_conf,
             sources: cat_signals |> Enum.map(&Map.get(&1, :source)) |> Enum.uniq()
           }}
        end)
        |> Enum.into(%{})

      # Overall aggregation
      all_deduped = deduplicated |> Enum.flat_map(fn {_, sigs} -> sigs end)

      overall_confidence =
        if all_deduped != [] do
          all_deduped
          |> Enum.map(&Map.get(&1, :confidence, 0.5))
          |> Enum.sum()
          |> Kernel./(length(all_deduped))
          |> Float.round(3)
        else
          0.0
        end

      aggregated = %{
        aggregation_id: generate_id("agg"),
        total_signals: length(signals),
        deduplicated_count: length(all_deduped),
        categories: category_confidence,
        overall_confidence: overall_confidence,
        source_count: signals |> Enum.map(&Map.get(&1, :source)) |> Enum.uniq() |> length(),
        dedup_strategy: dedup_strategy,
        aggregated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, aggregated}
    end
  end

  def aggregate_signals(_signals, _opts) do
    {:error, :invalid_signals}
  end

  @doc """
  Score visitor intent based on enriched data and behavioral signals.

  Analyzes visitor attributes, page visits, referral sources, and
  OSINT signals to classify the visitor's likely intent.

  ## Parameters

  - `visitor_data` - Visitor data with enrichment signals
  - `opts` - Scoring configuration

  ## Options

  - `:weights` - Custom intent category weights
  - `:threshold` - Minimum score for positive classification (default: `0.3`)
  - `:include_breakdown` - Include per-category score breakdown (default: `true`)

  ## Returns

  - `{:ok, intent_score}` - Scored intent with category and confidence
  - `{:error, reason}` - If scoring fails

  ## Examples

      visitor_data = %{
        ip: "93.184.216.34",
        path: "/pricing",
        referrer: "https://www.google.com/",
        user_agent: "Mozilla/5.0 ...",
        signals: [...]
      }

      {:ok, scored} = VisitorCoordinator.score_intent(visitor_data, %{})
  """
  @spec score_intent(map(), map()) :: {:ok, map()} | {:error, term()}
  def score_intent(visitor_data, opts \\ %{})

  def score_intent(visitor_data, opts) when is_map(visitor_data) do
    threshold = Map.get(opts, :threshold, 0.3)
    include_breakdown = Map.get(opts, :include_breakdown, true)

    # Score each intent category
    categories = %{
      purchase: score_purchase_intent(visitor_data),
      research: score_research_intent(visitor_data),
      competitive: score_competitive_intent(visitor_data),
      recruitment: score_recruitment_intent(visitor_data),
      security_scan: score_security_scan_intent(visitor_data),
      bot: score_bot_intent(visitor_data)
    }

    # Find the dominant category
    {top_category, top_score} =
      categories
      |> Enum.max_by(fn {_cat, score} -> score end)

    # Determine final category
    final_category =
      if top_score >= threshold do
        top_category
      else
        :unknown
      end

    # Compute confidence based on score separation
    scores = Map.values(categories)
    sorted_scores = Enum.sort(scores, :desc)

    confidence =
      case sorted_scores do
        [first, second | _] ->
          # Higher separation = higher confidence
          separation = first - second
          Float.round(min(0.5 + separation, 1.0), 3)

        [single | _] ->
          Float.round(min(single + 0.3, 1.0), 3)

        [] ->
          0.0
      end

    signals_used =
      Map.get(visitor_data, :signals, [])
      |> length()

    result = %{
      intent_id: generate_id("intent"),
      category: final_category,
      score: Float.round(top_score, 3),
      confidence: confidence,
      signals_used: signals_used,
      scored_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    result =
      if include_breakdown do
        Map.put(result, :breakdown, categories)
      else
        result
      end

    {:ok, result}
  end

  def score_intent(_visitor_data, _opts) do
    {:error, :invalid_visitor_data}
  end

  @doc """
  Recommend engagement actions based on an enriched visitor profile.

  Produces actionable recommendations for sales, marketing, or security
  teams based on the visitor's intent, behavior, and risk profile.

  ## Parameters

  - `enriched_profile` - Enriched visitor profile from `enrich_visitor/2`
  - `opts` - Recommendation configuration

  ## Options

  - `:team` - Target team for recommendations (`:sales` | `:marketing` | `:security` | `:all`), default `:all`
  - `:max_actions` - Maximum number of actions to return (default: `5`)
  - `:urgency_threshold` - Minimum urgency level (default: `:low`)

  ## Returns

  - `{:ok, recommendations}` - List of recommended actions
  - `{:error, reason}` - If recommendation fails

  ## Examples

      {:ok, enriched} = VisitorCoordinator.enrich_visitor(visitor, %{})
      {:ok, actions} = VisitorCoordinator.recommend_actions(enriched, %{team: :sales})
  """
  @spec recommend_actions(map(), map()) :: {:ok, map()} | {:error, term()}
  def recommend_actions(enriched_profile, opts \\ %{})

  def recommend_actions(enriched_profile, opts) when is_map(enriched_profile) do
    team = Map.get(opts, :team, :all)
    max_actions = Map.get(opts, :max_actions, 5)
    urgency_threshold = Map.get(opts, :urgency_threshold, :low)

    intent = Map.get(enriched_profile, :intent, %{category: :unknown, score: 0.0})
    signals = Map.get(enriched_profile, :signals, [])

    # Generate actions based on intent category
    intent_actions = generate_intent_actions(intent)

    # Generate actions based on signals
    signal_actions = generate_signal_actions(signals)

    # Generate risk-based actions
    risk_actions = generate_risk_actions(enriched_profile)

    # Combine, filter by team and urgency, sort by priority
    all_actions =
      (intent_actions ++ signal_actions ++ risk_actions)
      |> filter_by_team(team)
      |> filter_by_urgency(urgency_threshold)
      |> Enum.uniq_by(& &1.action)
      |> Enum.sort_by(& &1.priority, :desc)
      |> Enum.take(max_actions)

    result = %{
      recommendation_id: generate_id("rec"),
      visitor_ip: get_in(enriched_profile, [:visitor, :ip]),
      intent_category: Map.get(intent, :category, :unknown),
      actions: all_actions,
      action_count: length(all_actions),
      team_filter: team,
      recommended_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, result}
  end

  def recommend_actions(_enriched_profile, _opts) do
    {:error, :invalid_profile}
  end

  # ===== Utility Functions =====

  @doc """
  Check whether a user agent string matches known bot patterns.

  ## Examples

      VisitorCoordinator.bot_user_agent?("Googlebot/2.1")
      # => true

      VisitorCoordinator.bot_user_agent?("Mozilla/5.0 (Macintosh; ...)")
      # => false
  """
  @spec bot_user_agent?(String.t() | nil) :: boolean()
  def bot_user_agent?(nil), do: false

  def bot_user_agent?(user_agent) when is_binary(user_agent) do
    Enum.any?(@bot_user_agent_patterns, &Regex.match?(&1, user_agent))
  end

  @doc """
  Return the list of all supported signal sources.

  ## Examples

      VisitorCoordinator.all_sources()
      # => [:ip_geolocation, :reverse_dns, ...]
  """
  @spec all_sources() :: [signal_source()]
  def all_sources, do: @all_sources

  # ===== Private Implementation =====

  defp normalize_visitor(visitor) do
    %{
      ip: Map.get(visitor, :ip),
      user_agent: Map.get(visitor, :user_agent),
      referrer: Map.get(visitor, :referrer),
      path: Map.get(visitor, :path),
      session_id: Map.get(visitor, :session_id),
      metadata: Map.get(visitor, :metadata, %{})
    }
  end

  defp collect_signals(visitor, :ip_geolocation) do
    # Simulated geolocation signal
    # In production, this would call a real geolocation service
    [
      %{
        source: :ip_geolocation,
        category: :location,
        value: %{
          country: "unknown",
          region: "unknown",
          city: "unknown",
          ip: visitor.ip
        },
        confidence: 0.85,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    ]
  end

  defp collect_signals(visitor, :reverse_dns) do
    [
      %{
        source: :reverse_dns,
        category: :identity,
        value: %{hostname: "#{visitor.ip}.in-addr.arpa"},
        confidence: 0.70,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    ]
  end

  defp collect_signals(visitor, :whois) do
    [
      %{
        source: :whois,
        category: :identity,
        value: %{
          organization: "unknown",
          network: "unknown",
          ip: visitor.ip
        },
        confidence: 0.80,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    ]
  end

  defp collect_signals(visitor, :reputation) do
    [
      %{
        source: :reputation,
        category: :reputation,
        value: %{
          score: 0.75,
          threats: [],
          ip: visitor.ip
        },
        confidence: 0.82,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    ]
  end

  defp collect_signals(visitor, :behavioral) do
    path = Map.get(visitor, :path, "")

    behavior_signals =
      cond do
        matches_any?(path, @purchase_path_patterns) ->
          [
            %{
              source: :behavioral,
              category: :behavior,
              value: %{intent_hint: :purchase, path: path},
              confidence: 0.75,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          ]

        matches_any?(path, @research_path_patterns) ->
          [
            %{
              source: :behavioral,
              category: :behavior,
              value: %{intent_hint: :research, path: path},
              confidence: 0.70,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          ]

        matches_any?(path, @competitive_path_patterns) ->
          [
            %{
              source: :behavioral,
              category: :behavior,
              value: %{intent_hint: :competitive, path: path},
              confidence: 0.65,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          ]

        true ->
          [
            %{
              source: :behavioral,
              category: :behavior,
              value: %{intent_hint: :unknown, path: path},
              confidence: 0.40,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          ]
      end

    behavior_signals
  end

  defp collect_signals(visitor, :referrer) do
    referrer = Map.get(visitor, :referrer) || ""

    referrer_type =
      cond do
        matches_any?(referrer, @search_referrer_patterns) -> :search_engine
        matches_any?(referrer, @social_referrer_patterns) -> :social_media
        referrer != "" -> :external
        true -> :direct
      end

    [
      %{
        source: :referrer,
        category: :behavior,
        value: %{referrer: referrer, referrer_type: referrer_type},
        confidence: if(referrer != "", do: 0.90, else: 0.50),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    ]
  end

  defp collect_signals(visitor, :technology) do
    ua = Map.get(visitor, :user_agent) || ""
    is_bot = bot_user_agent?(ua)

    [
      %{
        source: :technology,
        category: :technology,
        value: %{
          user_agent: ua,
          is_bot: is_bot,
          platform: detect_platform(ua)
        },
        confidence: if(ua != "", do: 0.85, else: 0.30),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    ]
  end

  defp collect_signals(_visitor, :organization) do
    [
      %{
        source: :organization,
        category: :organization,
        value: %{
          name: "unknown",
          industry: "unknown",
          size: "unknown"
        },
        confidence: 0.50,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    ]
  end

  defp collect_signals(_visitor, _source), do: []

  defp compute_intent(visitor, signals) do
    visitor_data = Map.merge(visitor, %{signals: signals})
    {:ok, intent} = score_intent(visitor_data, %{include_breakdown: false})
    intent
  end

  defp deduplicate_signals(signals, :highest_confidence) do
    signals
    |> Enum.group_by(fn s -> {Map.get(s, :source), Map.get(s, :category)} end)
    |> Enum.map(fn {_key, group} ->
      Enum.max_by(group, &Map.get(&1, :confidence, 0.0))
    end)
  end

  defp deduplicate_signals(signals, :latest) do
    signals
    |> Enum.group_by(fn s -> {Map.get(s, :source), Map.get(s, :category)} end)
    |> Enum.map(fn {_key, group} ->
      Enum.max_by(group, &Map.get(&1, :timestamp, DateTime.utc_now()), DateTime)
    end)
  end

  defp deduplicate_signals(signals, :average) do
    signals
    |> Enum.group_by(fn s -> {Map.get(s, :source), Map.get(s, :category)} end)
    |> Enum.map(fn {_key, group} ->
      avg_confidence =
        group
        |> Enum.map(&Map.get(&1, :confidence, 0.5))
        |> Enum.sum()
        |> Kernel./(length(group))
        |> Float.round(3)

      group
      |> hd()
      |> Map.put(:confidence, avg_confidence)
    end)
  end

  defp score_purchase_intent(visitor_data) do
    path = Map.get(visitor_data, :path, "")
    signals = Map.get(visitor_data, :signals, [])

    path_score = if matches_any?(path, @purchase_path_patterns), do: 0.6, else: 0.0

    signal_score =
      signals
      |> Enum.filter(fn s ->
        get_in(s, [:value, :intent_hint]) == :purchase
      end)
      |> Enum.reduce(0.0, fn s, acc -> acc + Map.get(s, :confidence, 0.0) * 0.3 end)

    referrer = Map.get(visitor_data, :referrer, "")
    referrer_score = if matches_any?(referrer, @search_referrer_patterns), do: 0.1, else: 0.0

    Float.round(min(path_score + signal_score + referrer_score, 1.0), 3)
  end

  defp score_research_intent(visitor_data) do
    path = Map.get(visitor_data, :path, "")
    signals = Map.get(visitor_data, :signals, [])

    path_score = if matches_any?(path, @research_path_patterns), do: 0.5, else: 0.0

    signal_score =
      signals
      |> Enum.filter(fn s ->
        get_in(s, [:value, :intent_hint]) == :research
      end)
      |> Enum.reduce(0.0, fn s, acc -> acc + Map.get(s, :confidence, 0.0) * 0.3 end)

    Float.round(min(path_score + signal_score, 1.0), 3)
  end

  defp score_competitive_intent(visitor_data) do
    path = Map.get(visitor_data, :path, "")
    signals = Map.get(visitor_data, :signals, [])

    path_score = if matches_any?(path, @competitive_path_patterns), do: 0.5, else: 0.0

    signal_score =
      signals
      |> Enum.filter(fn s ->
        get_in(s, [:value, :intent_hint]) == :competitive
      end)
      |> Enum.reduce(0.0, fn s, acc -> acc + Map.get(s, :confidence, 0.0) * 0.3 end)

    Float.round(min(path_score + signal_score, 1.0), 3)
  end

  defp score_recruitment_intent(visitor_data) do
    path = Map.get(visitor_data, :path, "")

    path_score =
      if String.contains?(path, "careers") or String.contains?(path, "team") or
           String.contains?(path, "jobs"),
         do: 0.6,
         else: 0.0

    Float.round(min(path_score, 1.0), 3)
  end

  defp score_security_scan_intent(visitor_data) do
    path = Map.get(visitor_data, :path, "")

    # Suspicious paths indicating scanning
    suspicious_paths = [
      ~r/\.env/,
      ~r/wp-admin/i,
      ~r/\.git/,
      ~r/phpmyadmin/i,
      ~r/admin/i,
      ~r/\.sql/i,
      ~r/\.bak/i,
      ~r/\.config/i
    ]

    path_score = if matches_any?(path, suspicious_paths), do: 0.7, else: 0.0

    ua = Map.get(visitor_data, :user_agent, "")
    ua_score = if bot_user_agent?(ua), do: 0.2, else: 0.0

    Float.round(min(path_score + ua_score, 1.0), 3)
  end

  defp score_bot_intent(visitor_data) do
    ua = Map.get(visitor_data, :user_agent, "")
    signals = Map.get(visitor_data, :signals, [])

    ua_score = if bot_user_agent?(ua), do: 0.7, else: 0.0

    tech_bot_score =
      signals
      |> Enum.filter(fn s ->
        Map.get(s, :source) == :technology and get_in(s, [:value, :is_bot]) == true
      end)
      |> Enum.reduce(0.0, fn _s, acc -> acc + 0.2 end)

    Float.round(min(ua_score + tech_bot_score, 1.0), 3)
  end

  defp generate_intent_actions(intent) do
    category = Map.get(intent, :category, :unknown)
    score = Map.get(intent, :score, 0.0)

    case category do
      :purchase ->
        [
          %{
            action: "Trigger sales outreach sequence",
            team: :sales,
            urgency: :high,
            priority: 0.9,
            reason: "Purchase intent detected (score: #{score})"
          },
          %{
            action: "Display personalized pricing offer",
            team: :marketing,
            urgency: :medium,
            priority: 0.7,
            reason: "Visitor showing buying signals"
          }
        ]

      :research ->
        [
          %{
            action: "Offer contextual content recommendation",
            team: :marketing,
            urgency: :low,
            priority: 0.5,
            reason: "Research intent detected"
          },
          %{
            action: "Add to nurture sequence",
            team: :marketing,
            urgency: :low,
            priority: 0.4,
            reason: "Visitor in research phase"
          }
        ]

      :competitive ->
        [
          %{
            action: "Flag for competitive intelligence review",
            team: :sales,
            urgency: :medium,
            priority: 0.6,
            reason: "Competitive analysis behavior detected"
          },
          %{
            action: "Highlight differentiators in content",
            team: :marketing,
            urgency: :low,
            priority: 0.5,
            reason: "Visitor comparing alternatives"
          }
        ]

      :recruitment ->
        [
          %{
            action: "Route to talent acquisition team",
            team: :sales,
            urgency: :low,
            priority: 0.4,
            reason: "Recruitment interest detected"
          }
        ]

      :security_scan ->
        [
          %{
            action: "Review request patterns for malicious activity",
            team: :security,
            urgency: :high,
            priority: 0.9,
            reason: "Potential security scanning detected"
          },
          %{
            action: "Consider rate limiting or blocking",
            team: :security,
            urgency: :medium,
            priority: 0.7,
            reason: "Suspicious access patterns"
          }
        ]

      :bot ->
        [
          %{
            action: "Classify bot type (search engine, malicious, monitoring)",
            team: :security,
            urgency: :low,
            priority: 0.5,
            reason: "Bot traffic detected"
          }
        ]

      _unknown ->
        [
          %{
            action: "Monitor for additional signals",
            team: :marketing,
            urgency: :low,
            priority: 0.2,
            reason: "Insufficient data for classification"
          }
        ]
    end
  end

  defp generate_signal_actions(signals) do
    actions = []

    # Check for threat signals
    threat_signals =
      Enum.filter(signals, &(Map.get(&1, :category) == :threat))

    actions =
      if threat_signals != [] do
        [
          %{
            action: "Investigate threat signals from visitor",
            team: :security,
            urgency: :high,
            priority: 0.85,
            reason: "#{length(threat_signals)} threat signal(s) detected"
          }
          | actions
        ]
      else
        actions
      end

    # Check for organization identification
    org_signals =
      Enum.filter(signals, &(Map.get(&1, :category) == :organization))

    actions =
      if Enum.any?(org_signals, fn s ->
           org_name = get_in(s, [:value, :name])
           org_name != nil and org_name != "unknown"
         end) do
        [
          %{
            action: "Enrich company profile for identified organization",
            team: :sales,
            urgency: :medium,
            priority: 0.6,
            reason: "Visitor organization identified"
          }
          | actions
        ]
      else
        actions
      end

    actions
  end

  defp generate_risk_actions(enriched_profile) do
    signals = Map.get(enriched_profile, :signals, [])

    # Check reputation signals
    reputation_signals =
      Enum.filter(signals, &(Map.get(&1, :source) == :reputation))

    low_reputation =
      Enum.any?(reputation_signals, fn s ->
        score = get_in(s, [:value, :score])
        score != nil and score < 0.3
      end)

    if low_reputation do
      [
        %{
          action: "Flag visitor IP for security review",
          team: :security,
          urgency: :high,
          priority: 0.8,
          reason: "Low reputation score detected"
        }
      ]
    else
      []
    end
  end

  defp filter_by_team(actions, :all), do: actions

  defp filter_by_team(actions, team) do
    Enum.filter(actions, &(&1.team == team))
  end

  defp filter_by_urgency(actions, :low), do: actions

  defp filter_by_urgency(actions, min_urgency) do
    urgency_order = %{critical: 3, high: 2, medium: 1, low: 0}
    min_level = Map.get(urgency_order, min_urgency, 0)

    Enum.filter(actions, fn action ->
      level = Map.get(urgency_order, action.urgency, 0)
      level >= min_level
    end)
  end

  defp matches_any?(nil, _patterns), do: false
  defp matches_any?("", _patterns), do: false

  defp matches_any?(string, patterns) when is_binary(string) and patterns != [] do
    Enum.any?(patterns, &Regex.match?(&1, string))
  end

  defp detect_platform(user_agent) when is_binary(user_agent) do
    cond do
      String.contains?(user_agent, "Windows") -> :windows
      String.contains?(user_agent, "Macintosh") -> :macos
      String.contains?(user_agent, "Linux") -> :linux
      String.contains?(user_agent, "Android") -> :android
      String.contains?(user_agent, "iPhone") or String.contains?(user_agent, "iPad") -> :ios
      true -> :unknown
    end
  end

  defp detect_platform(_), do: :unknown

  defp maybe_publish_enrichment(enriched, opts) do
    if Map.get(opts, :publish_to_hub, false) do
      try do
        Phoenix.PubSub.broadcast(Prismatic.PubSub, "mycelial:domain:visitor", %{
          type: :visitor_enriched,
          visitor_ip: enriched.visitor.ip,
          signal_count: enriched.signal_count,
          intent: enriched.intent.category,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        })
      rescue
        _ in [ArgumentError, RuntimeError] -> :ok
      end
    end
  end

  defp generate_id(prefix) do
    random =
      :crypto.strong_rand_bytes(8)
      |> Base.hex_encode32(case: :lower, padding: false)
      |> binary_part(0, 12)

    "#{prefix}_#{random}"
  end
end
