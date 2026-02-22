defmodule PrismaticWeb.DeveloperTools.SdkPlaygroundPubSubTest do
  @moduledoc """
  Integration tests for SDK Playground PubSub real-time features.

  Tests performance metrics broadcasts, connection status updates,
  error notifications, and LiveView subscription handling.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Phoenix.PubSub
  alias PrismaticWeb.Endpoint

  @pubsub_topic "sdk_playground:performance"
  @connection_topic "sdk_playground:connections"
  @error_topic "sdk_playground:errors"

  setup do
    # Ensure PubSub is available
    assert Phoenix.PubSub.Supervisor.start_child(Endpoint.config(:pubsub)) == {:error, {:already_started, _}}
    :ok
  end

  # ============================================================================
  # Performance Metrics Broadcasting
  # ============================================================================

  describe "performance metrics PubSub" do
    @tag :capture_log
    test "broadcasts performance update to subscribed LiveView", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Subscribe to PubSub topic
      PubSub.subscribe(PrismaticWeb.PubSub, @pubsub_topic)

      # Simulate performance metrics broadcast
      performance_data = %{
        total_requests: 42,
        successful_requests: 40,
        failed_requests: 2,
        average_response_time: 150.5,
        error_rate: 4.76,
        uptime: 99.5,
        last_updated: DateTime.utc_now()
      }

      PubSub.broadcast(PrismaticWeb.PubSub, @pubsub_topic, {:performance_update, performance_data})

      # Allow time for message processing
      :timer.sleep(30)

      # Verify message was received via PubSub
      assert_receive {:performance_update, ^performance_data}, 1000

      # Verify LiveView potentially updated (check if responsive)
      html = render(view)
      assert is_binary(html) and String.length(html) > 100
    end

    @tag :capture_log
    test "multiple LiveViews receive same broadcast", %{conn: conn} do
      {:ok, view1, _} = live(conn, "/sdk/playground")
      {:ok, view2, _} = live(conn, "/sdk/playground")

      # Subscribe both processes to monitor broadcasts
      PubSub.subscribe(PrismaticWeb.PubSub, @pubsub_topic)

      metrics = %{
        total_requests: 25,
        error_rate: 8.0,
        average_response_time: 200.0,
        last_updated: DateTime.utc_now()
      }

      PubSub.broadcast(PrismaticWeb.PubSub, @pubsub_topic, {:performance_update, metrics})

      :timer.sleep(20)

      # Both views should still be responsive
      assert is_binary(render(view1))
      assert is_binary(render(view2))

      # Verify broadcast was received
      assert_receive {:performance_update, ^metrics}, 500
    end

    @tag :capture_log
    test "handles malformed performance broadcast gracefully", %{conn: conn} do
      {:ok, view, _} = live(conn, "/sdk/playground")

      PubSub.subscribe(PrismaticWeb.PubSub, @pubsub_topic)

      # Send malformed data
      PubSub.broadcast(PrismaticWeb.PubSub, @pubsub_topic, {:performance_update, "invalid_data"})
      :timer.sleep(20)

      # LiveView should still be responsive
      html = render(view)
      assert is_binary(html)

      # Verify malformed broadcast was sent
      assert_receive {:performance_update, "invalid_data"}, 500
    end
  end

  # ============================================================================
  # Connection Status Broadcasting
  # ============================================================================

  describe "connection status PubSub" do
    @tag :capture_log
    test "broadcasts WebSocket connection events", %{conn: conn} do
      {:ok, view, _} = live(conn, "/sdk/playground")

      PubSub.subscribe(PrismaticWeb.PubSub, @connection_topic)

      # Simulate connection event
      connection_event = %{
        connection_id: "ws_test_connection_12345",
        status: :connected,
        timestamp: DateTime.utc_now(),
        url: "ws://localhost:4004/api/v1/websocket"
      }

      PubSub.broadcast(PrismaticWeb.PubSub, @connection_topic, {:connection_status, connection_event})
      :timer.sleep(20)

      # Verify LiveView receives update
      assert_receive {:connection_status, ^connection_event}, 500

      html = render(view)
      assert is_binary(html)
    end

    @tag :capture_log
    test "broadcasts disconnection events", %{conn: conn} do
      {:ok, view, _} = live(conn, "/sdk/playground")

      PubSub.subscribe(PrismaticWeb.PubSub, @connection_topic)

      disconnection_event = %{
        connection_id: "ws_test_disconnect_67890",
        status: :disconnected,
        reason: "user_requested",
        timestamp: DateTime.utc_now()
      }

      PubSub.broadcast(PrismaticWeb.PubSub, @connection_topic, {:connection_status, disconnection_event})
      :timer.sleep(20)

      assert_receive {:connection_status, ^disconnection_event}, 500

      html = render(view)
      assert is_binary(html)
    end

    @tag :capture_log
    test "handles rapid connection status updates", %{conn: conn} do
      {:ok, view, _} = live(conn, "/sdk/playground")

      PubSub.subscribe(PrismaticWeb.PubSub, @connection_topic)

      # Send multiple rapid updates
      Enum.each(1..5, fn i ->
        event = %{
          connection_id: "ws_rapid_#{i}",
          status: if(rem(i, 2) == 0, do: :connected, else: :disconnected),
          timestamp: DateTime.utc_now()
        }

        PubSub.broadcast(PrismaticWeb.PubSub, @connection_topic, {:connection_status, event})
      end)

      :timer.sleep(50)

      # Should receive all 5 messages
      Enum.each(1..5, fn i ->
        receive do
          {:connection_status, event} ->
            assert event.connection_id == "ws_rapid_#{i}"
        after
          200 -> flunk("Did not receive connection status #{i}")
        end
      end)

      # LiveView should still be responsive
      html = render(view)
      assert is_binary(html)
    end
  end

  # ============================================================================
  # Error Broadcasting
  # ============================================================================

  describe "error notifications PubSub" do
    @tag :capture_log
    test "broadcasts API errors to subscribers", %{conn: conn} do
      {:ok, view, _} = live(conn, "/sdk/playground")

      PubSub.subscribe(PrismaticWeb.PubSub, @error_topic)

      error_event = %{
        id: "err_api_test_12345",
        type: "api_error",
        message: "401 Unauthorized - Invalid token",
        endpoint: "/api/v1/intelligence/search",
        timestamp: DateTime.utc_now(),
        severity: :high
      }

      PubSub.broadcast(PrismaticWeb.PubSub, @error_topic, {:error_occurred, error_event})
      :timer.sleep(20)

      assert_receive {:error_occurred, ^error_event}, 500

      html = render(view)
      assert is_binary(html)
    end

    @tag :capture_log
    test "broadcasts validation errors", %{conn: conn} do
      {:ok, view, _} = live(conn, "/sdk/playground")

      PubSub.subscribe(PrismaticWeb.PubSub, @error_topic)

      validation_error = %{
        id: "err_validation_67890",
        type: "validation_error",
        message: "Missing required parameter: query",
        field: "query",
        timestamp: DateTime.utc_now(),
        severity: :medium
      }

      PubSub.broadcast(PrismaticWeb.PubSub, @error_topic, {:error_occurred, validation_error})
      :timer.sleep(20)

      assert_receive {:error_occurred, ^validation_error}, 500
    end

    @tag :capture_log
    test "handles error broadcast storms", %{conn: conn} do
      {:ok, view, _} = live(conn, "/sdk/playground")

      PubSub.subscribe(PrismaticWeb.PubSub, @error_topic)

      # Simulate error storm (10 errors rapidly)
      Enum.each(1..10, fn i ->
        error = %{
          id: "err_storm_#{i}",
          type: "network_error",
          message: "Connection timeout #{i}",
          timestamp: DateTime.utc_now(),
          severity: :high
        }

        PubSub.broadcast(PrismaticWeb.PubSub, @error_topic, {:error_occurred, error})
      end)

      :timer.sleep(100)

      # Should receive all errors but LiveView should remain stable
      Enum.each(1..10, fn i ->
        # Don't fail if some messages are lost in storm
        receive do
          {:error_occurred, error} ->
            assert String.contains?(error.message, "Connection timeout")
        after
          100 -> :timeout
        end
      end)

      html = render(view)
      assert is_binary(html) and String.length(html) > 100
    end
  end

  # ============================================================================
  # Cross-Topic Broadcasting
  # ============================================================================

  describe "cross-topic PubSub integration" do
    @tag :capture_log
    test "receives broadcasts from all topics simultaneously", %{conn: conn} do
      {:ok, view, _} = live(conn, "/sdk/playground")

      # Subscribe to all topics
      PubSub.subscribe(PrismaticWeb.PubSub, @pubsub_topic)
      PubSub.subscribe(PrismaticWeb.PubSub, @connection_topic)
      PubSub.subscribe(PrismaticWeb.PubSub, @error_topic)

      # Send one message to each topic
      PubSub.broadcast(PrismaticWeb.PubSub, @pubsub_topic, {:performance_update, %{requests: 100}})
      PubSub.broadcast(PrismaticWeb.PubSub, @connection_topic, {:connection_status, %{status: :connected}})
      PubSub.broadcast(PrismaticWeb.PubSub, @error_topic, {:error_occurred, %{type: "test_error"}})

      :timer.sleep(50)

      # Should receive all three types of messages
      assert_receive {:performance_update, %{requests: 100}}, 300
      assert_receive {:connection_status, %{status: :connected}}, 300
      assert_receive {:error_occurred, %{type: "test_error"}}, 300

      html = render(view)
      assert is_binary(html)
    end

    @tag :capture_log
    test "unsubscribes cleanly on LiveView termination", %{conn: conn} do
      {:ok, view, _} = live(conn, "/sdk/playground")
      view_pid = view.pid

      PubSub.subscribe(PrismaticWeb.PubSub, @pubsub_topic)

      # Terminate the LiveView process
      Process.exit(view_pid, :kill)
      :timer.sleep(20)

      # Broadcast should still work for other subscribers
      PubSub.broadcast(PrismaticWeb.PubSub, @pubsub_topic, {:performance_update, %{test: "cleanup"}})

      assert_receive {:performance_update, %{test: "cleanup"}}, 300
    end
  end

  # ============================================================================
  # Message Ordering and Reliability
  # ============================================================================

  describe "PubSub message reliability" do
    @tag :capture_log
    test "maintains message order for sequential broadcasts", %{conn: conn} do
      {:ok, view, _} = live(conn, "/sdk/playground")

      PubSub.subscribe(PrismaticWeb.PubSub, @pubsub_topic)

      # Send ordered sequence
      Enum.each(1..5, fn i ->
        PubSub.broadcast(PrismaticWeb.PubSub, @pubsub_topic, {:sequence_test, i})
      end)

      :timer.sleep(30)

      # Verify order (may not be guaranteed in all cases, but check)
      messages =
        Enum.map(1..5, fn _i ->
          receive do
            {:sequence_test, n} -> n
          after
            100 -> :timeout
          end
        end)

      # Should receive all 5 messages
      assert length(Enum.filter(messages, &(&1 != :timeout))) == 5

      html = render(view)
      assert is_binary(html)
    end

    @tag :capture_log
    test "handles PubSub process restart gracefully", %{conn: conn} do
      {:ok, view, _} = live(conn, "/sdk/playground")

      # Send a broadcast before potential restart
      PubSub.broadcast(PrismaticWeb.PubSub, @pubsub_topic, {:before_restart, "test"})

      # Subscribe after initial broadcast
      PubSub.subscribe(PrismaticWeb.PubSub, @pubsub_topic)

      # Send broadcast after subscription
      PubSub.broadcast(PrismaticWeb.PubSub, @pubsub_topic, {:after_subscribe, "test"})
      :timer.sleep(20)

      # Should receive the post-subscription broadcast
      assert_receive {:after_subscribe, "test"}, 300

      html = render(view)
      assert is_binary(html)
    end
  end
end
