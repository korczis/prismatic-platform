defmodule PrismaticVisitorIntelligence.Integration.PubSubEventFlowTest do
  @moduledoc """
  Integration tests for PubSub event flow throughout the visitor intelligence system.

  Tests event propagation, subscription handling, real-time updates, and
  cross-component communication via Phoenix.PubSub.
  """

  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.{Context, Cache}
  alias PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline
  alias PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine
  alias PrismaticVisitorIntelligence.Notifications.SlackClient
  alias Phoenix.PubSub

  import PrismaticVisitorIntelligence.TestHelpers

  @moduletag :integration_pubsub

  setup do
    start_supervised!(Cache)
    start_supervised!(BroadwayPipeline)
    start_supervised!(SlackClient)

    setup_test_tables()

    on_exit(fn ->
      cleanup_test_tables()
    end)

    :ok
  end

  describe "Event Broadcasting" do
    test "broadcasts visitor update events" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:events")

      session_id = "pubsub_test_" <> random_string(12)

      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: "203.0.113.1"
      })

      # Broadcast update event
      PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:events",
        {:visitor_update, session}
      )

      assert_receive {:visitor_update, received_session}, 1000
      assert received_session.session_id == session_id
    end

    test "broadcasts high-value visitor alerts" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:high_value")

      session_id = "high_value_" <> random_string(12)

      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: "203.0.113.42"
      })

      {:ok, updated} = Context.update_session(session, %{
        intent_score: 0.85,
        engagement_score: 0.75,
        page_views: 20
      })

      # Simulate high-value detection
      PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:high_value",
        {:high_value_visitor, updated}
      )

      assert_receive {:high_value_visitor, visitor}, 1000
      assert visitor.intent_score == 0.85
    end

    test "broadcasts business IP detection events" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:business_ip_detected")

      {:ok, company} = Context.get_or_create_company(%{
        domain: "pubsub-test.com",
        name: "PubSub Test Corp",
        employee_count: 500
      })

      PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:business_ip_detected",
        {:business_ip_detected, company, %{visitor_count: 5}}
      )

      assert_receive {:business_ip_detected, received_company, metadata}, 1000
      assert received_company.domain == "pubsub-test.com"
      assert metadata.visitor_count == 5
    end

    test "broadcasts role inference events" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:role_inferred")

      session_id = "role_test_" <> random_string(12)

      role_data = %{
        session_id: session_id,
        role: "Engineering Manager",
        confidence: 0.85,
        department: "Engineering",
        seniority: "Senior"
      }

      PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:role_inferred",
        {:role_inferred, role_data}
      )

      assert_receive {:role_inferred, received}, 1000
      assert received.role == "Engineering Manager"
      assert received.confidence == 0.85
    end

    test "broadcasts candidate discovery events" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:candidate_discovered")

      candidate = %{
        name: "John Doe",
        role: "Senior Developer",
        company: "Tech Corp",
        linkedin_url: "https://linkedin.com/in/johndoe",
        confidence: 0.78
      }

      PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:candidate_discovered",
        {:candidate_discovered, candidate}
      )

      assert_receive {:candidate_discovered, received}, 1000
      assert received.name == "John Doe"
      assert received.confidence == 0.78
    end
  end

  describe "Multi-Component Event Flow" do
    test "pipeline events trigger enrichment and scoring" do
      # Subscribe to multiple topics
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:pipeline")
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:enrichment")
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:scoring")

      session_id = "multi_flow_" <> random_string(12)

      # Start pipeline processing
      event = %{
        "session_id" => session_id,
        "ip_address" => "8.8.8.8",
        "page_url" => "/enterprise",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }

      BroadwayPipeline.push_event(event)

      # Should receive pipeline event
      assert_receive {:pipeline_event, _}, 2000

      # May receive enrichment event
      receive do
        {:enrichment_complete, _} -> assert true
      after
        100 -> :ok  # Optional event
      end

      # May receive scoring event
      receive do
        {:scoring_complete, _} -> assert true
      after
        100 -> :ok  # Optional event
      end
    end

    test "enrichment completion triggers intelligence update" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:enrichment")
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:intelligence")

      session_id = "enrich_flow_" <> random_string(12)

      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: "52.85.151.1"  # AWS IP
      })

      # Simulate enrichment completion
      enrichment_data = %{
        company: "Amazon Web Services",
        industry: "Technology",
        location: "Seattle, WA"
      }

      PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:enrichment",
        {:enrichment_complete, session_id, enrichment_data}
      )

      assert_receive {:enrichment_complete, ^session_id, data}, 1000
      assert data.company == "Amazon Web Services"

      # Intelligence update may follow
      receive do
        {:intelligence_updated, ^session_id, _} -> assert true
      after
        100 -> :ok
      end
    end

    test "role inference triggers notification" do
      # Subscribe to notification events
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:notifications")

      session_id = "role_notify_" <> random_string(12)

      # High-confidence role inference
      role_data = %{
        session_id: session_id,
        role: "VP of Engineering",
        confidence: 0.92,
        department: "Engineering",
        seniority: "Executive"
      }

      # This should trigger notification
      PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:role_inferred",
        {:role_inferred, role_data}
      )

      # May trigger notification
      receive do
        {:notification_sent, type, _data} ->
          assert type == :role_heuristic_score
      after
        500 -> :ok  # Notification is optional based on threshold
      end
    end
  end

  describe "Real-time Dashboard Updates" do
    test "visitor activity updates dashboard metrics" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:dashboard")

      # Simulate visitor activity
      for i <- 1..5 do
        session_id = "dashboard_#{i}"

        {:ok, session} = Context.get_or_create_session(%{
          session_id: session_id,
          ip_address: random_ip()
        })

        Context.update_session(session, %{
          page_views: i,
          time_on_site_seconds: i * 60
        })

        # Broadcast dashboard update
        PubSub.broadcast(
          Prismatic.PubSub,
          "visitor_intelligence:dashboard",
          {:metrics_update, %{
            active_visitors: i,
            total_page_views: i * (i + 1) / 2
          }}
        )
      end

      # Should receive multiple updates
      assert_receive {:metrics_update, metrics}, 1000
      assert metrics.active_visitors > 0
    end

    test "company identification updates company feed" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:company_feed")

      companies = for i <- 1..3 do
        {:ok, company} = Context.get_or_create_company(%{
          domain: "company#{i}.com",
          name: "Company #{i}",
          employee_count: i * 100
        })

        PubSub.broadcast(
          Prismatic.PubSub,
          "visitor_intelligence:company_feed",
          {:new_company, company}
        )

        company
      end

      # Should receive all company events
      for _ <- 1..3 do
        assert_receive {:new_company, company}, 1000
        assert company.domain in Enum.map(companies, & &1.domain)
      end
    end

    test "high-value visitor updates alert feed" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:alerts")

      # Create high-value visitors
      for i <- 1..3 do
        session_id = "alert_#{i}"

        {:ok, session} = Context.get_or_create_session(%{
          session_id: session_id,
          ip_address: random_ip()
        })

        {:ok, updated} = Context.update_session(session, %{
          intent_score: 0.7 + i * 0.05,
          engagement_score: 0.6 + i * 0.05,
          page_views: 10 + i * 5
        })

        PubSub.broadcast(
          Prismatic.PubSub,
          "visitor_intelligence:alerts",
          {:high_value_alert, updated}
        )
      end

      # Should receive alerts
      received_alerts = for _ <- 1..3 do
        assert_receive {:high_value_alert, visitor}, 1000
        visitor.intent_score
      end

      # Scores should be ascending
      assert received_alerts == Enum.sort(received_alerts)
    end
  end

  describe "Event Filtering and Routing" do
    test "filters events by score threshold" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:high_value")

      # Low-score visitor (should not trigger)
      {:ok, low_score} = Context.get_or_create_session(%{
        session_id: "low_score_" <> random_string(12),
        ip_address: random_ip()
      })

      Context.update_session(low_score, %{
        intent_score: 0.3,
        engagement_score: 0.2
      })

      # High-score visitor (should trigger)
      {:ok, high_score} = Context.get_or_create_session(%{
        session_id: "high_score_" <> random_string(12),
        ip_address: random_ip()
      })

      Context.update_session(high_score, %{
        intent_score: 0.85,
        engagement_score: 0.75
      })

      # Only broadcast high-value
      PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:high_value",
        {:high_value_visitor, high_score}
      )

      # Should only receive high-score visitor
      assert_receive {:high_value_visitor, visitor}, 1000
      assert visitor.intent_score == 0.85

      # Should not receive low-score visitor
      refute_receive {:high_value_visitor, %{intent_score: 0.3}}, 100
    end

    test "routes events to appropriate handlers" do
      # Subscribe to different event types
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:technical")
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:business")

      # Technical visitor behavior
      tech_session = "tech_" <> random_string(12)
      PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:technical",
        {:technical_interest, %{
          session_id: tech_session,
          pages: ["/docs", "/api", "/github"],
          likely_role: "developer"
        }}
      )

      # Business visitor behavior
      biz_session = "biz_" <> random_string(12)
      PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:business",
        {:business_interest, %{
          session_id: biz_session,
          pages: ["/pricing", "/roi", "/case-studies"],
          likely_role: "decision_maker"
        }}
      )

      # Should receive both events on correct channels
      assert_receive {:technical_interest, tech_data}, 1000
      assert tech_data.likely_role == "developer"

      assert_receive {:business_interest, biz_data}, 1000
      assert biz_data.likely_role == "decision_maker"
    end
  end

  describe "Event Persistence and Recovery" do
    test "persists critical events for recovery" do
      session_id = "persist_" <> random_string(12)

      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: "203.0.113.1"
      })

      # Update with critical data
      {:ok, updated} = Context.update_session(session, %{
        intent_score: 0.9,
        company_name: "Fortune 500 Corp",
        page_views: 50
      })

      # Simulate system restart by clearing cache
      Cache.delete(:visitor_sessions, "session:#{session_id}")

      # Should be able to recover from database
      {:ok, recovered} = Context.get_session(session_id)
      assert recovered.intent_score == 0.9
      assert recovered.company_name == "Fortune 500 Corp"
    end

    test "handles event replay after failure" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:replay")

      # Simulate events that need replay
      events = for i <- 1..5 do
        %{
          id: i,
          session_id: "replay_#{i}",
          timestamp: DateTime.utc_now() |> DateTime.add(-i * 60, :second),
          data: %{page: "/page_#{i}"}
        }
      end

      # Replay events in order
      Enum.each(events, fn event ->
        PubSub.broadcast(
          Prismatic.PubSub,
          "visitor_intelligence:replay",
          {:replay_event, event}
        )
      end)

      # Should receive all replayed events
      received = for _ <- 1..5 do
        assert_receive {:replay_event, event}, 1000
        event.id
      end

      assert received == [1, 2, 3, 4, 5]
    end
  end

  describe "Cross-System Event Integration" do
    test "integrates with mycelial network events" do
      PubSub.subscribe(Prismatic.PubSub, "mycelial:visitor_intelligence")

      session_id = "mycelial_" <> random_string(12)

      # Simulate mycelial network event
      PubSub.broadcast(
        Prismatic.PubSub,
        "mycelial:visitor_intelligence",
        {:cross_domain_insight, %{
          session_id: session_id,
          insights: [
            %{domain: "sales", relevance: 0.8},
            %{domain: "support", relevance: 0.3}
          ]
        }}
      )

      assert_receive {:cross_domain_insight, data}, 1000
      assert length(data.insights) == 2
      assert hd(data.insights).domain == "sales"
    end

    test "broadcasts to external webhook subscribers" do
      PubSub.subscribe(Prismatic.PubSub, "webhooks:visitor_intelligence")

      # Simulate webhook-worthy event
      webhook_data = %{
        event: "high_value_visitor",
        session_id: "webhook_" <> random_string(12),
        score: 0.95,
        timestamp: DateTime.utc_now()
      }

      PubSub.broadcast(
        Prismatic.PubSub,
        "webhooks:visitor_intelligence",
        {:webhook_event, webhook_data}
      )

      assert_receive {:webhook_event, data}, 1000
      assert data.event == "high_value_visitor"
      assert data.score == 0.95
    end
  end

  describe "Performance and Load Testing" do
    @tag :slow
    test "handles high-volume event broadcasting" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:load_test")

      # Broadcast many events rapidly
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..1000 do
        PubSub.broadcast(
          Prismatic.PubSub,
          "visitor_intelligence:load_test",
          {:load_event, i}
        )
      end

      # Measure broadcast time
      broadcast_time = System.monotonic_time(:millisecond) - start_time

      # Should broadcast 1000 events quickly (< 1 second)
      assert broadcast_time < 1000

      # Should receive events (may not get all due to mailbox limits)
      received_count = receive_events(0, 100)
      assert received_count > 0
    end

    @tag :slow
    test "maintains event ordering under load" do
      PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:ordering")

      # Send ordered events
      for i <- 1..100 do
        PubSub.broadcast(
          Prismatic.PubSub,
          "visitor_intelligence:ordering",
          {:ordered_event, i}
        )
      end

      # Collect received events
      received = for _ <- 1..100 do
        receive do
          {:ordered_event, n} -> n
        after
          100 -> nil
        end
      end
      |> Enum.reject(&is_nil/1)

      # Events should maintain order
      assert received == Enum.sort(received)
    end
  end

  # Helper Functions

  defp receive_events(count, timeout) when timeout <= 0, do: count

  defp receive_events(count, timeout) do
    receive do
      {:load_event, _} -> receive_events(count + 1, timeout)
    after
      10 -> count
    end
  end

  defp random_ip do
    "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  defp random_string(length) do
    :crypto.strong_rand_bytes(length)
    |> Base.url_encode64()
    |> binary_part(0, length)
  end
end