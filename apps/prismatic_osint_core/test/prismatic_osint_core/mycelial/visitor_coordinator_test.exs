defmodule PrismaticOsintCore.Mycelial.VisitorCoordinatorTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Mycelial.VisitorCoordinator

  @moduletag :mycelial

  # ===== Test Data Helpers =====

  defp build_visitor(ip, opts \\ %{}) do
    %{
      ip: ip,
      user_agent: Map.get(opts, :user_agent, "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)"),
      referrer: Map.get(opts, :referrer),
      path: Map.get(opts, :path, "/"),
      session_id: Map.get(opts, :session_id, "sess_test_#{:erlang.unique_integer([:positive])}"),
      metadata: Map.get(opts, :metadata, %{})
    }
  end

  defp build_signal(source, category, opts \\ %{}) do
    %{
      source: source,
      category: category,
      value: Map.get(opts, :value, %{}),
      confidence: Map.get(opts, :confidence, 0.80),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # ===== enrich_visitor/2 =====

  describe "enrich_visitor/2" do
    test "enriches a valid visitor with all default sources" do
      visitor = build_visitor("93.184.216.34")

      {:ok, enriched} = VisitorCoordinator.enrich_visitor(visitor)

      assert enriched.visitor.ip == "93.184.216.34"
      assert is_list(enriched.signals)
      assert length(enriched.signals) > 0
      assert is_map(enriched.intent)
      assert is_list(enriched.enrichment_sources)
      assert enriched.signal_count > 0
      assert %DateTime{} = enriched.enriched_at
    end

    test "enriches with specified sources only" do
      visitor = build_visitor("10.0.0.1")

      {:ok, enriched} =
        VisitorCoordinator.enrich_visitor(visitor, %{
          sources: [:ip_geolocation, :reputation]
        })

      assert enriched.enrichment_sources == [:ip_geolocation, :reputation]
      source_types = Enum.map(enriched.signals, & &1.source) |> Enum.uniq()
      assert :ip_geolocation in source_types
      assert :reputation in source_types
    end

    test "filters signals below confidence threshold" do
      visitor = build_visitor("10.0.0.1")

      {:ok, enriched} =
        VisitorCoordinator.enrich_visitor(visitor, %{min_confidence: 0.9})

      # All returned signals should have confidence >= 0.9
      for signal <- enriched.signals do
        assert signal.confidence >= 0.9
      end
    end

    test "returns error for visitor without IP" do
      assert {:error, :invalid_visitor} =
               VisitorCoordinator.enrich_visitor(%{user_agent: "test"})
    end

    test "returns error for visitor with empty IP" do
      assert {:error, :invalid_visitor} =
               VisitorCoordinator.enrich_visitor(%{ip: ""})
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_visitor} =
               VisitorCoordinator.enrich_visitor("not a map")
    end

    test "normalizes visitor data in output" do
      visitor = %{
        ip: "10.0.0.1",
        user_agent: "TestAgent/1.0",
        referrer: "https://google.com",
        path: "/pricing",
        session_id: "sess_123",
        metadata: %{extra: "data"},
        unexpected_key: "ignored"
      }

      {:ok, enriched} = VisitorCoordinator.enrich_visitor(visitor)

      assert enriched.visitor.ip == "10.0.0.1"
      assert enriched.visitor.user_agent == "TestAgent/1.0"
      assert enriched.visitor.referrer == "https://google.com"
      assert enriched.visitor.path == "/pricing"
      assert enriched.visitor.session_id == "sess_123"
      assert enriched.visitor.metadata == %{extra: "data"}
    end

    test "generates behavioral signal from path" do
      visitor = build_visitor("10.0.0.1", %{path: "/pricing"})

      {:ok, enriched} =
        VisitorCoordinator.enrich_visitor(visitor, %{sources: [:behavioral]})

      behavioral = Enum.find(enriched.signals, &(&1.source == :behavioral))
      assert behavioral != nil
      assert behavioral.category == :behavior
      assert behavioral.value.intent_hint == :purchase
    end

    test "detects search engine referrer" do
      visitor = build_visitor("10.0.0.1", %{referrer: "https://www.google.com/search?q=test"})

      {:ok, enriched} =
        VisitorCoordinator.enrich_visitor(visitor, %{sources: [:referrer]})

      referrer_signal = Enum.find(enriched.signals, &(&1.source == :referrer))
      assert referrer_signal != nil
      assert referrer_signal.value.referrer_type == :search_engine
    end

    test "detects bot user agent" do
      visitor = build_visitor("10.0.0.1", %{user_agent: "Googlebot/2.1"})

      {:ok, enriched} =
        VisitorCoordinator.enrich_visitor(visitor, %{sources: [:technology]})

      tech_signal = Enum.find(enriched.signals, &(&1.source == :technology))
      assert tech_signal != nil
      assert tech_signal.value.is_bot == true
    end

    test "computes intent score during enrichment" do
      visitor = build_visitor("10.0.0.1", %{path: "/pricing"})

      {:ok, enriched} = VisitorCoordinator.enrich_visitor(visitor)

      assert is_map(enriched.intent)
      assert Map.has_key?(enriched.intent, :category)
      assert Map.has_key?(enriched.intent, :score)
    end
  end

  # ===== aggregate_signals/2 =====

  describe "aggregate_signals/2" do
    test "aggregates signals from multiple sources" do
      signals = [
        build_signal(:ip_geolocation, :location, %{
          value: %{country: "CZ"},
          confidence: 0.95
        }),
        build_signal(:reputation, :reputation, %{
          value: %{score: 0.8},
          confidence: 0.82
        }),
        build_signal(:organization, :organization, %{
          value: %{name: "Acme Corp"},
          confidence: 0.70
        })
      ]

      {:ok, aggregated} = VisitorCoordinator.aggregate_signals(signals)

      assert aggregated.aggregation_id =~ "agg_"
      assert aggregated.total_signals == 3
      assert is_map(aggregated.categories)
      assert aggregated.source_count == 3
      assert is_float(aggregated.overall_confidence)
      assert %DateTime{} = aggregated.aggregated_at
    end

    test "deduplicates signals within categories" do
      signals = [
        build_signal(:ip_geolocation, :location, %{confidence: 0.95}),
        build_signal(:ip_geolocation, :location, %{confidence: 0.80})
      ]

      {:ok, aggregated} = VisitorCoordinator.aggregate_signals(signals)

      assert aggregated.deduplicated_count <= aggregated.total_signals
    end

    test "supports highest_confidence dedup strategy" do
      signals = [
        build_signal(:ip_geolocation, :location, %{confidence: 0.95}),
        build_signal(:ip_geolocation, :location, %{confidence: 0.60})
      ]

      {:ok, aggregated} =
        VisitorCoordinator.aggregate_signals(signals, %{
          dedup_strategy: :highest_confidence
        })

      assert aggregated.dedup_strategy == :highest_confidence
      assert aggregated.deduplicated_count == 1
    end

    test "supports latest dedup strategy" do
      signals = [
        build_signal(:ip_geolocation, :location, %{confidence: 0.80}),
        build_signal(:ip_geolocation, :location, %{confidence: 0.60})
      ]

      {:ok, aggregated} =
        VisitorCoordinator.aggregate_signals(signals, %{dedup_strategy: :latest})

      assert aggregated.dedup_strategy == :latest
    end

    test "supports average dedup strategy" do
      signals = [
        build_signal(:ip_geolocation, :location, %{confidence: 0.80}),
        build_signal(:ip_geolocation, :location, %{confidence: 0.60})
      ]

      {:ok, aggregated} =
        VisitorCoordinator.aggregate_signals(signals, %{dedup_strategy: :average})

      assert aggregated.dedup_strategy == :average
    end

    test "computes per-category confidence" do
      signals = [
        build_signal(:ip_geolocation, :location, %{confidence: 0.90}),
        build_signal(:reverse_dns, :identity, %{confidence: 0.70}),
        build_signal(:whois, :identity, %{confidence: 0.80})
      ]

      {:ok, aggregated} = VisitorCoordinator.aggregate_signals(signals)

      assert Map.has_key?(aggregated.categories, :location)
      assert Map.has_key?(aggregated.categories, :identity)

      location_cat = aggregated.categories[:location]
      assert is_float(location_cat.avg_confidence)
      assert location_cat.signal_count >= 1
    end

    test "returns error for insufficient signals" do
      assert {:error, :insufficient_signals} =
               VisitorCoordinator.aggregate_signals([], %{min_signals: 1})
    end

    test "returns error for non-list input" do
      assert {:error, :invalid_signals} =
               VisitorCoordinator.aggregate_signals("bad")
    end

    test "handles single signal" do
      signals = [build_signal(:reputation, :reputation, %{confidence: 0.85})]

      {:ok, aggregated} = VisitorCoordinator.aggregate_signals(signals)

      assert aggregated.total_signals == 1
      assert aggregated.overall_confidence == 0.85
    end
  end

  # ===== score_intent/2 =====

  describe "score_intent/2" do
    test "scores purchase intent from pricing path" do
      visitor_data = %{
        ip: "10.0.0.1",
        path: "/pricing",
        referrer: "https://www.google.com/",
        user_agent: "Mozilla/5.0",
        signals: []
      }

      {:ok, intent} = VisitorCoordinator.score_intent(visitor_data)

      assert intent.intent_id =~ "intent_"
      assert intent.category == :purchase
      assert intent.score > 0.0
      assert is_float(intent.confidence)
      assert %DateTime{} = intent.scored_at
    end

    test "scores research intent from docs path" do
      visitor_data = %{path: "/docs/getting-started", signals: []}

      {:ok, intent} = VisitorCoordinator.score_intent(visitor_data)

      assert intent.category == :research
      assert intent.score > 0.0
    end

    test "scores competitive intent from compare path" do
      visitor_data = %{path: "/compare/alternative", signals: []}

      {:ok, intent} = VisitorCoordinator.score_intent(visitor_data)

      assert intent.category == :competitive
    end

    test "scores bot intent from bot user agent" do
      visitor_data = %{
        user_agent: "Googlebot/2.1 (+http://www.google.com/bot.html)",
        path: "/",
        signals: []
      }

      {:ok, intent} = VisitorCoordinator.score_intent(visitor_data)

      assert intent.category == :bot
      assert intent.score > 0.0
    end

    test "scores security scan intent from suspicious paths" do
      visitor_data = %{
        path: "/.env",
        user_agent: "Mozilla/5.0",
        signals: []
      }

      {:ok, intent} = VisitorCoordinator.score_intent(visitor_data)

      assert intent.category == :security_scan
    end

    test "returns unknown for ambiguous data" do
      visitor_data = %{
        path: "/some-random-page",
        user_agent: "Mozilla/5.0",
        signals: []
      }

      {:ok, intent} = VisitorCoordinator.score_intent(visitor_data, %{threshold: 0.9})

      # With high threshold, should be unknown
      assert intent.category == :unknown
    end

    test "includes breakdown when requested" do
      visitor_data = %{path: "/pricing", signals: []}

      {:ok, intent} =
        VisitorCoordinator.score_intent(visitor_data, %{include_breakdown: true})

      assert Map.has_key?(intent, :breakdown)
      assert Map.has_key?(intent.breakdown, :purchase)
      assert Map.has_key?(intent.breakdown, :research)
      assert Map.has_key?(intent.breakdown, :competitive)
      assert Map.has_key?(intent.breakdown, :bot)
    end

    test "excludes breakdown when not requested" do
      visitor_data = %{path: "/pricing", signals: []}

      {:ok, intent} =
        VisitorCoordinator.score_intent(visitor_data, %{include_breakdown: false})

      refute Map.has_key?(intent, :breakdown)
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_visitor_data} =
               VisitorCoordinator.score_intent("bad")
    end

    test "tracks signals used count" do
      signals = [
        build_signal(:behavioral, :behavior, %{value: %{intent_hint: :purchase}}),
        build_signal(:referrer, :behavior, %{value: %{referrer_type: :search_engine}})
      ]

      visitor_data = %{path: "/pricing", signals: signals}

      {:ok, intent} = VisitorCoordinator.score_intent(visitor_data)

      assert intent.signals_used == 2
    end

    test "confidence is bounded between 0 and 1" do
      visitor_data = %{path: "/pricing", signals: []}

      {:ok, intent} = VisitorCoordinator.score_intent(visitor_data)

      assert intent.confidence >= 0.0
      assert intent.confidence <= 1.0
    end

    test "generates unique intent IDs" do
      visitor_data = %{path: "/pricing", signals: []}

      {:ok, intent_a} = VisitorCoordinator.score_intent(visitor_data)
      {:ok, intent_b} = VisitorCoordinator.score_intent(visitor_data)

      assert intent_a.intent_id != intent_b.intent_id
    end
  end

  # ===== recommend_actions/2 =====

  describe "recommend_actions/2" do
    test "recommends actions for purchase intent" do
      enriched = %{
        visitor: %{ip: "10.0.0.1"},
        intent: %{category: :purchase, score: 0.8},
        signals: []
      }

      {:ok, result} = VisitorCoordinator.recommend_actions(enriched)

      assert result.recommendation_id =~ "rec_"
      assert result.intent_category == :purchase
      assert is_list(result.actions)
      assert length(result.actions) > 0
      assert %DateTime{} = result.recommended_at
    end

    test "recommends security actions for security_scan intent" do
      enriched = %{
        visitor: %{ip: "10.0.0.1"},
        intent: %{category: :security_scan, score: 0.7},
        signals: []
      }

      {:ok, result} = VisitorCoordinator.recommend_actions(enriched)

      security_actions = Enum.filter(result.actions, &(&1.team == :security))
      assert length(security_actions) > 0
    end

    test "filters actions by team" do
      enriched = %{
        visitor: %{ip: "10.0.0.1"},
        intent: %{category: :purchase, score: 0.8},
        signals: []
      }

      {:ok, result} =
        VisitorCoordinator.recommend_actions(enriched, %{team: :sales})

      assert result.team_filter == :sales

      for action <- result.actions do
        assert action.team == :sales
      end
    end

    test "limits number of actions" do
      enriched = %{
        visitor: %{ip: "10.0.0.1"},
        intent: %{category: :purchase, score: 0.8},
        signals: []
      }

      {:ok, result} =
        VisitorCoordinator.recommend_actions(enriched, %{max_actions: 1})

      assert length(result.actions) <= 1
    end

    test "filters by urgency threshold" do
      enriched = %{
        visitor: %{ip: "10.0.0.1"},
        intent: %{category: :purchase, score: 0.8},
        signals: []
      }

      {:ok, result} =
        VisitorCoordinator.recommend_actions(enriched, %{urgency_threshold: :high})

      for action <- result.actions do
        assert action.urgency in [:high, :critical]
      end
    end

    test "actions include priority and reason" do
      enriched = %{
        visitor: %{ip: "10.0.0.1"},
        intent: %{category: :research, score: 0.5},
        signals: []
      }

      {:ok, result} = VisitorCoordinator.recommend_actions(enriched)

      for action <- result.actions do
        assert is_binary(action.action)
        assert action.team in [:sales, :marketing, :security]
        assert action.urgency in [:critical, :high, :medium, :low]
        assert is_float(action.priority) or is_integer(action.priority)
        assert is_binary(action.reason)
      end
    end

    test "generates actions from threat signals" do
      enriched = %{
        visitor: %{ip: "10.0.0.1"},
        intent: %{category: :unknown, score: 0.1},
        signals: [
          build_signal(:reputation, :threat, %{
            value: %{threat_type: "malware"},
            confidence: 0.90
          })
        ]
      }

      {:ok, result} = VisitorCoordinator.recommend_actions(enriched)

      threat_actions =
        Enum.filter(result.actions, fn a ->
          String.contains?(a.reason, "threat")
        end)

      assert length(threat_actions) > 0
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_profile} =
               VisitorCoordinator.recommend_actions("bad")
    end

    test "handles enriched profile with missing intent" do
      enriched = %{
        visitor: %{ip: "10.0.0.1"},
        signals: []
      }

      {:ok, result} = VisitorCoordinator.recommend_actions(enriched)

      assert result.intent_category == :unknown
      assert is_list(result.actions)
    end

    test "sorts actions by priority descending" do
      enriched = %{
        visitor: %{ip: "10.0.0.1"},
        intent: %{category: :purchase, score: 0.8},
        signals: []
      }

      {:ok, result} = VisitorCoordinator.recommend_actions(enriched)

      priorities = Enum.map(result.actions, & &1.priority)

      # Verify descending order
      assert priorities == Enum.sort(priorities, :desc)
    end
  end

  # ===== Utility Functions =====

  describe "bot_user_agent?/1" do
    test "detects known bot patterns" do
      assert VisitorCoordinator.bot_user_agent?("Googlebot/2.1")
      assert VisitorCoordinator.bot_user_agent?("Mozilla/5.0 (compatible; Bingbot/2.0)")
      assert VisitorCoordinator.bot_user_agent?("AhrefsBot/7.0")
      assert VisitorCoordinator.bot_user_agent?("scrapy/2.5")
      assert VisitorCoordinator.bot_user_agent?("HeadlessChrome/96.0")
      assert VisitorCoordinator.bot_user_agent?("PhantomJS/2.1")
    end

    test "does not flag normal browsers" do
      refute VisitorCoordinator.bot_user_agent?(
               "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)"
             )

      refute VisitorCoordinator.bot_user_agent?(
               "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"
             )
    end

    test "returns false for nil" do
      refute VisitorCoordinator.bot_user_agent?(nil)
    end
  end

  describe "all_sources/0" do
    test "returns list of all supported sources" do
      sources = VisitorCoordinator.all_sources()

      assert is_list(sources)
      assert length(sources) > 0
      assert :ip_geolocation in sources
      assert :reverse_dns in sources
      assert :whois in sources
      assert :reputation in sources
      assert :behavioral in sources
      assert :referrer in sources
      assert :technology in sources
      assert :organization in sources
    end
  end
end
