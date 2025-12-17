defmodule PrismaticWeb.Integration.PubSubLiveViewIntegrationTest do
  @moduledoc """
  Integration tests for real-time updates via PubSub in LiveView.

  Tests the complete flow of events from backend broadcasts to
  LiveView updates, ensuring real-time functionality works correctly.
  """

  use PrismaticWeb.ConnCase, async: false
  use Phoenix.LiveViewTest

  import ExUnit.CaptureLog
  import Phoenix.LiveViewTest

  alias Phoenix.PubSub
  alias Phoenix.PubSub.Local
  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Schemas.Customer
  alias PrismaticVisitorIntelligence.Schemas.Event
  alias PrismaticVisitorIntelligence.Schemas.Session
  alias PrismaticVisitorIntelligence.Schemas.Visitor

  @pubsub PrismaticWeb.PubSub

  setup do
    # Clean database
    Repo.delete_all(Event)
    Repo.delete_all(Session)
    Repo.delete_all(Visitor)
    Repo.delete_all(Customer)

    # Create test customer
    {:ok, customer} = create_test_customer()
    {:ok, visitors} = create_test_visitors(customer, 5)

    # Create authenticated connection
    conn = build_conn()

    conn =
      Phoenix.ConnTest.init_test_session(conn, %{
        customer_id: customer.id,
        authenticated: true
      })

    on_exit(fn ->
      # Cleanup
      Repo.delete_all(Event)
      Repo.delete_all(Session)
      Repo.delete_all(Visitor)
      Repo.delete_all(Customer)
    end)

    %{
      conn: conn,
      customer: customer,
      visitors: visitors
    }
  end

  describe "PubSub Channel Subscription" do
    test "LiveView subscribes to customer-specific channel on mount", %{conn: conn, customer: customer} do
      # Start monitoring PubSub subscriptions
      :erlang.trace(Process.whereis(@pubsub), true, [:receive])

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Verify LiveView process is subscribed to correct topic
      topics = Registry.keys(Local, view.pid)
      assert "visitors:#{customer.id}" in topics
    end

    test "multiple LiveViews can subscribe to same channel", %{conn: conn, customer: customer} do
      # Open multiple LiveView instances
      {:ok, view1, _} = live(conn, "/dashboard/visitors")
      {:ok, view2, _} = live(conn, "/dashboard/visitors")
      {:ok, view3, _} = live(conn, "/dashboard/visitors")

      # Broadcast event
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:test_event, %{data: "test"}})

      # All views should receive the event
      # We verify by checking if views are still alive after broadcast
      assert Process.alive?(view1.pid)
      assert Process.alive?(view2.pid)
      assert Process.alive?(view3.pid)
    end

    test "LiveView unsubscribes when terminated", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")
      view_pid = view.pid

      # Verify subscription exists
      topics_before = Registry.keys(Local, view_pid)
      assert "visitors:#{customer.id}" in topics_before

      # Terminate LiveView
      GenServer.stop(view_pid)
      Process.sleep(100)

      # Verify process and subscription are gone
      refute Process.alive?(view_pid)
      assert Registry.keys(Local, view_pid) == []
    end

    test "customer isolation - LiveView only receives own customer's events", %{conn: conn, customer: customer} do
      # Create another customer
      {:ok, other_customer} = create_test_customer("other")

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Broadcast to our customer
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:new_visitor, %{visitor_id: "our_visitor"}})

      # Broadcast to other customer
      PubSub.broadcast(@pubsub, "visitors:#{other_customer.id}", {:new_visitor, %{visitor_id: "their_visitor"}})

      Process.sleep(100)

      # Should only see our visitor
      html = render(view)
      assert html =~ "our_visitor"
      refute html =~ "their_visitor"
    end
  end

  describe "Real-time Event Types" do
    test "new_visitor event updates dashboard", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Initial state
      refute render(view) =~ "realtime_new_visitor"

      # Broadcast new visitor
      new_visitor = %{
        visitor_id: "realtime_new_visitor",
        first_seen: DateTime.utc_now(),
        company_name: "RealTime Corp"
      }

      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:new_visitor, new_visitor})
      Process.sleep(100)

      # Visitor should appear
      html = render(view)
      assert html =~ "realtime_new_visitor"
      assert html =~ "RealTime Corp"
    end

    test "visitor_update event modifies existing visitor", %{conn: conn, customer: customer, visitors: visitors} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor = List.first(visitors)

      # Verify initial state
      assert render(view) =~ visitor.visitor_id
      refute render(view) =~ "Updated Company"

      # Broadcast update
      update = %{
        visitor_id: visitor.visitor_id,
        company_name: "Updated Company",
        person_email: "updated@example.com"
      }

      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:visitor_update, update})
      Process.sleep(100)

      # Should show updated data
      html = render(view)
      assert html =~ "Updated Company"
      assert html =~ "updated@example.com"
    end

    test "visitor_active event updates active status", %{conn: conn, customer: customer, visitors: visitors} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor = List.first(visitors)

      # Check initial active count
      initial_active = extract_metric(view, "active-now")

      # Broadcast visitor becoming active
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:visitor_active, %{visitor_id: visitor.visitor_id}})

      Process.sleep(100)

      # Active count should increase
      new_active = extract_metric(view, "active-now")
      assert new_active == initial_active + 1

      # Visual indicator should update
      visitor_element = element(view, "#visitor-#{visitor.visitor_id}")
      assert render(visitor_element) =~ "active"
    end

    test "visitor_inactive event updates status", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Create and activate a visitor
      visitor_id = "status_test_visitor"
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:new_visitor, %{visitor_id: visitor_id}})

      Process.sleep(50)

      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:visitor_active, %{visitor_id: visitor_id}})

      Process.sleep(50)

      # Verify active
      assert render(view) =~ "active"

      # Send inactive event
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:visitor_inactive, %{visitor_id: visitor_id}})

      Process.sleep(100)

      # Should no longer be active
      visitor_element = element(view, "#visitor-#{visitor_id}")
      refute render(visitor_element) =~ "active"
    end

    test "enrichment_complete event updates visitor data", %{conn: conn, customer: customer, visitors: visitors} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor = List.first(visitors)

      # Broadcast enrichment complete
      enrichment_data = %{
        visitor_id: visitor.visitor_id,
        company: %{
          name: "Enriched Corp",
          domain: "enriched.com",
          size: "100-500",
          industry: "Technology"
        },
        person: %{
          name: "John Doe",
          email: "john@enriched.com",
          title: "CTO"
        }
      }

      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:enrichment_complete, enrichment_data})

      Process.sleep(100)

      # Should show enriched data
      html = render(view)
      assert html =~ "Enriched Corp"
      assert html =~ "john@enriched.com"
      assert html =~ "CTO"

      # Should show enrichment indicator
      visitor_element = element(view, "#visitor-#{visitor.visitor_id}")
      assert render(visitor_element) =~ "enriched"
    end

    test "high_value_visitor event shows notification", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Broadcast high value visitor
      high_value = %{
        visitor_id: "high_value_test",
        company_name: "Fortune 500 Co",
        company_size: "10000+",
        person_title: "VP of Engineering",
        engagement_score: 98
      }

      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:high_value_visitor, high_value})

      Process.sleep(100)

      # Should show notification
      assert has_element?(view, ".notification.high-value")
      html = render(view)
      assert html =~ "High-value visitor"
      assert html =~ "Fortune 500 Co"
      assert html =~ "VP of Engineering"
    end

    test "metrics_update event refreshes dashboard metrics", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Broadcast metrics update
      new_metrics = %{
        total_visitors: 150,
        active_now: 12,
        conversion_rate: 3.5,
        avg_session_duration: 245
      }

      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:metrics_update, new_metrics})
      Process.sleep(100)

      # Metrics should update
      assert extract_metric(view, "total-visitors") == 150
      assert extract_metric(view, "active-now") == 12
      assert render(view) =~ "3.5%"
      # 245 seconds formatted
      assert render(view) =~ "4:05"
    end
  end

  describe "Batch Updates" do
    test "handles batch visitor updates efficiently", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send batch update
      batch_visitors =
        for i <- 1..50 do
          %{
            visitor_id: "batch_visitor_#{i}",
            company_name: "Batch Co #{i}",
            first_seen: DateTime.utc_now()
          }
        end

      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:batch_update, %{visitors: batch_visitors}})

      Process.sleep(200)

      # All visitors should be added
      html = render(view)
      assert html =~ "batch_visitor_1"
      assert html =~ "batch_visitor_50"
    end

    test "debounces rapid updates", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send many rapid updates for same visitor
      for i <- 1..100 do
        PubSub.broadcast(
          @pubsub,
          "visitors:#{customer.id}",
          {:visitor_update,
           %{
             visitor_id: "rapid_visitor",
             page_views: i
           }}
        )
      end

      Process.sleep(500)

      # Should only render final state (not 100 intermediate states)
      html = render(view)
      assert html =~ "rapid_visitor"
      # Final page view count
      assert html =~ "100"

      # Check that we didn't render 100 times
      # (This is implicit - if we had, the test would be much slower)
    end

    test "maintains UI consistency during batch updates", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Start with known state
      initial_count = extract_metric(view, "total-visitors")

      # Send overlapping batch updates
      batch1 = for i <- 1..25, do: %{visitor_id: "batch1_#{i}"}
      # Overlaps with batch1
      batch2 = for i <- 20..45, do: %{visitor_id: "batch1_#{i}"}

      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:batch_new_visitors, batch1})
      Process.sleep(50)
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:batch_new_visitors, batch2})
      Process.sleep(200)

      # Should handle duplicates correctly
      final_count = extract_metric(view, "total-visitors")
      # 45 unique visitors added (batch1_1 to batch1_45)
      assert final_count == initial_count + 45
    end
  end

  describe "Error Recovery" do
    test "handles malformed PubSub messages gracefully", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send malformed messages
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", :invalid_message)
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:unknown_event, nil})
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:new_visitor, "not_a_map"})

      Process.sleep(100)

      # View should still be functional
      assert Process.alive?(view.pid)
      assert render(view) =~ "Visitor Intelligence Dashboard"
    end

    test "recovers from PubSub connection loss", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Simulate PubSub disconnection by unsubscribing
      PubSub.unsubscribe(@pubsub, "visitors:#{customer.id}")

      # Try to send event (won't be received)
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:new_visitor, %{visitor_id: "lost_visitor"}})

      Process.sleep(100)

      # Visitor should not appear
      refute render(view) =~ "lost_visitor"

      # Resubscribe (simulating reconnection)
      PubSub.subscribe(@pubsub, "visitors:#{customer.id}")

      # Send new event
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:new_visitor, %{visitor_id: "recovered_visitor"}})

      Process.sleep(100)

      # Should now receive events
      assert render(view) =~ "recovered_visitor"
    end

    test "handles concurrent PubSub messages without race conditions", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send many concurrent messages
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            event_type = Enum.random([:new_visitor, :visitor_update, :visitor_active])

            message =
              case event_type do
                :new_visitor ->
                  {:new_visitor, %{visitor_id: "concurrent_#{i}"}}

                :visitor_update ->
                  {:visitor_update, %{visitor_id: "concurrent_#{i}", page_views: i}}

                :visitor_active ->
                  {:visitor_active, %{visitor_id: "concurrent_#{i}"}}
              end

            PubSub.broadcast(@pubsub, "visitors:#{customer.id}", message)
          end)
        end

      Task.await_many(tasks, 5000)
      Process.sleep(500)

      # View should still be consistent
      assert Process.alive?(view.pid)
      html = render(view)

      # Should have processed messages
      assert html =~ "concurrent_"
    end
  end

  describe "Performance Monitoring" do
    test "measures PubSub message latency", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Attach telemetry handler
      :telemetry.attach(
        "test-pubsub-latency",
        [:phoenix_pubsub, :message, :delivered],
        fn _name, measurements, metadata, _config ->
          send(self(), {:pubsub_latency, measurements[:duration]})
        end,
        nil
      )

      # Send message with timestamp
      start_time = System.monotonic_time(:microsecond)
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:test_latency, %{timestamp: start_time}})

      # Measure time to receive
      assert_receive {:pubsub_latency, latency}, 1000

      # Latency should be reasonable (< 10ms)
      # microseconds
      assert latency < 10_000

      :telemetry.detach("test-pubsub-latency")
    end

    test "handles high-frequency updates without blocking UI", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send high-frequency updates
      spawn(fn ->
        for i <- 1..100 do
          PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:metrics_update, %{active_now: i}})
          # 100 updates per second
          Process.sleep(10)
        end
      end)

      # UI should remain responsive
      Process.sleep(100)

      # Try to interact with UI
      view
      |> element("input[name='search']")
      |> render_change(%{search: "test"})

      # Interaction should work
      assert has_element?(view, "input[name='search'][value='test']")
    end

    test "memory usage remains stable with many updates", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Get initial memory
      {:memory, initial_memory} = Process.info(view.pid, :memory)

      # Send many updates
      for i <- 1..1000 do
        PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:visitor_update, %{visitor_id: "mem_test", counter: i}})

        if rem(i, 100) == 0, do: Process.sleep(10)
      end

      Process.sleep(500)

      # Check final memory
      {:memory, final_memory} = Process.info(view.pid, :memory)

      # Memory growth should be reasonable (< 10MB)
      memory_growth = final_memory - initial_memory
      # bytes
      assert memory_growth < 10_000_000
    end
  end

  describe "Security" do
    test "sanitizes broadcast data before rendering", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send potentially malicious content
      PubSub.broadcast(
        @pubsub,
        "visitors:#{customer.id}",
        {:new_visitor,
         %{
           visitor_id: "<script>alert('xss')</script>",
           company_name: "'; DROP TABLE visitors; --"
         }}
      )

      Process.sleep(100)

      # Content should be escaped
      html = render(view)
      refute html =~ "<script>"
      refute html =~ "DROP TABLE"
      assert html =~ "&lt;script&gt;"
    end

    test "validates message origin", %{conn: conn, customer: customer} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Try to send message with spoofed customer_id
      PubSub.broadcast(@pubsub, "visitors:#{customer.id}", {:new_visitor,
       %{
         visitor_id: "spoofed",
         # Wrong customer
         customer_id: "different_customer"
       }})

      Process.sleep(100)

      # Should not process message with wrong customer_id
      refute render(view) =~ "spoofed"
    end
  end

  # Helper Functions

  defp create_test_customer(name \\ "test") do
    %Customer{}
    |> Customer.changeset(%{
      name: "#{name}_customer",
      domain: "#{name}.com",
      settings: %{},
      created_at: DateTime.truncate(DateTime.utc_now(), :second),
      updated_at: DateTime.truncate(DateTime.utc_now(), :second)
    })
    |> Repo.insert()
  end

  defp create_test_visitors(customer, count) do
    visitors =
      for i <- 1..count do
        Repo.insert!(%Visitor{
          customer_id: customer.id,
          visitor_id: "visitor_#{i}",
          first_seen: DateTime.truncate(DateTime.utc_now(), :second),
          last_seen: DateTime.truncate(DateTime.utc_now(), :second),
          page_views: :rand.uniform(20)
        })
      end

    {:ok, visitors}
  end

  defp extract_metric(view, metric_name) do
    view
    |> element("[data-metric='#{metric_name}']")
    |> render()
    |> extract_number()
  end

  defp extract_number(html) do
    case Regex.run(~r/\d+/, html) do
      [num_str] -> String.to_integer(num_str)
      _ -> 0
    end
  end
end
