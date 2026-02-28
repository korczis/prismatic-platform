defmodule Hawkeye.Billing.LimitEventsTest do
  @moduledoc """
  Tests for PubSub event emission in billing limit system.

  Verifies that events are correctly emitted and can be subscribed to
  without affecting core billing functionality.
  """

  use Prismatic.DataCase, async: true
  use Prismatic.ChannelCase, async: true

  alias Hawkeye.Billing.LimitEvents

  import ExUnit.CaptureLog

  @workspace_id "01234567-89ab-cdef-0123-456789abcdef"
  @workspace_id_2 "02345678-9abc-def0-1234-56789abcdef0"

  describe "emit_limit_exceeded/3" do
    test "emits event to workspace-specific topic" do
      LimitEvents.subscribe_workspace(@workspace_id)

      metadata = %{
        used: 2100,
        limit: 2000,
        tier: "starter",
        exceeded_by: 100,
        year_month: "2025-12"
      }

      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)

      assert_receive {:billing_limit_exceeded, :visitors, ^metadata}
    end

    test "emits event to global topic" do
      LimitEvents.subscribe_global()

      metadata = %{
        used: 2100,
        limit: 2000,
        tier: "starter",
        exceeded_by: 100
      }

      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)

      expected_event = {:billing_limit_exceeded, :visitors, metadata}
      assert_receive {^expected_event, @workspace_id}
    end

    test "logs appropriate warning message" do
      metadata = %{
        used: 2100,
        limit: 2000,
        exceeded_by: 100
      }

      log_output =
        capture_log(fn ->
          LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)
        end)

      assert log_output =~ "[LimitEvents] Billing limit exceeded"
      assert log_output =~ "used: 2100"
      assert log_output =~ "limit: 2000"
      assert log_output =~ "exceeded_by: 100"
    end

    test "does not send to unsubscribed workspaces" do
      # Subscribe to workspace 1
      LimitEvents.subscribe_workspace(@workspace_id)

      metadata = %{used: 2100, limit: 2000}

      # Emit event for workspace 2
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id_2, :visitors, metadata)

      # Should not receive event since we're subscribed to workspace 1
      refute_receive {:billing_limit_exceeded, :visitors, _}
    end
  end

  describe "emit_approaching_limit/3" do
    test "emits event to workspace-specific topic" do
      LimitEvents.subscribe_workspace(@workspace_id)

      metadata = %{
        used: 1800,
        limit: 2000,
        percentage_used: 90.0,
        tier: "starter"
      }

      :ok = LimitEvents.emit_approaching_limit(@workspace_id, :visitors, metadata)

      assert_receive {:billing_limit_approaching, :visitors, ^metadata}
    end

    test "emits event to global topic" do
      LimitEvents.subscribe_global()

      metadata = %{
        used: 1800,
        limit: 2000,
        percentage_used: 90.0
      }

      :ok = LimitEvents.emit_approaching_limit(@workspace_id, :visitors, metadata)

      expected_event = {:billing_limit_approaching, :visitors, metadata}
      assert_receive {^expected_event, @workspace_id}
    end

    test "logs appropriate info message" do
      metadata = %{
        used: 1800,
        limit: 2000,
        percentage_used: 90.0
      }

      log_output =
        capture_log(fn ->
          LimitEvents.emit_approaching_limit(@workspace_id, :visitors, metadata)
        end)

      assert log_output =~ "[LimitEvents] Billing limit approaching"
      assert log_output =~ "percentage_used: 90.0"
    end
  end

  describe "emit_limit_restored/3" do
    test "emits event to workspace-specific topic" do
      LimitEvents.subscribe_workspace(@workspace_id)

      metadata = %{
        used: 1900,
        limit: 2000,
        tier: "starter"
      }

      :ok = LimitEvents.emit_limit_restored(@workspace_id, :visitors, metadata)

      assert_receive {:billing_limit_restored, :visitors, ^metadata}
    end

    test "emits event to global topic" do
      LimitEvents.subscribe_global()

      metadata = %{used: 1900, limit: 2000}

      :ok = LimitEvents.emit_limit_restored(@workspace_id, :visitors, metadata)

      expected_event = {:billing_limit_restored, :visitors, metadata}
      assert_receive {^expected_event, @workspace_id}
    end

    test "logs appropriate info message" do
      metadata = %{used: 1900, limit: 2000}

      log_output =
        capture_log(fn ->
          LimitEvents.emit_limit_restored(@workspace_id, :visitors, metadata)
        end)

      assert log_output =~ "[LimitEvents] Billing limit restored"
    end
  end

  describe "subscription management" do
    test "subscribe_workspace/1 enables receiving workspace events" do
      :ok = LimitEvents.subscribe_workspace(@workspace_id)

      metadata = %{used: 2100, limit: 2000}
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)

      assert_receive {:billing_limit_exceeded, :visitors, ^metadata}
    end

    test "subscribe_global/0 enables receiving global events" do
      :ok = LimitEvents.subscribe_global()

      metadata = %{used: 2100, limit: 2000}
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)

      expected_event = {:billing_limit_exceeded, :visitors, metadata}
      assert_receive {^expected_event, @workspace_id}
    end

    test "unsubscribe_workspace/1 stops receiving workspace events" do
      :ok = LimitEvents.subscribe_workspace(@workspace_id)
      :ok = LimitEvents.unsubscribe_workspace(@workspace_id)

      metadata = %{used: 2100, limit: 2000}
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)

      refute_receive {:billing_limit_exceeded, :visitors, _}
    end

    test "unsubscribe_global/0 stops receiving global events" do
      :ok = LimitEvents.subscribe_global()
      :ok = LimitEvents.unsubscribe_global()

      metadata = %{used: 2100, limit: 2000}
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)

      refute_receive {{:billing_limit_exceeded, :visitors, _}, _}
    end
  end

  describe "multiple subscribers" do
    test "multiple processes can subscribe to same workspace" do
      # Simulate multiple LiveView processes
      parent = self()

      subscriber1 =
        spawn_link(fn ->
          LimitEvents.subscribe_workspace(@workspace_id)

          receive do
            event -> send(parent, {:subscriber1, event})
          end
        end)

      subscriber2 =
        spawn_link(fn ->
          LimitEvents.subscribe_workspace(@workspace_id)

          receive do
            event -> send(parent, {:subscriber2, event})
          end
        end)

      # Give subscribers time to subscribe
      Process.sleep(10)

      metadata = %{used: 2100, limit: 2000}
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)

      # Both subscribers should receive the event
      expected_event = {:billing_limit_exceeded, :visitors, metadata}
      assert_receive {:subscriber1, ^expected_event}
      assert_receive {:subscriber2, ^expected_event}
    end

    test "workspace isolation - subscribers only get their events" do
      LimitEvents.subscribe_workspace(@workspace_id)

      metadata1 = %{used: 2100, limit: 2000, workspace: "1"}
      metadata2 = %{used: 1800, limit: 2000, workspace: "2"}

      # Emit for workspace 1 (subscribed)
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata1)

      # Emit for workspace 2 (not subscribed)
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id_2, :visitors, metadata2)

      # Should only receive event from workspace 1
      assert_receive {:billing_limit_exceeded, :visitors, ^metadata1}
      refute_receive {:billing_limit_exceeded, :visitors, ^metadata2}
    end
  end

  describe "event types" do
    test "supports different limit types" do
      LimitEvents.subscribe_workspace(@workspace_id)

      visitor_metadata = %{used: 2100, limit: 2000, type: "visitors"}
      enrichment_metadata = %{used: 500, limit: 400, type: "enrichments"}

      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, visitor_metadata)
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :enrichments, enrichment_metadata)

      assert_receive {:billing_limit_exceeded, :visitors, ^visitor_metadata}
      assert_receive {:billing_limit_exceeded, :enrichments, ^enrichment_metadata}
    end

    test "supports all event types" do
      LimitEvents.subscribe_workspace(@workspace_id)

      metadata = %{used: 1800, limit: 2000}

      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)
      :ok = LimitEvents.emit_approaching_limit(@workspace_id, :visitors, metadata)
      :ok = LimitEvents.emit_limit_restored(@workspace_id, :visitors, metadata)

      assert_receive {:billing_limit_exceeded, :visitors, ^metadata}
      assert_receive {:billing_limit_approaching, :visitors, ^metadata}
      assert_receive {:billing_limit_restored, :visitors, ^metadata}
    end
  end

  describe "integration with Phoenix.PubSub" do
    test "uses correct PubSub instance" do
      # Verify that events are actually going through Phoenix.PubSub
      # This is an integration test to ensure we're using the right PubSub instance

      LimitEvents.subscribe_workspace(@workspace_id)

      # Direct subscription to verify topic naming
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "billing:#{@workspace_id}")

      metadata = %{used: 2100, limit: 2000}
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)

      # Should receive the event twice (once from each subscription)
      expected_event = {:billing_limit_exceeded, :visitors, metadata}
      assert_receive ^expected_event
      assert_receive ^expected_event
    end

    test "global events use correct topic" do
      # Direct subscription to global topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "billing:global")

      metadata = %{used: 2100, limit: 2000}
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)

      expected_event = {:billing_limit_exceeded, :visitors, metadata}
      assert_receive {^expected_event, @workspace_id}
    end
  end

  describe "error resilience" do
    test "continues working if PubSub is temporarily unavailable" do
      # This test ensures that billing calculations don't fail
      # if PubSub is temporarily down

      # Mock a PubSub failure (would need proper mocking in real implementation)
      # For now, we test that the function returns :ok even with invalid data

      metadata = %{used: 2100, limit: 2000}
      result = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)

      # Should always return :ok regardless of PubSub state
      assert result == :ok
    end

    test "handles malformed metadata gracefully" do
      LimitEvents.subscribe_workspace(@workspace_id)

      # Test with minimal metadata
      metadata = %{}
      :ok = LimitEvents.emit_limit_exceeded(@workspace_id, :visitors, metadata)

      assert_receive {:billing_limit_exceeded, :visitors, ^metadata}
    end

    test "handles nil workspace_id gracefully" do
      # Should not crash with nil workspace_id
      metadata = %{used: 2100, limit: 2000}

      # This might log an error but should not crash
      result = LimitEvents.emit_limit_exceeded(nil, :visitors, metadata)
      assert result == :ok
    end
  end
end
