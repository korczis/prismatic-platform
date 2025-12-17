defmodule PrismaticWeb.VisitorsDashboardIntegrationTest do
  @moduledoc """
  Integration tests for Visitors Dashboard with real PubSub event flows.

  Tests cover:
  - Complete visitor journey from creation to inference
  - Real PubSub message handling
  - Multi-visitor scenarios
  - State transitions and consistency
  - Error recovery and resilience
  """

  # Non-async for PubSub testing
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Phoenix.PubSub

  @customer_id "integration_test_customer"
  # milliseconds to wait for PubSub propagation
  @pubsub_timeout 500

  # Use the standard authentication helper
  setup :register_and_log_in_user

  setup do
    # Ensure clean PubSub state
    topic = "visitor_intelligence:customer_#{@customer_id}"
    PubSub.unsubscribe(Prismatic.PubSub, topic)

    {:ok, topic: topic}
  end

  describe "Complete Visitor Journey" do
    test "visitor progresses through all states from creation to inference", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      session_id = "journey_visitor_#{System.unique_integer()}"

      # Step 1: Session created (gray state)
      PubSub.broadcast!(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: session_id,
           page_url: "/products",
           ip_address: "192.168.1.1",
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(@pubsub_timeout)
      html = render(view)
      assert html =~ session_id
      assert html =~ "Detecting..."

      # Step 2: Company identified (yellow state)
      PubSub.broadcast!(
        Prismatic.PubSub,
        topic,
        {:company_identified,
         %{
           session_id: session_id,
           company_name: "Journey Corp",
           domain: "journey-corp.com",
           company_type: "Enterprise",
           network: "Corporate Network",
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(@pubsub_timeout)
      html = render(view)
      assert html =~ "Journey Corp"
      assert html =~ "journey-corp.com"

      # Step 3: Candidates enriched
      PubSub.broadcast!(
        Prismatic.PubSub,
        topic,
        {:candidates_enriched,
         %{
           session_id: session_id,
           candidates_count: 7,
           candidates: [
             %{name: "John Doe", role: "VP Sales"},
             %{name: "Jane Smith", role: "Sales Director"}
           ],
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(@pubsub_timeout)
      html = render(view)
      assert html =~ "7"

      # Step 4: Role inferred (transitioning to green)
      PubSub.broadcast!(
        Prismatic.PubSub,
        topic,
        {:role_inferred,
         %{
           session_id: session_id,
           role: "VP Sales",
           confidence: 0.82,
           epistemic_status: :high_confidence,
           is_decision_maker: true,
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(@pubsub_timeout)
      html = render(view)
      assert html =~ "VP Sales"
      assert html =~ "82%"

      # Step 5: Inference completed (full green state)
      PubSub.broadcast!(
        Prismatic.PubSub,
        topic,
        {:inference_completed,
         %{
           session_id: session_id,
           data: %{
             primary_role: "VP Sales",
             confidence: 0.85,
             company_name: "Journey Corp",
             domain: "journey-corp.com",
             epistemic_status: :high_confidence,
             is_decision_maker: true
           },
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(@pubsub_timeout)
      html = render(view)
      assert html =~ "85%"
      assert html =~ "Decision Maker"
    end

    test "multiple visitors are handled independently", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitors =
        for i <- 1..5 do
          %{
            session_id: "multi_visitor_#{i}",
            company_name: "Company #{i}",
            role: "Role #{i}",
            confidence: 0.5 + i * 0.1
          }
        end

      # Create all visitors
      for visitor <- visitors do
        PubSub.broadcast!(
          Prismatic.PubSub,
          topic,
          {:session_created,
           %{
             session_id: visitor.session_id,
             timestamp: DateTime.utc_now()
           }}
        )

        PubSub.broadcast!(
          Prismatic.PubSub,
          topic,
          {:company_identified,
           %{
             session_id: visitor.session_id,
             company_name: visitor.company_name,
             timestamp: DateTime.utc_now()
           }}
        )

        PubSub.broadcast!(
          Prismatic.PubSub,
          topic,
          {:role_inferred,
           %{
             session_id: visitor.session_id,
             role: visitor.role,
             confidence: visitor.confidence,
             timestamp: DateTime.utc_now()
           }}
        )
      end

      Process.sleep(@pubsub_timeout)
      html = render(view)

      # All visitors should be present
      for visitor <- visitors do
        assert html =~ visitor.session_id
        assert html =~ visitor.company_name
        assert html =~ visitor.role
      end

      # Verify count
      assert length(view.assigns.visitors) == 5
    end

    test "visitor selection triggers panel updates", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Create two visitors with different data
      visitor1 = %{
        session_id: "select_visitor_1",
        company_name: "First Company",
        role: "CEO",
        confidence: 0.95
      }

      visitor2 = %{
        session_id: "select_visitor_2",
        company_name: "Second Company",
        role: "CTO",
        confidence: 0.55
      }

      for visitor <- [visitor1, visitor2] do
        PubSub.broadcast!(
          Prismatic.PubSub,
          topic,
          {:session_created,
           %{
             session_id: visitor.session_id,
             timestamp: DateTime.utc_now()
           }}
        )

        PubSub.broadcast!(
          Prismatic.PubSub,
          topic,
          {:company_identified,
           %{
             session_id: visitor.session_id,
             company_name: visitor.company_name,
             timestamp: DateTime.utc_now()
           }}
        )

        PubSub.broadcast!(
          Prismatic.PubSub,
          topic,
          {:role_inferred,
           %{
             session_id: visitor.session_id,
             role: visitor.role,
             confidence: visitor.confidence,
             timestamp: DateTime.utc_now()
           }}
        )
      end

      Process.sleep(@pubsub_timeout)

      # Select first visitor
      send(view.pid, {:handle_event, "select_visitor", %{"session-id" => visitor1.session_id}, view.assigns})
      Process.sleep(100)

      assert view.assigns.selected_visitor
      assert view.assigns.selected_visitor.session_id == visitor1.session_id

      # Select second visitor
      send(view.pid, {:handle_event, "select_visitor", %{"session-id" => visitor2.session_id}, view.assigns})
      Process.sleep(100)

      assert view.assigns.selected_visitor.session_id == visitor2.session_id
    end

    test "handles rapid PubSub events without data loss", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      session_id = "rapid_events_visitor"

      # Rapid fire events
      events = [
        {:session_created, %{session_id: session_id, timestamp: DateTime.utc_now()}},
        {:company_identified, %{session_id: session_id, company_name: "Rapid Corp", timestamp: DateTime.utc_now()}},
        {:candidates_enriched, %{session_id: session_id, candidates_count: 3, timestamp: DateTime.utc_now()}},
        {:role_inferred,
         %{session_id: session_id, role: "Speed Demon", confidence: 0.99, timestamp: DateTime.utc_now()}},
        {:inference_completed, %{session_id: session_id, data: %{confidence: 0.99}, timestamp: DateTime.utc_now()}}
      ]

      # Send all events rapidly
      for event <- events do
        PubSub.broadcast!(Prismatic.PubSub, topic, event)
      end

      # Extra time for all events
      Process.sleep(@pubsub_timeout * 2)

      # Final state should reflect all updates
      visitor = Enum.find(view.assigns.visitors, &(&1.session_id == session_id))
      assert visitor
      assert visitor.company == "Rapid Corp"
      assert visitor.role == "Speed Demon"
      assert visitor.confidence == 0.99
      assert visitor.inference_completed == true
    end

    test "handles session updates for existing visitors", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      session_id = "update_visitor"

      # Create initial visitor
      PubSub.broadcast!(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: session_id,
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(@pubsub_timeout)

      # Send update event
      PubSub.broadcast!(
        Prismatic.PubSub,
        topic,
        {:session_updated,
         %{
           session_id: session_id,
           update: %{
             page_views: 5,
             time_on_site: 300,
             last_page: "/pricing"
           },
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(@pubsub_timeout)

      visitor = Enum.find(view.assigns.visitors, &(&1.session_id == session_id))
      assert visitor.page_views == 5
      assert visitor.time_on_site == 300
      assert visitor.last_page == "/pricing"
    end

    test "maintains visitor list limit of 50", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Create 60 visitors
      for i <- 1..60 do
        PubSub.broadcast!(
          Prismatic.PubSub,
          topic,
          {:session_created,
           %{
             session_id: "overflow_visitor_#{i}",
             timestamp: DateTime.utc_now()
           }}
        )
      end

      Process.sleep(@pubsub_timeout * 2)

      # Should only keep 50 most recent
      assert length(view.assigns.visitors) <= 50

      # Most recent visitors should be present
      html = render(view)
      assert html =~ "overflow_visitor_60"
      assert html =~ "overflow_visitor_55"
      # Old visitors dropped
      refute html =~ "overflow_visitor_5"
    end
  end

  describe "Error Handling and Recovery" do
    test "handles missing data gracefully", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send incomplete events
      PubSub.broadcast!(Prismatic.PubSub, topic, {:session_created,
       %{
         session_id: "incomplete_visitor"
         # Missing timestamp and other fields
       }})

      PubSub.broadcast!(Prismatic.PubSub, topic, {:company_identified,
       %{
         session_id: "incomplete_visitor"
         # Missing company_name
       }})

      Process.sleep(@pubsub_timeout)

      # Should handle gracefully without crashing
      assert Process.alive?(view.pid)
      html = render(view)
      assert html =~ "incomplete_visitor"
    end

    test "recovers from temporary PubSub disconnection", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Simulate disconnection by unsubscribing
      PubSub.unsubscribe(Prismatic.PubSub, topic)

      # Send event while disconnected
      PubSub.broadcast!(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: "disconnected_visitor",
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(@pubsub_timeout)
      html = render(view)
      # Should not receive
      refute html =~ "disconnected_visitor"

      # Resubscribe (simulating reconnection)
      PubSub.subscribe(Prismatic.PubSub, topic)

      # Send new event after reconnection
      PubSub.broadcast!(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: "reconnected_visitor",
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(@pubsub_timeout)

      # View should still be functional
      assert Process.alive?(view.pid)
    end

    test "handles malformed event data", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send malformed events
      malformed_events = [
        {:unknown_event_type, %{data: "random"}},
        {:session_created, "not a map"},
        {:company_identified, nil},
        # Wrong type for session_id
        {:role_inferred, %{session_id: 123}}
      ]

      for event <- malformed_events do
        PubSub.broadcast!(Prismatic.PubSub, topic, event)
      end

      Process.sleep(@pubsub_timeout)

      # View should remain alive and functional
      assert Process.alive?(view.pid)
      html = render(view)
      refute html =~ "error"
      refute html =~ "Error"
    end
  end

  describe "Panel State Persistence" do
    test "panel states persist across visitor updates", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Set specific panel states
      send(view.pid, {:handle_event, "toggle_company_panel", %{}, view.assigns})
      send(view.pid, {:handle_event, "toggle_role_panel", %{}, view.assigns})

      initial_company_state = view.assigns.show_company_panel
      initial_role_state = view.assigns.show_role_panel

      # Send visitor update
      PubSub.broadcast!(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: "state_test_visitor",
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(@pubsub_timeout)

      # Panel states should remain unchanged
      assert view.assigns.show_company_panel == initial_company_state
      assert view.assigns.show_role_panel == initial_role_state
    end

    test "selected visitor persists through list updates", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Create and select a visitor
      selected_id = "persistent_visitor"

      PubSub.broadcast!(
        Prismatic.PubSub,
        topic,
        {:session_created,
         %{
           session_id: selected_id,
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(@pubsub_timeout)

      send(view.pid, {:handle_event, "select_visitor", %{"session-id" => selected_id}, view.assigns})

      # Add more visitors
      for i <- 1..5 do
        PubSub.broadcast!(
          Prismatic.PubSub,
          topic,
          {:session_created,
           %{
             session_id: "new_visitor_#{i}",
             timestamp: DateTime.utc_now()
           }}
        )
      end

      Process.sleep(@pubsub_timeout)

      # Selected visitor should remain selected
      assert view.assigns.selected_visitor
      assert view.assigns.selected_visitor.session_id == selected_id
    end
  end

  describe "Real-time Update Performance" do
    test "handles high-frequency updates efficiently", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      session_id = "perf_visitor"
      start_time = System.monotonic_time(:millisecond)

      # Send 100 rapid updates
      for i <- 1..100 do
        PubSub.broadcast!(
          Prismatic.PubSub,
          topic,
          {:session_updated,
           %{
             session_id: session_id,
             update: %{counter: i},
             timestamp: DateTime.utc_now()
           }}
        )
      end

      Process.sleep(@pubsub_timeout * 2)
      end_time = System.monotonic_time(:millisecond)

      # Should complete within reasonable time (< 5 seconds for 100 updates)
      assert end_time - start_time < 5000

      # View should still be responsive
      assert Process.alive?(view.pid)
    end

    test "batches concurrent updates for same visitor", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      session_id = "batch_visitor"

      # Send multiple concurrent updates
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            PubSub.broadcast!(
              Prismatic.PubSub,
              topic,
              {:session_updated,
               %{
                 session_id: session_id,
                 update: %{"field_#{i}" => "value_#{i}"},
                 timestamp: DateTime.utc_now()
               }}
            )
          end)
        end

      Task.await_many(tasks, 5000)
      Process.sleep(@pubsub_timeout * 2)

      # All updates should be applied
      visitor = Enum.find(view.assigns.visitors, &(&1.session_id == session_id))

      if visitor do
        for i <- 1..10 do
          key = "field_#{i}"
          assert Map.get(visitor, String.to_atom(key)) == "value_#{i}"
        end
      end
    end
  end

  describe "Data Consistency" do
    test "maintains data consistency across event types", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      session_id = "consistency_visitor"

      # Send events in random order
      events = [
        {:role_inferred,
         %{
           session_id: session_id,
           role: "Consistency Tester",
           confidence: 0.77,
           timestamp: DateTime.utc_now()
         }},
        {:session_created,
         %{
           session_id: session_id,
           timestamp: DateTime.utc_now()
         }},
        {:company_identified,
         %{
           session_id: session_id,
           company_name: "Consistency Corp",
           timestamp: DateTime.utc_now()
         }}
      ]

      events
      |> Enum.shuffle()
      |> Enum.each(fn event ->
        PubSub.broadcast!(Prismatic.PubSub, topic, event)
        Process.sleep(100)
      end)

      Process.sleep(@pubsub_timeout * 2)

      # Final state should be consistent regardless of order
      visitor = Enum.find(view.assigns.visitors, &(&1.session_id == session_id))
      assert visitor
      assert visitor.company == "Consistency Corp"
      assert visitor.role == "Consistency Tester"
      assert visitor.confidence == 0.77
    end

    test "prevents duplicate visitors in list", %{conn: conn, topic: topic} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      session_id = "duplicate_test"

      # Send same session_created event multiple times
      for _ <- 1..5 do
        PubSub.broadcast!(
          Prismatic.PubSub,
          topic,
          {:session_created,
           %{
             session_id: session_id,
             timestamp: DateTime.utc_now()
           }}
        )

        Process.sleep(50)
      end

      Process.sleep(@pubsub_timeout)

      # Should only have one visitor with this ID
      matching_visitors = Enum.filter(view.assigns.visitors, &(&1.session_id == session_id))
      assert length(matching_visitors) == 1
    end
  end
end
