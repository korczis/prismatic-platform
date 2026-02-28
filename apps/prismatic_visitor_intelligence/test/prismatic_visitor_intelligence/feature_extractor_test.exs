defmodule PrismaticVisitorIntelligence.FeatureExtractorTest do
  @moduledoc """
  Comprehensive tests for the HAWKEYE Feature Extractor module.

  Tests 25 behavioral features across 4 categories:
  - Page Intent (12 features)
  - Intensity (5 features)
  - Timing (3 features)
  - Company Context (5 features)
  """
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.FeatureExtractor

  describe "extract_features/1 with session map" do
    test "extracts all 25 features from valid session" do
      session = build_full_session()
      {:ok, features} = FeatureExtractor.extract_features(session)

      # Page Intent (12 features)
      assert Map.has_key?(features, :viewed_pricing)
      assert Map.has_key?(features, :viewed_demo)
      assert Map.has_key?(features, :viewed_enterprise)
      assert Map.has_key?(features, :viewed_security)
      assert Map.has_key?(features, :viewed_api_docs)
      assert Map.has_key?(features, :viewed_case_studies)
      assert Map.has_key?(features, :viewed_integrations)
      assert Map.has_key?(features, :viewed_about)
      assert Map.has_key?(features, :viewed_careers)
      assert Map.has_key?(features, :viewed_blog)
      assert Map.has_key?(features, :viewed_support)
      assert Map.has_key?(features, :viewed_contact)

      # Intensity (5 features)
      assert Map.has_key?(features, :pages_viewed)
      assert Map.has_key?(features, :time_on_site_seconds)
      assert Map.has_key?(features, :depth_score)
      assert Map.has_key?(features, :return_visitor)
      assert Map.has_key?(features, :scroll_depth_avg)

      # Timing (3 features)
      assert Map.has_key?(features, :business_hours_visit)
      assert Map.has_key?(features, :weekday_visit)
      assert Map.has_key?(features, :time_of_day)

      # Company Context (5 features)
      assert Map.has_key?(features, :company_size)
      assert Map.has_key?(features, :company_industry)
      assert Map.has_key?(features, :company_revenue)
      assert Map.has_key?(features, :company_location)
      assert Map.has_key?(features, :company_is_tech)

      # Verify count
      assert map_size(features) == 25
    end

    test "returns error for session_id lookup (database not available)" do
      result = FeatureExtractor.extract_features("invalid_session_id")
      assert {:error, :session_not_found} = result
    end
  end

  describe "page intent feature extraction" do
    test "detects pricing page views" do
      session = %{pages_visited: ["/pricing", "/features"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_pricing == true
    end

    test "detects demo page views" do
      session = %{pages_visited: ["/demo", "/try-free"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_demo == true
    end

    test "detects enterprise page views" do
      session = %{pages_visited: ["/enterprise", "/solutions"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_enterprise == true
    end

    test "detects security page views" do
      session = %{pages_visited: ["/security", "/gdpr", "/compliance"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_security == true
    end

    test "detects API docs page views" do
      session = %{pages_visited: ["/api", "/docs", "/documentation"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_api_docs == true
    end

    test "detects case studies page views" do
      session = %{pages_visited: ["/case-studies", "/customer-stories"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_case_studies == true
    end

    test "detects integrations page views" do
      session = %{pages_visited: ["/integrations", "/partners"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_integrations == true
    end

    test "detects about page views" do
      session = %{pages_visited: ["/about", "/team", "/company"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_about == true
    end

    test "detects careers page views" do
      session = %{pages_visited: ["/careers", "/jobs"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_careers == true
    end

    test "detects blog page views" do
      session = %{pages_visited: ["/blog", "/articles"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_blog == true
    end

    test "detects support page views" do
      session = %{pages_visited: ["/support", "/help", "/faq"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_support == true
    end

    test "detects contact page views" do
      session = %{pages_visited: ["/contact", "/sales"]}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.viewed_contact == true
    end

    test "returns false for unvisited page categories" do
      session = %{pages_visited: ["/home", "/some-random-page"]}
      {:ok, features} = FeatureExtractor.extract_features(session)

      assert features.viewed_pricing == false
      assert features.viewed_demo == false
      assert features.viewed_enterprise == false
    end
  end

  describe "intensity feature extraction" do
    test "counts pages viewed" do
      session = %{page_views: 5}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.pages_viewed == 5
    end

    test "calculates time on site from duration" do
      session = %{total_duration_ms: 300_000}  # 5 minutes
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.time_on_site_seconds == 300
    end

    test "calculates time on site from timestamps" do
      now = NaiveDateTime.utc_now()
      five_min_ago = NaiveDateTime.add(now, -300, :second)
      session = %{first_seen_at: five_min_ago, last_activity_at: now}

      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.time_on_site_seconds == 300
    end

    test "calculates depth score from pages visited" do
      session = %{pages_visited: ["/a", "/b", "/a", "/c", "/b"]}  # 3 unique / 5 total
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.depth_score == 0.6
    end

    test "detects return visitor from visit_count" do
      session = %{visit_count: 3}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.return_visitor == true
    end

    test "detects first-time visitor" do
      session = %{visit_count: 1}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.return_visitor == false
    end

    test "calculates average scroll depth from events" do
      events = [
        %{event_type: "scroll", event_data: %{"scroll_depth" => 50}},
        %{event_type: "scroll", event_data: %{"scroll_depth" => 100}}
      ]
      session = %{events: events}

      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.scroll_depth_avg == 0.75
    end

    test "defaults scroll depth to 0.5 when no data" do
      session = %{}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.scroll_depth_avg == 0.5
    end
  end

  describe "timing feature extraction" do
    test "detects business hours visit (9am local time)" do
      # Wednesday 9am America/New_York
      timestamp = DateTime.new!(~D[2025-12-10], ~T[14:00:00], "Etc/UTC")
      session = %{first_seen_at: timestamp, timezone: "America/New_York"}

      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.business_hours_visit == true
    end

    test "detects non-business hours visit (8pm local time)" do
      # Wednesday 8pm America/New_York
      timestamp = DateTime.new!(~D[2025-12-11], ~T[01:00:00], "Etc/UTC")
      session = %{first_seen_at: timestamp, timezone: "America/New_York"}

      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.business_hours_visit == false
    end

    test "detects weekday visit" do
      # Wednesday
      timestamp = DateTime.new!(~D[2025-12-10], ~T[12:00:00], "Etc/UTC")
      session = %{first_seen_at: timestamp}

      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.weekday_visit == true
    end

    test "detects weekend visit" do
      # Saturday
      timestamp = DateTime.new!(~D[2025-12-13], ~T[12:00:00], "Etc/UTC")
      session = %{first_seen_at: timestamp}

      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.weekday_visit == false
    end

    test "categorizes morning time" do
      timestamp = DateTime.new!(~D[2025-12-10], ~T[09:00:00], "Etc/UTC")
      session = %{first_seen_at: timestamp, timezone: "Etc/UTC"}

      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.time_of_day == "morning"
    end

    test "categorizes afternoon time" do
      timestamp = DateTime.new!(~D[2025-12-10], ~T[14:00:00], "Etc/UTC")
      session = %{first_seen_at: timestamp, timezone: "Etc/UTC"}

      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.time_of_day == "afternoon"
    end

    test "categorizes evening time" do
      timestamp = DateTime.new!(~D[2025-12-10], ~T[18:00:00], "Etc/UTC")
      session = %{first_seen_at: timestamp, timezone: "Etc/UTC"}

      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.time_of_day == "evening"
    end

    test "categorizes night time" do
      timestamp = DateTime.new!(~D[2025-12-10], ~T[23:00:00], "Etc/UTC")
      session = %{first_seen_at: timestamp, timezone: "Etc/UTC"}

      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.time_of_day == "night"
    end
  end

  describe "company context feature extraction" do
    test "extracts company size category from employee count" do
      session = %{company_profile: %{employee_count: 100}}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.company_size == "medium"
    end

    test "categorizes small companies (< 50 employees)" do
      session = %{company: %{size: 25}}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.company_size == "small"
    end

    test "categorizes medium companies (50-249 employees)" do
      session = %{company: %{size: 150}}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.company_size == "medium"
    end

    test "categorizes large companies (250-999 employees)" do
      session = %{company: %{size: 500}}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.company_size == "large"
    end

    test "categorizes enterprise companies (1000+ employees)" do
      session = %{company: %{size: 5000}}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.company_size == "enterprise"
    end

    test "extracts company industry" do
      session = %{company: %{industry: "Software"}}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.company_industry == "Software"
    end

    test "extracts company revenue range" do
      session = %{company: %{revenue_range: "$10M-$50M"}}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.company_revenue == "$10M-$50M"
    end

    test "extracts company location" do
      session = %{company: %{location: "San Francisco, CA"}}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.company_location == "San Francisco, CA"
    end

    test "detects tech company from industry" do
      session = %{company: %{industry: "Software"}}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.company_is_tech == true
    end

    test "detects non-tech company" do
      session = %{company: %{industry: "Manufacturing"}}
      {:ok, features} = FeatureExtractor.extract_features(session)
      assert features.company_is_tech == false
    end

    test "tech industries are correctly identified" do
      tech_industries = [
        "Software", "Technology", "Information Technology",
        "SaaS", "Cloud Computing", "Artificial Intelligence",
        "Cybersecurity", "Fintech", "E-commerce"
      ]

      for industry <- tech_industries do
        session = %{company: %{industry: industry}}
        {:ok, features} = FeatureExtractor.extract_features(session)
        assert features.company_is_tech == true,
          "Expected #{industry} to be classified as tech"
      end
    end
  end

  describe "batch_extract_features/1" do
    test "extracts features from multiple sessions" do
      sessions = [
        %{pages_visited: ["/pricing"]},
        %{pages_visited: ["/demo"]},
        %{pages_visited: ["/enterprise"]}
      ]

      {:ok, results} = FeatureExtractor.batch_extract_features(sessions)

      assert length(results) == 3
      assert Enum.at(results, 0).viewed_pricing == true
      assert Enum.at(results, 1).viewed_demo == true
      assert Enum.at(results, 2).viewed_enterprise == true
    end

    test "handles empty list" do
      {:ok, results} = FeatureExtractor.batch_extract_features([])
      assert results == []
    end
  end

  describe "extract_realtime/1" do
    test "extracts features for real-time event processing" do
      event = %{
        pages_visited: ["/pricing", "/demo"],
        page_views: 5,
        scroll_depth: 0.75,
        is_returning: true,
        timestamp: DateTime.utc_now(),
        timezone: "America/New_York",
        company: %{
          size: 100,
          industry: "Software"
        }
      }

      features = FeatureExtractor.extract_realtime(event)

      assert features.viewed_pricing == true
      assert features.viewed_demo == true
      assert features.pages_viewed == 5
      assert features.scroll_depth_avg == 0.75
      assert features.return_visitor == true
      assert features.company_is_tech == true
    end
  end

  describe "store_features/2" do
    test "stores features and returns stored data" do
      features = %{viewed_pricing: true, pages_viewed: 5}

      {:ok, result} = FeatureExtractor.store_features("session_123", features)

      assert result.session_id == "session_123"
      assert result.features == features
      assert %DateTime{} = result.stored_at
    end
  end

  describe "extract_and_store/1" do
    test "returns error for database lookup" do
      result = FeatureExtractor.extract_and_store("session_123")
      assert {:error, :session_not_found} = result
    end
  end

  # Helper functions

  defp build_full_session do
    now = NaiveDateTime.utc_now()
    five_min_ago = NaiveDateTime.add(now, -300, :second)

    %{
      first_seen_at: five_min_ago,
      last_activity_at: now,
      timezone: "America/New_York",
      page_views: 10,
      visit_count: 3,
      pages_visited: ["/pricing", "/demo", "/enterprise", "/about"],
      events: [
        %{event_type: "pageview", page_url: "/pricing"},
        %{event_type: "pageview", page_url: "/demo"},
        %{event_type: "scroll", event_data: %{"scroll_depth" => 80}},
        %{event_type: "scroll", event_data: %{"scroll_depth" => 60}}
      ],
      company: %{
        size: 200,
        industry: "Software",
        revenue_range: "$10M-$50M",
        location: "San Francisco, CA"
      }
    }
  end
end
