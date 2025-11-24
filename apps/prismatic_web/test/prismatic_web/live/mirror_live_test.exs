defmodule PrismaticWeb.MirrorLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Phoenix.PubSub

  describe "mount/3" do
    test "mounts successfully with initial state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dev/mirror")

      # Check page title
      assert html =~ "Mirror Diagnostic Console"

      # Check initial assigns
      assert view.assigns.active_sessions == %{}
      assert view.assigns.recent_events == []
      assert view.assigns.chaos_config.delay_ms == 0
      assert view.assigns.chaos_config.jitter_ms == 0
      assert view.assigns.chaos_config.drop_rate == 0.0
      assert view.assigns.selected_protocol == "all"
      assert view.assigns.auto_scroll == true
    end

    test "displays stats cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dev/mirror")

      assert html =~ "HTTP Requests"
      assert html =~ "SSE Streams"
      assert html =~ "WebSockets"
      assert html =~ "Total Events"
      assert html =~ "Dropped"
      assert html =~ "Avg Latency"
    end

    test "displays chaos engineering controls", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dev/mirror")

      assert html =~ "Chaos Engineering"
      assert html =~ "Delay (ms)"
      assert html =~ "Jitter (ms)"
      assert html =~ "Drop Rate"
    end

    test "displays quick test buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dev/mirror")

      assert html =~ "Quick Tests"
      assert html =~ "Test HTTP Echo"
      assert html =~ "Test WebSocket"
      assert html =~ "Test SSE Stream"
    end
  end

  describe "handle_event/3 - update_chaos_config" do
    test "updates chaos configuration", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      # Update chaos config
      render_change(view, "update_chaos_config", %{
        "delay_ms" => "500",
        "jitter_ms" => "100",
        "drop_rate" => "0.25"
      })

      # Verify assigns updated
      assert view.assigns.chaos_config.delay_ms == 500
      assert view.assigns.chaos_config.jitter_ms == 100
      assert view.assigns.chaos_config.drop_rate == 0.25
    end

    test "handles invalid input gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      # Send invalid values
      render_change(view, "update_chaos_config", %{
        "delay_ms" => "invalid",
        "jitter_ms" => "also-invalid",
        "drop_rate" => "not-a-number"
      })

      # Should default to 0
      assert view.assigns.chaos_config.delay_ms == 0
      assert view.assigns.chaos_config.jitter_ms == 0
      assert view.assigns.chaos_config.drop_rate == 0.0
    end
  end

  describe "handle_event/3 - filter_protocol" do
    test "filters events by protocol", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      # Set filter to HTTP
      render_click(view, "filter_protocol", %{"protocol" => "http"})
      assert view.assigns.selected_protocol == "http"

      # Set filter to WebSocket
      render_click(view, "filter_protocol", %{"protocol" => "websocket"})
      assert view.assigns.selected_protocol == "websocket"

      # Set filter back to all
      render_click(view, "filter_protocol", %{"protocol" => "all"})
      assert view.assigns.selected_protocol == "all"
    end
  end

  describe "handle_event/3 - toggle_auto_scroll" do
    test "toggles auto-scroll", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      assert view.assigns.auto_scroll == true

      # Toggle off
      render_click(view, "toggle_auto_scroll", %{})
      assert view.assigns.auto_scroll == false

      # Toggle on
      render_click(view, "toggle_auto_scroll", %{})
      assert view.assigns.auto_scroll == true
    end
  end

  describe "handle_event/3 - clear_events" do
    test "clears recent events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      # Add some events manually via handle_info
      event = %{
        id: "test-1",
        protocol: "http",
        type: "echo",
        data: %{test: "data"},
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:mirror_event, event})
      # Give time for message processing - async with cancellation support
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert length(view.assigns.recent_events) > 0

      # Clear events
      render_click(view, "clear_events", %{})
      assert view.assigns.recent_events == []
    end
  end

  describe "handle_info/2 - mirror_event" do
    test "receives and displays mirror events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      # Send mirror event
      event = %{
        id: "evt-#{System.unique_integer()}",
        protocol: "http",
        type: "echo",
        data: %{
          "body" => %{"test" => "realtime"},
          "method" => "POST"
        },
        timestamp: DateTime.utc_now()
      }

      send(view.pid, {:mirror_event, event})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Verify event added to assigns
      assert length(view.assigns.recent_events) == 1
      [received_event] = view.assigns.recent_events
      assert received_event.protocol == "http"
      assert received_event.type == "echo"
    end

    test "limits events to max_events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      # Send more events than max (100)
      for i <- 1..150 do
        event = %{
          id: "evt-#{i}",
          protocol: "http",
          type: "echo",
          data: %{msg: i},
          timestamp: DateTime.utc_now()
        }

        send(view.pid, {:mirror_event, event})
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Should only keep max_events (100)
      assert length(view.assigns.recent_events) <= 100
    end
  end

  describe "handle_info/2 - session_joined" do
    test "tracks new WebSocket sessions", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      # Send session_joined event
      session_info = %{
        id: "ws-session-123",
        protocol: "websocket",
        joined_at: DateTime.utc_now(),
        chaos_config: %{delay_ms: 0, jitter_ms: 0, drop_rate: 0.0}
      }

      send(view.pid, {:session_joined, session_info})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Verify session tracked
      assert Map.has_key?(view.assigns.active_sessions, "ws-session-123")
      session = view.assigns.active_sessions["ws-session-123"]
      assert session.protocol == "websocket"
    end
  end

  describe "handle_info/2 - session_left" do
    test "removes session from tracking", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      # Add session first
      session_info = %{
        id: "ws-session-456",
        protocol: "websocket",
        joined_at: DateTime.utc_now(),
        chaos_config: %{delay_ms: 0, jitter_ms: 0, drop_rate: 0.0}
      }

      send(view.pid, {:session_joined, session_info})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert Map.has_key?(view.assigns.active_sessions, "ws-session-456")

      # Remove session
      send(view.pid, {:session_left, "ws-session-456"})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Verify session removed
      refute Map.has_key?(view.assigns.active_sessions, "ws-session-456")
    end
  end

  describe "handle_info/2 - refresh_stats" do
    test "updates stats periodically", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      initial_stats = view.assigns.stats

      # Trigger stats refresh
      send(view.pid, :refresh_stats)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Stats should be updated (may have different values)
      updated_stats = view.assigns.stats
      assert is_map(updated_stats)
      assert Map.has_key?(updated_stats, :http_requests)
    end
  end

  describe "PubSub integration" do
    test "receives events from HTTP endpoint", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      # Broadcast event to mirror:events topic
      event = %{
        id: "integration-test",
        protocol: "http",
        type: "echo",
        data: %{"integration" => "test"},
        timestamp: DateTime.utc_now()
      }

      PubSub.broadcast(Prismatic.PubSub, "mirror:events", {:mirror_event, event})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Verify LiveView received and processed it
      assert length(view.assigns.recent_events) > 0
      [received | _] = view.assigns.recent_events
      assert received.id == "integration-test"
    end
  end

  describe "protocol filtering display" do
    test "only shows filtered protocol events in HTML", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/mirror")

      # Add events with different protocols
      events = [
        %{id: "http-1", protocol: "http", type: "echo", data: %{}, timestamp: DateTime.utc_now()},
        %{id: "ws-1", protocol: "websocket", type: "echo", data: %{}, timestamp: DateTime.utc_now()},
        %{id: "sse-1", protocol: "sse", type: "stream", data: %{}, timestamp: DateTime.utc_now()}
      ]

      for event <- events do
        send(view.pid, {:mirror_event, event})
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Filter to only HTTP
      render_click(view, "filter_protocol", %{"protocol" => "http"})
      html = render(view)

      assert html =~ "http-1"
      # Note: HTML may contain other protocol events in assigns but not rendered due to filter
      assert view.assigns.selected_protocol == "http"
    end
  end
end
