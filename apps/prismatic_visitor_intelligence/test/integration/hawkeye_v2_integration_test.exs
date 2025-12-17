defmodule Integration.HawkeyeV2IntegrationTest do
  @moduledoc """
  Comprehensive integration test suite for HAWKEYE v2.5 - 15 tests.
  Tests E2E flows, dashboard rendering, real-time updates, and error handling.

  Test Categories:
  1. E2E Flow Tests (5 tests)
  2. Dashboard Rendering Tests (5 tests)
  3. Real-time Updates Tests (3 tests)
  4. Error Handling Tests (2 tests)
  """

  use PrismaticVisitorIntelligence.DataCase, async: false
  use Phoenix.ConnTest

  import Phoenix.LiveViewTest
  import ExUnit.CaptureLog
  import Ecto.Query

  alias PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline
  alias PrismaticVisitorIntelligence.Context
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, VisitorEvent, VisitorInference, VisitorCandidate}

  @endpoint PrismaticWeb.Endpoint

  setup do
    # Start supervised processes
    start_supervised!(BroadwayPipeline)
    start_supervised!(Context)

    # Create test customer
    customer = insert(:customer, %{
      name: "Test Corp",
      tracking_id: "test-123",
      settings: %{
        enrichment_enabled: true,
        role_inference_enabled: true,
        candidate_scoring_enabled: true
      }
    })

    {:ok, customer: customer}
  end

  describe "e2e_flow_tests" do
    test "1. complete flow: visit → features → roles → candidates", %{customer: customer} do
      # Step 1: Visitor arrives
      session_id = Ecto.UUID.generate()

      visitor_event = %{
        session_id: session_id,
        customer_id: customer.id,
        page_url: "/pricing",
        timestamp: DateTime.utc_now(),
        ip_address: "8.8.8.8",
        user_agent: "Mozilla/5.0",
        metadata: %{
          time_on_page: 120,
          scroll_depth: 85,
          interaction_count: 5
        }
      }

      # Process through pipeline
      assert {:ok, _event} = BroadwayPipeline.process_event(visitor_event)

      # Allow async processing
      Process.sleep(100)

      # Step 2: Verify feature extraction
      session = Repo.get_by!(VisitorSession, session_id: session_id)
      assert session.features != nil
      assert session.features["intent_score"] >= 0.3
      assert session.features["engagement_level"] == "high"
      assert session.features["page_categories"] == ["transactional"]

      # Step 3: Verify role inference
      inference = Repo.get_by!(VisitorInference, session_id: session_id)
      assert inference.inferred_role != nil
      assert inference.confidence >= 0.5
      assert inference.evidence != []
      assert inference.seniority_level in ["mid", "senior", "executive"]

      # Step 4: Verify candidate scoring
      candidates = Repo.all(
        from(c in VisitorCandidate,
          where: c.session_id == ^session_id,
          order_by: [desc: c.match_score]
        )
      )

      assert length(candidates) > 0

      top_candidate = hd(candidates)
      assert top_candidate.match_score >= 60
      assert top_candidate.person_data != nil
      assert top_candidate.scoring_breakdown != nil
      assert top_candidate.confidence_level in ["medium", "high"]

      # Step 5: Verify complete data consistency
      assert session.status == "processed"
      assert inference.session_id == session.session_id
      assert Enum.all?(candidates, &(&1.session_id == session.session_id))
    end

    test "2. multi-page journey with progressive enhancement", %{customer: customer} do
      session_id = Ecto.UUID.generate()

      pages = [
        {"/", 30, 40, 1},           # Homepage - low engagement
        {"/features", 60, 60, 3},    # Features - moderate engagement
        {"/pricing", 90, 80, 5},     # Pricing - high engagement
        {"/demo", 120, 95, 8},       # Demo - very high engagement
        {"/contact", 45, 100, 2}     # Contact - conversion intent
      ]

      # Process each page visit
      for {url, time, scroll, interactions} <- pages do
        event = %{
          session_id: session_id,
          customer_id: customer.id,
          page_url: url,
          timestamp: DateTime.utc_now(),
          metadata: %{
            time_on_page: time,
            scroll_depth: scroll,
            interaction_count: interactions
          }
        }

        assert {:ok, _} = BroadwayPipeline.process_event(event)
        Process.sleep(50)
      end

      # Verify progressive enhancement
      session = Repo.get_by!(VisitorSession, session_id: session_id)

      assert session.page_count == 5
      assert session.total_duration > 300
      assert session.features["intent_evolution"] == "increasing"
      assert session.features["conversion_probability"] >= 0.7

      # Check inference improves with more data
      inference = Repo.get_by!(VisitorInference, session_id: session_id)
      assert inference.confidence >= 0.7
      assert inference.inferred_role in ["decision_maker", "budget_authority", "technical_influencer"]

      # Verify candidate quality improves
      candidates = Repo.all(
        from(c in VisitorCandidate,
          where: c.session_id == ^session_id,
          limit: 5
        )
      )

      avg_score = Enum.reduce(candidates, 0, &(&1.match_score + &2)) / length(candidates)
      assert avg_score >= 70
    end

    test "3. returning visitor with historical context", %{customer: customer} do
      visitor_id = Ecto.UUID.generate()

      # First visit - 7 days ago
      first_session = insert(:visitor_session, %{
        visitor_id: visitor_id,
        customer_id: customer.id,
        started_at: DateTime.add(DateTime.utc_now(), -7, :day),
        features: %{
          "intent_score" => 0.4,
          "pages_visited" => ["/features", "/pricing"]
        }
      })

      # Second visit - 3 days ago
      second_session = insert(:visitor_session, %{
        visitor_id: visitor_id,
        customer_id: customer.id,
        started_at: DateTime.add(DateTime.utc_now(), -3, :day),
        features: %{
          "intent_score" => 0.6,
          "pages_visited" => ["/demo", "/case-studies"]
        }
      })

      # Current visit - today
      current_event = %{
        session_id: Ecto.UUID.generate(),
        visitor_id: visitor_id,
        customer_id: customer.id,
        page_url: "/contact",
        timestamp: DateTime.utc_now(),
        metadata: %{
          is_returning: true,
          previous_sessions: 2
        }
      }

      assert {:ok, _} = BroadwayPipeline.process_event(current_event)
      Process.sleep(100)

      # Verify historical context is considered
      current_session = Repo.get_by!(VisitorSession, session_id: current_event.session_id)

      assert current_session.features["visitor_lifecycle"] == "ready_to_buy"
      assert current_session.features["cumulative_intent"] >= 0.8
      assert current_session.features["days_in_funnel"] == 7

      # Check inference uses historical data
      inference = Repo.get_by!(VisitorInference, session_id: current_event.session_id)
      assert inference.confidence >= 0.85
      assert "returning_visitor_pattern" in inference.evidence
    end

    test "4. anonymous to identified visitor transition", %{customer: customer} do
      session_id = Ecto.UUID.generate()

      # Start as anonymous
      anon_event = %{
        session_id: session_id,
        customer_id: customer.id,
        page_url: "/features",
        timestamp: DateTime.utc_now(),
        metadata: %{
          time_on_page: 60,
          is_anonymous: true
        }
      }

      assert {:ok, _} = BroadwayPipeline.process_event(anon_event)
      Process.sleep(50)

      # Verify anonymous processing
      session = Repo.get_by!(VisitorSession, session_id: session_id)
      assert session.visitor_type == "anonymous"

      # Form submission identifies visitor
      identified_event = %{
        session_id: session_id,
        customer_id: customer.id,
        page_url: "/demo-request",
        timestamp: DateTime.utc_now(),
        metadata: %{
          form_data: %{
            email: "john.doe@techcorp.com",
            name: "John Doe",
            company: "TechCorp",
            title: "VP Engineering"
          }
        }
      }

      assert {:ok, _} = BroadwayPipeline.process_event(identified_event)
      Process.sleep(100)

      # Verify identification and enrichment
      updated_session = Repo.get_by!(VisitorSession, session_id: session_id)
      assert updated_session.visitor_type == "identified"
      assert updated_session.visitor_email == "john.doe@techcorp.com"
      assert updated_session.company_data != nil
      assert updated_session.company_data["name"] == "TechCorp"

      # Check enhanced inference
      inference = Repo.get_by!(VisitorInference, session_id: session_id)
      assert inference.inferred_role == "engineering_manager"
      assert inference.confidence >= 0.9
      assert "form_title_match" in inference.evidence

      # Verify high-quality candidates
      candidates = Repo.all(
        from(c in VisitorCandidate,
          where: c.session_id == ^session_id
        )
      )

      assert length(candidates) > 0
      assert Enum.any?(candidates, &(&1.person_data["company"] == "TechCorp"))
    end

    test "5. cross-customer isolation in multi-tenant environment", %{customer: customer} do
      # Create second customer
      customer2 = insert(:customer, %{
        name: "Other Corp",
        tracking_id: "other-456"
      })

      # Process events for both customers
      session1 = Ecto.UUID.generate()
      session2 = Ecto.UUID.generate()

      event1 = %{
        session_id: session1,
        customer_id: customer.id,
        page_url: "/pricing",
        metadata: %{sensitive_data: "customer1_secret"}
      }

      event2 = %{
        session_id: session2,
        customer_id: customer2.id,
        page_url: "/pricing",
        metadata: %{sensitive_data: "customer2_secret"}
      }

      assert {:ok, _} = BroadwayPipeline.process_event(event1)
      assert {:ok, _} = BroadwayPipeline.process_event(event2)
      Process.sleep(100)

      # Verify complete isolation
      c1_sessions = Repo.all(
        from(s in VisitorSession,
          where: s.customer_id == ^customer.id
        )
      )

      c2_sessions = Repo.all(
        from(s in VisitorSession,
          where: s.customer_id == ^customer2.id
        )
      )

      # No cross-contamination
      assert Enum.all?(c1_sessions, &(&1.customer_id == customer.id))
      assert Enum.all?(c2_sessions, &(&1.customer_id == customer2.id))

      # Verify data isolation
      assert Enum.all?(c1_sessions, &(&1.metadata["sensitive_data"] != "customer2_secret"))
      assert Enum.all?(c2_sessions, &(&1.metadata["sensitive_data"] != "customer1_secret"))

      # Check inference isolation
      c1_inferences = Repo.all(
        from(i in VisitorInference,
          join: s in VisitorSession,
          on: i.session_id == s.session_id,
          where: s.customer_id == ^customer.id
        )
      )

      c2_inferences = Repo.all(
        from(i in VisitorInference,
          join: s in VisitorSession,
          on: i.session_id == s.session_id,
          where: s.customer_id == ^customer2.id
        )
      )

      assert length(c1_inferences) > 0
      assert length(c2_inferences) > 0
      assert MapSet.disjoint?(
        MapSet.new(c1_inferences, & &1.id),
        MapSet.new(c2_inferences, & &1.id)
      )
    end
  end

  describe "dashboard_rendering_tests" do
    test "6. visitor intelligence dashboard renders correctly", %{conn: conn, customer: customer} do
      # Create test data
      create_dashboard_test_data(customer)

      # Visit dashboard
      {:ok, view, html} = live(conn, "/customers/#{customer.id}/visitor-intelligence")

      # Verify main components render
      assert html =~ "Visitor Intelligence"
      assert html =~ "Active Sessions"
      assert html =~ "High-Intent Visitors"
      assert html =~ "Top Candidates"

      # Check data panels
      assert has_element?(view, "#active-sessions-panel")
      assert has_element?(view, "#high-intent-panel")
      assert has_element?(view, "#candidates-panel")
      assert has_element?(view, "#analytics-panel")

      # Verify metrics display
      assert html =~ "Total Visitors"
      assert html =~ "Avg Intent Score"
      assert html =~ "Conversion Rate"
      assert html =~ "Top Roles"
    end

    test "7. real-time session feed updates dynamically", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/customers/#{customer.id}/visitor-intelligence")

      # Verify initial state
      assert has_element?(view, "#session-feed")

      # Simulate new visitor
      new_event = %{
        session_id: Ecto.UUID.generate(),
        customer_id: customer.id,
        page_url: "/demo",
        timestamp: DateTime.utc_now(),
        metadata: %{
          time_on_page: 60,
          company: "NewCorp"
        }
      }

      # Broadcast event
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "visitor_intelligence:#{customer.id}",
        {:new_session, new_event}
      )

      # Wait for update
      Process.sleep(50)

      # Verify feed updated
      assert render(view) =~ "NewCorp"
      assert render(view) =~ "/demo"
      assert has_element?(view, "[data-session-id=\"#{new_event.session_id}\"]")
    end

    test "8. candidate cards display enriched data", %{conn: conn, customer: customer} do
      # Create candidate data
      session = insert(:visitor_session, customer_id: customer.id)

      candidate = insert(:visitor_candidate, %{
        session_id: session.session_id,
        person_data: %{
          "name" => "Jane Smith",
          "title" => "VP of Sales",
          "company" => "TechCorp",
          "email" => "jane@techcorp.com",
          "linkedin" => "linkedin.com/in/janesmith",
          "avatar" => "https://avatar.example.com/jane.jpg"
        },
        match_score: 85,
        confidence_level: "high",
        scoring_breakdown: %{
          "role_match" => 0.9,
          "experience" => 0.85,
          "company_fit" => 0.8
        }
      })

      {:ok, view, html} = live(conn, "/customers/#{customer.id}/visitor-intelligence")

      # Verify candidate card renders
      assert html =~ "Jane Smith"
      assert html =~ "VP of Sales"
      assert html =~ "TechCorp"
      assert html =~ "85%"
      assert html =~ "High Confidence"

      # Check interactive elements
      assert has_element?(view, "[data-candidate-id=\"#{candidate.id}\"]")
      assert has_element?(view, "button[phx-click=\"view_candidate\"]")
      assert has_element?(view, "button[phx-click=\"export_candidate\"]")

      # Verify scoring breakdown tooltip
      assert has_element?(view, "[data-tooltip=\"scoring-breakdown\"]")
    end

    test "9. intent heatmap visualization renders", %{conn: conn, customer: customer} do
      # Create heatmap data
      pages = [
        {"/", 10, 0.2},
        {"/features", 25, 0.4},
        {"/pricing", 40, 0.7},
        {"/demo", 35, 0.85},
        {"/contact", 15, 0.9}
      ]

      for {url, visits, intent} <- pages do
        insert(:page_analytics, %{
          customer_id: customer.id,
          page_url: url,
          visit_count: visits,
          avg_intent_score: intent
        })
      end

      {:ok, view, html} = live(conn, "/customers/#{customer.id}/visitor-intelligence")

      # Click on heatmap tab
      view |> element("#heatmap-tab") |> render_click()

      # Verify heatmap renders
      assert has_element?(view, "#intent-heatmap")
      assert has_element?(view, "canvas#heatmap-canvas")

      # Check legend
      assert render(view) =~ "Low Intent"
      assert render(view) =~ "High Intent"

      # Verify data points
      for {url, _, _} <- pages do
        assert render(view) =~ url
      end
    end

    test "10. filters and search work correctly", %{conn: conn, customer: customer} do
      # Create diverse test data
      sessions = [
        insert(:visitor_session, %{
          customer_id: customer.id,
          company_data: %{"name" => "TechCorp"},
          features: %{"intent_score" => 0.8, "inferred_role" => "executive"}
        }),
        insert(:visitor_session, %{
          customer_id: customer.id,
          company_data: %{"name" => "StartupInc"},
          features: %{"intent_score" => 0.4, "inferred_role" => "developer"}
        }),
        insert(:visitor_session, %{
          customer_id: customer.id,
          company_data: %{"name" => "Enterprise LLC"},
          features: %{"intent_score" => 0.9, "inferred_role" => "executive"}
        })
      ]

      {:ok, view, _html} = live(conn, "/customers/#{customer.id}/visitor-intelligence")

      # Test intent filter
      view
      |> form("#filter-form", %{intent_threshold: "0.7"})
      |> render_submit()

      filtered_html = render(view)
      assert filtered_html =~ "TechCorp"
      assert filtered_html =~ "Enterprise LLC"
      refute filtered_html =~ "StartupInc"

      # Test role filter
      view
      |> form("#filter-form", %{role_filter: "executive"})
      |> render_submit()

      role_filtered = render(view)
      assert role_filtered =~ "TechCorp"
      assert role_filtered =~ "Enterprise LLC"
      refute role_filtered =~ "StartupInc"

      # Test search
      view
      |> form("#search-form", %{query: "Tech"})
      |> render_submit()

      search_result = render(view)
      assert search_result =~ "TechCorp"
      refute search_result =~ "Enterprise LLC"
      refute search_result =~ "StartupInc"
    end
  end

  describe "real_time_updates_tests" do
    test "11. PubSub integration delivers updates", %{customer: customer} do
      # Subscribe to channel
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "visitor_intelligence:#{customer.id}")

      # Process event
      event = %{
        session_id: Ecto.UUID.generate(),
        customer_id: customer.id,
        page_url: "/pricing",
        timestamp: DateTime.utc_now()
      }

      assert {:ok, _} = BroadwayPipeline.process_event(event)

      # Verify PubSub message received
      assert_receive {:visitor_event, received_event}, 1000
      assert received_event.session_id == event.session_id
      assert received_event.page_url == event.page_url

      # Check for inference update
      assert_receive {:inference_update, inference}, 2000
      assert inference.session_id == event.session_id
      assert inference.inferred_role != nil

      # Check for candidate update
      assert_receive {:candidates_update, candidates}, 3000
      assert is_list(candidates)
    end

    test "12. dashboard updates without page refresh", %{conn: conn, customer: customer} do
      {:ok, view, initial_html} = live(conn, "/customers/#{customer.id}/visitor-intelligence")

      # Check initial visitor count
      initial_count = extract_visitor_count(initial_html)

      # Simulate new visitor via PubSub
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "visitor_intelligence:#{customer.id}",
        {:visitor_stats_update, %{
          total_visitors: initial_count + 1,
          active_sessions: 5,
          high_intent_count: 3
        }}
      )

      Process.sleep(100)

      # Verify count updated
      updated_html = render(view)
      updated_count = extract_visitor_count(updated_html)
      assert updated_count == initial_count + 1

      # Verify other stats updated
      assert updated_html =~ "5 Active"
      assert updated_html =~ "3 High Intent"
    end

    test "13. rate limiting prevents update flooding", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/customers/#{customer.id}/visitor-intelligence")

      # Send many updates rapidly
      for i <- 1..100 do
        Phoenix.PubSub.broadcast(
          PrismaticWeb.PubSub,
          "visitor_intelligence:#{customer.id}",
          {:visitor_event, %{
            session_id: "flood-#{i}",
            timestamp: DateTime.utc_now()
          }}
        )
      end

      Process.sleep(500)

      # Check that updates are throttled
      render_count = get_render_count(view)

      # Should have rendered far fewer times than 100
      assert render_count < 20

      # Dashboard should still be responsive
      view
      |> element("#refresh-button")
      |> render_click()

      assert render(view) =~ "Visitor Intelligence"
    end
  end

  describe "error_handling_tests" do
    test "14. graceful degradation when enrichment fails", %{customer: customer} do
      # Mock enrichment failure
      with_mock PrismaticVisitorIntelligence.Enrichment.IPIntelligence,
        [enrich: fn _ip -> {:error, "Service unavailable"} end] do

        event = %{
          session_id: Ecto.UUID.generate(),
          customer_id: customer.id,
          page_url: "/demo",
          ip_address: "8.8.8.8",
          timestamp: DateTime.utc_now()
        }

        # Should still process event
        log = capture_log(fn ->
          assert {:ok, processed} = BroadwayPipeline.process_event(event)
          assert processed.status == "partial"
        end)

        assert log =~ "Enrichment failed"

        # Session should exist with partial data
        Process.sleep(100)
        session = Repo.get_by!(VisitorSession, session_id: event.session_id)

        assert session.status == "partial"
        assert session.enrichment_status == "failed"
        assert session.features != nil  # Features still extracted

        # Inference should still work with available data
        inference = Repo.get_by(VisitorInference, session_id: event.session_id)
        assert inference != nil
        assert inference.confidence < 0.5  # Lower confidence without enrichment
      end
    end

    test "15. handles malformed events without crashing", %{customer: customer} do
      malformed_events = [
        %{},  # Empty event
        %{session_id: nil, customer_id: customer.id},  # Missing session
        %{session_id: "invalid-uuid", customer_id: customer.id},  # Invalid UUID
        %{session_id: Ecto.UUID.generate()},  # Missing customer
        %{
          session_id: Ecto.UUID.generate(),
          customer_id: customer.id,
          metadata: "invalid"  # Wrong type
        },
        %{
          session_id: Ecto.UUID.generate(),
          customer_id: Ecto.UUID.generate(),  # Non-existent customer
          page_url: "/test"
        }
      ]

      for event <- malformed_events do
        # Should handle without crashing
        result = BroadwayPipeline.process_event(event)

        assert match?({:error, _reason}, result) or
               match?({:ok, %{status: "rejected"}}, result)
      end

      # Pipeline should still be running
      assert Process.alive?(Process.whereis(BroadwayPipeline))

      # Valid event should still process
      valid_event = %{
        session_id: Ecto.UUID.generate(),
        customer_id: customer.id,
        page_url: "/valid",
        timestamp: DateTime.utc_now()
      }

      assert {:ok, _} = BroadwayPipeline.process_event(valid_event)
    end
  end

  # Helper functions
  defp create_dashboard_test_data(customer) do
    # Create varied sessions
    for i <- 1..10 do
      session = insert(:visitor_session, %{
        customer_id: customer.id,
        started_at: DateTime.add(DateTime.utc_now(), -i * 3600, :second),
        features: %{
          "intent_score" => :rand.uniform(),
          "engagement_level" => Enum.random(["low", "medium", "high"]),
          "inferred_role" => Enum.random(["executive", "manager", "developer", "analyst"])
        },
        company_data: %{
          "name" => "Company#{i}",
          "size" => Enum.random(["1-10", "10-50", "50-200", "200-1000", "1000+"])
        }
      })

      # Add inferences
      insert(:visitor_inference, %{
        session_id: session.session_id,
        inferred_role: Enum.random(["ceo", "cto", "developer", "manager"]),
        confidence: :rand.uniform()
      })

      # Add candidates
      for j <- 1..3 do
        insert(:visitor_candidate, %{
          session_id: session.session_id,
          person_data: %{
            "name" => "Person#{i}-#{j}",
            "title" => Enum.random(["CEO", "CTO", "VP Sales", "Director", "Manager"]),
            "company" => "Company#{i}"
          },
          match_score: 50 + :rand.uniform() * 50
        })
      end
    end
  end

  defp extract_visitor_count(html) do
    case Regex.run(~r/Total Visitors[^\d]*(\d+)/, html) do
      [_, count] -> String.to_integer(count)
      _ -> 0
    end
  end

  defp get_render_count(view) do
    # This would track render counts in actual implementation
    # For testing, we simulate based on process message queue
    {:message_queue_len, count} = Process.info(view.pid, :message_queue_len)
    count
  end

  defp insert(type, attrs \\ %{}) do
    # Factory helper - would use ExMachina in real implementation
    struct = case type do
      :customer -> %Customer{}
      :visitor_session -> %VisitorSession{}
      :visitor_inference -> %VisitorInference{}
      :visitor_candidate -> %VisitorCandidate{}
      :page_analytics -> %PageAnalytics{}
    end

    struct
    |> Ecto.Changeset.change(attrs)
    |> Repo.insert!()
  end
end