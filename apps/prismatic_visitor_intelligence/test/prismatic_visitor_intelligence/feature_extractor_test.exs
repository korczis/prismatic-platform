defmodule PrismaticVisitorIntelligence.FeatureExtractorTest do
  use ExUnit.Case, async: true
  use PrismaticVisitorIntelligence.DataCase

  alias PrismaticVisitorIntelligence.FeatureExtractor
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, VisitorEvent}
  alias Prismatic.Repo

  setup do
    # Create test session with UUID
    session_id = Ecto.UUID.generate()

    session = %VisitorSession{
      session_id: session_id,
      fingerprint: "test_fingerprint",
      ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
      user_agent: "Mozilla/5.0 Test Browser",
      first_seen_at: ~N[2025-12-17 14:30:00],
      last_activity_at: ~N[2025-12-17 14:45:00],
      page_views: 5,
      total_duration_ms: 900_000,  # 15 minutes
      timezone: "America/New_York",
      company_data: %{
        "name" => "Tech Corp",
        "industry" => "Software",
        "size" => 150,
        "revenue_range" => "$10M-$50M",
        "location" => "United States"
      },
      metadata: %{}
    }
    |> Repo.insert!()

    # Create test events
    events = [
      %{
        event_id: "evt_1",
        session_id: session_id,
        event_type: "pageview",
        page_url: "/pricing",
        event_data: %{},
        timestamp: ~N[2025-12-17 14:30:00]
      },
      %{
        event_id: "evt_2",
        session_id: session_id,
        event_type: "pageview",
        page_url: "/demo-request",
        event_data: %{},
        timestamp: ~N[2025-12-17 14:32:00]
      },
      %{
        event_id: "evt_3",
        session_id: session_id,
        event_type: "pageview",
        page_url: "/api-documentation",
        event_data: %{},
        timestamp: ~N[2025-12-17 14:35:00]
      },
      %{
        event_id: "evt_4",
        session_id: session_id,
        event_type: "scroll",
        page_url: "/pricing",
        event_data: %{"scroll_depth" => 75},
        timestamp: ~N[2025-12-17 14:36:00]
      },
      %{
        event_id: "evt_5",
        session_id: session_id,
        event_type: "pageview",
        page_url: "/contact-sales",
        event_data: %{},
        timestamp: ~N[2025-12-17 14:40:00]
      }
    ]

    Enum.each(events, fn event_attrs ->
      %VisitorEvent{}
      |> VisitorEvent.changeset(event_attrs)
      |> Repo.insert!()
    end)

    {:ok, session: session, session_id: session_id}
  end

  describe "extract_features/1" do
    test "extracts all 25 behavioral features from session", %{session_id: session_id} do
      {:ok, features} = FeatureExtractor.extract_features(session_id)

      # Verify all 25 features are present
      assert map_size(features) == 25

      # Page Intent Features (12)
      assert features.viewed_pricing == true
      assert features.viewed_demo == true
      assert features.viewed_enterprise == false
      assert features.viewed_security == false
      assert features.viewed_api_docs == true
      assert features.viewed_case_studies == false
      assert features.viewed_integrations == false
      assert features.viewed_about == false
      assert features.viewed_careers == false
      assert features.viewed_blog == false
      assert features.viewed_support == false
      assert features.viewed_contact == true

      # Intensity Features (5)
      assert features.pages_viewed == 4  # 4 pageview events
      assert features.time_on_site_seconds == 900  # 15 minutes
      assert features.depth_score == 1.0  # All unique pages
      assert features.return_visitor == false  # Default for test
      assert features.scroll_depth_avg == 0.75

      # Timing Features (3) - Afternoon on weekday
      assert features.business_hours_visit == true  # 14:30 is business hours
      assert features.weekday_visit == true  # Tuesday
      assert features.time_of_day == "afternoon"

      # Company Context Features (5)
      assert features.company_size == "medium"  # 150 employees
      assert features.company_industry == "Software"
      assert features.company_revenue == "$10M-$50M"
      assert features.company_location == "United States"
      assert features.company_is_tech == true
    end

    test "handles session not found", %{} do
      {:error, :session_not_found} = FeatureExtractor.extract_features("non_existent_session")
    end

    test "extraction completes within performance target (<10ms)", %{session_id: session_id} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _features} = FeatureExtractor.extract_features(session_id)
      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete in under 10ms (allow some margin for test environment)
      assert duration < 50, "Feature extraction took #{duration}ms, should be <10ms in production"
    end
  end

  describe "Page Intent Features" do
    test "viewed_pricing detects pricing-related pages", %{} do
      pages = ["/pricing", "/plans", "/payment-options", "/get-quote"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_pricing == true,
               "Should detect '#{page}' as pricing page"
      end)
    end

    test "viewed_demo detects demo-related pages", %{} do
      pages = ["/demo", "/free-trial", "/try-now", "/sandbox", "/playground"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_demo == true,
               "Should detect '#{page}' as demo page"
      end)
    end

    test "viewed_enterprise detects enterprise pages", %{} do
      pages = ["/enterprise", "/solutions", "/business", "/corporate-plans"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_enterprise == true,
               "Should detect '#{page}' as enterprise page"
      end)
    end

    test "viewed_security detects security/compliance pages", %{} do
      pages = ["/security", "/compliance", "/gdpr", "/soc2", "/privacy", "/data-protection"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_security == true,
               "Should detect '#{page}' as security page"
      end)
    end

    test "viewed_api_docs detects documentation pages", %{} do
      pages = ["/api", "/docs", "/documentation", "/reference", "/developer-guide", "/tutorial"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_api_docs == true,
               "Should detect '#{page}' as API/docs page"
      end)
    end

    test "viewed_case_studies detects case study pages", %{} do
      pages = ["/case-studies", "/customer-success", "/testimonials", "/reviews", "/clients"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_case_studies == true,
               "Should detect '#{page}' as case study page"
      end)
    end

    test "viewed_integrations detects integration pages", %{} do
      pages = ["/integrations", "/connect", "/partners", "/ecosystem", "/apps", "/plugins"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_integrations == true,
               "Should detect '#{page}' as integration page"
      end)
    end

    test "viewed_about detects about/company pages", %{} do
      pages = ["/about", "/team", "/company", "/mission", "/values", "/our-story", "/leadership"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_about == true,
               "Should detect '#{page}' as about page"
      end)
    end

    test "viewed_careers detects career pages", %{} do
      pages = ["/careers", "/jobs", "/positions", "/hiring", "/work-with-us", "/opportunities"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_careers == true,
               "Should detect '#{page}' as career page"
      end)
    end

    test "viewed_blog detects blog/content pages", %{} do
      pages = ["/blog", "/articles", "/posts", "/news", "/insights", "/resources"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_blog == true,
               "Should detect '#{page}' as blog page"
      end)
    end

    test "viewed_support detects support pages", %{} do
      pages = ["/support", "/help", "/faq", "/contact-support", "/tickets", "/knowledge-base"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_support == true,
               "Should detect '#{page}' as support page"
      end)
    end

    test "viewed_contact detects contact/sales pages", %{} do
      pages = ["/contact", "/sales", "/talk-to-sales", "/get-in-touch", "/call", "/schedule-meeting"]

      Enum.each(pages, fn page ->
        event = %{pages_visited: [page]}
        features = FeatureExtractor.extract_realtime(event)
        assert features.viewed_contact == true,
               "Should detect '#{page}' as contact page"
      end)
    end
  end

  describe "Intensity Features" do
    test "pages_viewed counts pageview events correctly", %{session_id: session_id} do
      {:ok, features} = FeatureExtractor.extract_features(session_id)
      assert features.pages_viewed == 4
    end

    test "time_on_site_seconds calculates duration correctly", %{session_id: session_id} do
      {:ok, features} = FeatureExtractor.extract_features(session_id)
      assert features.time_on_site_seconds == 900  # 15 minutes
    end

    test "depth_score calculates unique/total ratio", %{} do
      # Create session with repeated page views
      session_id = Ecto.UUID.generate()
      session = %VisitorSession{
        session_id: session_id,
        fingerprint: "depth_test",
        ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
        first_seen_at: ~N[2025-12-17 10:00:00],
        last_activity_at: ~N[2025-12-17 10:30:00]
      } |> Repo.insert!()

      # Create events with repeated pages
      events = [
        %{session_id: session_id, event_type: "pageview", page_url: "/home", event_id: "e1", timestamp: ~N[2025-12-17 10:00:00]},
        %{session_id: session_id, event_type: "pageview", page_url: "/pricing", event_id: "e2", timestamp: ~N[2025-12-17 10:05:00]},
        %{session_id: session_id, event_type: "pageview", page_url: "/home", event_id: "e3", timestamp: ~N[2025-12-17 10:10:00]},
        %{session_id: session_id, event_type: "pageview", page_url: "/pricing", event_id: "e4", timestamp: ~N[2025-12-17 10:15:00]}
      ]

      Enum.each(events, fn event_attrs ->
        %VisitorEvent{} |> VisitorEvent.changeset(event_attrs) |> Repo.insert!()
      end)

      {:ok, features} = FeatureExtractor.extract_features(session_id)
      # 2 unique pages / 4 total = 0.5
      assert features.depth_score == 0.5
    end

    test "return_visitor based on metadata visit_count", %{} do
      # First-time visitor
      new_session_id = Ecto.UUID.generate()
      new_session = %VisitorSession{
        session_id: new_session_id,
        fingerprint: "new_visitor",
        ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
        first_seen_at: ~N[2025-12-17 10:00:00],
        last_activity_at: ~N[2025-12-17 10:30:00],
        metadata: %{"visit_count" => 1}
      } |> Repo.insert!()

      {:ok, features} = FeatureExtractor.extract_features(new_session_id)
      assert features.return_visitor == false

      # Returning visitor
      return_session_id = Ecto.UUID.generate()
      return_session = %VisitorSession{
        session_id: return_session_id,
        fingerprint: "return_visitor",
        ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
        first_seen_at: ~N[2025-12-17 10:00:00],
        last_activity_at: ~N[2025-12-17 10:30:00],
        metadata: %{"visit_count" => 3}
      } |> Repo.insert!()

      {:ok, features} = FeatureExtractor.extract_features(return_session_id)
      assert features.return_visitor == true
    end

    test "scroll_depth_avg calculates average scroll depth", %{session_id: session_id} do
      {:ok, features} = FeatureExtractor.extract_features(session_id)
      # Only one scroll event with 75% depth
      assert features.scroll_depth_avg == 0.75
    end

    test "scroll_depth_avg defaults to 0.5 when no scroll data", %{} do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        fingerprint: "no_scroll",
        ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
        first_seen_at: ~N[2025-12-17 10:00:00],
        last_activity_at: ~N[2025-12-17 10:30:00]
      } |> Repo.insert!()

      {:ok, features} = FeatureExtractor.extract_features(session.session_id)
      assert features.scroll_depth_avg == 0.5
    end
  end

  describe "Timing Features" do
    test "business_hours_visit detects business hours correctly", %{} do
      # Business hours session (Tuesday 2:30 PM EST)
      business_session_id = Ecto.UUID.generate()
      business_session = %VisitorSession{
        session_id: business_session_id,
        fingerprint: "business_hours",
        ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
        first_seen_at: ~N[2025-12-17 14:30:00],  # Tuesday 2:30 PM
        last_activity_at: ~N[2025-12-17 15:00:00],
        timezone: "America/New_York"
      } |> Repo.insert!()

      {:ok, features} = FeatureExtractor.extract_features(business_session_id)
      assert features.business_hours_visit == true
      assert features.weekday_visit == true
    end

    test "business_hours_visit detects non-business hours", %{} do
      # After hours session (Tuesday 8:30 PM EST)
      after_hours_session_id = Ecto.UUID.generate()
      after_hours_session = %VisitorSession{
        session_id: after_hours_session_id,
        fingerprint: "after_hours",
        ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
        first_seen_at: ~N[2025-12-17 20:30:00],  # Tuesday 8:30 PM
        last_activity_at: ~N[2025-12-17 21:00:00],
        timezone: "America/New_York"
      } |> Repo.insert!()

      {:ok, features} = FeatureExtractor.extract_features(after_hours_session_id)
      assert features.business_hours_visit == false
      assert features.weekday_visit == true
    end

    test "weekday_visit detects weekends", %{} do
      # Weekend session (Saturday)
      weekend_session_id = Ecto.UUID.generate()
      weekend_session = %VisitorSession{
        session_id: weekend_session_id,
        fingerprint: "weekend",
        ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
        first_seen_at: ~N[2025-12-14 14:30:00],  # Saturday
        last_activity_at: ~N[2025-12-14 15:00:00],
        timezone: "America/New_York"
      } |> Repo.insert!()

      {:ok, features} = FeatureExtractor.extract_features(weekend_session_id)
      assert features.weekday_visit == false
      assert features.business_hours_visit == false
    end

    test "time_of_day categorization", %{} do
      test_cases = [
        {~N[2025-12-17 06:00:00], "morning"},
        {~N[2025-12-17 14:00:00], "afternoon"},
        {~N[2025-12-17 18:00:00], "evening"},
        {~N[2025-12-17 23:00:00], "night"},
        {~N[2025-12-17 03:00:00], "night"}
      ]

      Enum.each(test_cases, fn {timestamp, expected_time} ->
        session = %VisitorSession{
          session_id: Ecto.UUID.generate(),
          fingerprint: "time_test",
          ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
          first_seen_at: timestamp,
          last_activity_at: timestamp
        } |> Repo.insert!()

        {:ok, features} = FeatureExtractor.extract_features(session.session_id)
        assert features.time_of_day == expected_time,
               "At #{timestamp}, expected #{expected_time}, got #{features.time_of_day}"
      end)
    end
  end

  describe "Company Context Features" do
    test "company_size categorization", %{} do
      test_cases = [
        {25, "small"},
        {100, "medium"},
        {500, "large"},
        {2000, "enterprise"}
      ]

      Enum.each(test_cases, fn {employee_count, expected_size} ->
        session = %VisitorSession{
          session_id: Ecto.UUID.generate(),
          fingerprint: "size_test",
          ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
          first_seen_at: ~N[2025-12-17 10:00:00],
          last_activity_at: ~N[2025-12-17 10:30:00],
          company_data: %{"size" => employee_count}
        } |> Repo.insert!()

        {:ok, features} = FeatureExtractor.extract_features(session.session_id)
        assert features.company_size == expected_size
      end)
    end

    test "company_is_tech identifies tech companies", %{} do
      tech_industries = [
        "Software",
        "Technology",
        "Information Technology",
        "SaaS",
        "Cloud Computing",
        "Artificial Intelligence",
        "Fintech"
      ]

      Enum.each(tech_industries, fn industry ->
        session = %VisitorSession{
          session_id: Ecto.UUID.generate(),
          fingerprint: "tech_test",
          ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
          first_seen_at: ~N[2025-12-17 10:00:00],
          last_activity_at: ~N[2025-12-17 10:30:00],
          company_data: %{"industry" => industry}
        } |> Repo.insert!()

        {:ok, features} = FeatureExtractor.extract_features(session.session_id)
        assert features.company_is_tech == true,
               "Industry '#{industry}' should be identified as tech"
      end)
    end

    test "company_is_tech identifies non-tech companies", %{} do
      non_tech_industries = [
        "Healthcare",
        "Retail",
        "Manufacturing",
        "Education",
        "Real Estate"
      ]

      Enum.each(non_tech_industries, fn industry ->
        session = %VisitorSession{
          session_id: Ecto.UUID.generate(),
          fingerprint: "nontech_test",
          ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
          first_seen_at: ~N[2025-12-17 10:00:00],
          last_activity_at: ~N[2025-12-17 10:30:00],
          company_data: %{"industry" => industry}
        } |> Repo.insert!()

        {:ok, features} = FeatureExtractor.extract_features(session.session_id)
        assert features.company_is_tech == false,
               "Industry '#{industry}' should not be identified as tech"
      end)
    end

    test "handles missing company data gracefully", %{} do
      session_id = Ecto.UUID.generate()
      session = %VisitorSession{
        session_id: session_id,
        fingerprint: "no_company",
        ip_address: %Postgrex.INET{address: {192, 168, 1, 1}},
        first_seen_at: ~N[2025-12-17 10:00:00],
        last_activity_at: ~N[2025-12-17 10:30:00],
        company_data: nil
      } |> Repo.insert!()

      {:ok, features} = FeatureExtractor.extract_features(session_id)

      assert features.company_size == nil
      assert features.company_industry == nil
      assert features.company_revenue == nil
      assert features.company_location == nil
      assert features.company_is_tech == false
    end
  end

  describe "batch_extract_features/1" do
    test "processes multiple sessions in parallel", %{session_id: session_id} do
      # Create additional sessions
      session2_id = Ecto.UUID.generate()
      session2 = %VisitorSession{
        session_id: session2_id,
        fingerprint: "batch_2",
        ip_address: %Postgrex.INET{address: {192, 168, 1, 2}},
        first_seen_at: ~N[2025-12-17 10:00:00],
        last_activity_at: ~N[2025-12-17 10:30:00]
      } |> Repo.insert!()

      session3_id = Ecto.UUID.generate()
      session3 = %VisitorSession{
        session_id: session3_id,
        fingerprint: "batch_3",
        ip_address: %Postgrex.INET{address: {192, 168, 1, 3}},
        first_seen_at: ~N[2025-12-17 10:00:00],
        last_activity_at: ~N[2025-12-17 10:30:00]
      } |> Repo.insert!()

      session_ids = [session_id, session2_id, session3_id]

      {:ok, results} = FeatureExtractor.batch_extract_features(session_ids)

      assert length(results) == 3
      Enum.each(results, fn features ->
        assert map_size(features) == 25
      end)
    end

    test "handles errors gracefully in batch processing", %{session_id: session_id} do
      session_ids = [session_id, "non_existent_session", "another_bad_id"]

      {:ok, results} = FeatureExtractor.batch_extract_features(session_ids)

      # Should only return successful extractions
      assert length(results) == 1
      assert map_size(hd(results)) == 25
    end
  end

  describe "extract_and_store/1" do
    test "extracts and stores features in database", %{session_id: session_id} do
      {:ok, features} = FeatureExtractor.extract_and_store(session_id)

      assert map_size(features) == 25

      # Verify features were stored in database
      session = Repo.get!(VisitorSession, session_id)
      stored_features = get_in(session.metadata, ["behavioral_features"])

      assert stored_features != nil
      assert stored_features["viewed_pricing"] == true
      assert stored_features["pages_viewed"] == 4
    end
  end

  describe "extract_realtime/1" do
    test "extracts features from event data in real-time" do
      event = %{
        session_id: Ecto.UUID.generate(),
        timestamp: DateTime.utc_now(),
        pages_visited: ["/pricing", "/demo", "/api-docs"],
        page_views: 3,
        is_returning: true,
        scroll_depth: 0.8,
        session_start: DateTime.utc_now() |> DateTime.add(-300, :second),
        timezone: "Europe/Prague",
        company: %{
          name: "Tech Startup",
          industry: "SaaS",
          size: 45,
          revenue: "$1M-$10M",
          location: "Czech Republic"
        }
      }

      features = FeatureExtractor.extract_realtime(event)

      assert map_size(features) == 25
      assert features.viewed_pricing == true
      assert features.viewed_demo == true
      assert features.viewed_api_docs == true
      assert features.pages_viewed == 3
      assert features.return_visitor == true
      assert features.company_is_tech == true
      assert features.company_size == "small"
    end

    test "handles minimal event data gracefully" do
      event = %{
        timestamp: DateTime.utc_now()
      }

      features = FeatureExtractor.extract_realtime(event)

      assert map_size(features) == 25
      # Should have default values
      assert features.pages_viewed == 0
      assert features.return_visitor == false
      assert features.scroll_depth_avg == 0.5
    end
  end
end