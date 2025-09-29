defmodule PrismaticWeb.CrossDomainPubSubTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.CrossDomainPubSub

  setup do
    # CrossDomainPubSub is already started by the application, no need to start again
    :ok
  end

  describe "priority handling" do
    test "handles events without priority key" do
      event_without_priority = %{
        type: :test_event,
        data: "test data"
      }

      # This should not crash - previously would fail with "key :priority not found"
      assert :ok = CrossDomainPubSub.broadcast_intelligence(event_without_priority)
    end

    test "handles events with priority key" do
      event_with_priority = %{
        type: :test_event,
        priority: :high,
        data: "test data"
      }

      assert :ok = CrossDomainPubSub.broadcast_intelligence(event_with_priority)
    end

    test "subscription filtering works with missing priority" do
      CrossDomainPubSub.subscribe_domains([:osint], priority: :high)

      # Event without priority (defaults to :normal) should be filtered out
      event_normal = %{type: :test_event, data: "normal"}
      CrossDomainPubSub.broadcast_intelligence(event_normal)

      refute_receive {:cross_domain_event, :osint, _}

      # Event with high priority should be received
      event_high = %{type: :test_event, priority: :high, data: "high"}
      CrossDomainPubSub.broadcast_intelligence(event_high)

      assert_receive {:cross_domain_event, :osint, received_event}
      assert received_event.priority == :high
    end
  end

  describe "telemetry" do
    test "emits telemetry events safely" do
      # This should not crash even with missing priority
      event = %{type: :test_event, data: "test"}

      assert :ok = CrossDomainPubSub.broadcast_intelligence(event)

      # Verify telemetry was called (we can't easily test the actual emission in unit tests)
      # but the fact that it didn't crash means the fix worked
    end
  end

  describe "metrics" do
    test "get_metrics returns expected structure" do
      assert {:ok, metrics} = CrossDomainPubSub.get_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :active_subscribers)
      assert Map.has_key?(metrics, :event_history_size)
      assert Map.has_key?(metrics, :correlation_cache_size)
    end
  end

  describe "correlations" do
    test "analyze_correlations works with various domains" do
      assert {:ok, correlations} = CrossDomainPubSub.analyze_correlations([:osint], 300)
      assert is_list(correlations)

      assert {:ok, correlations} = CrossDomainPubSub.analyze_correlations(:all, 300)
      assert is_list(correlations)
    end
  end

  describe "event enhancement" do
    test "events get properly enhanced with metadata" do
      CrossDomainPubSub.subscribe_domains([:osint])

      event = %{type: :test_event, data: "test"}
      CrossDomainPubSub.broadcast_intelligence(event)

      assert_receive {:cross_domain_event, :osint, enhanced_event}

      # Check that the event was properly enhanced
      assert Map.has_key?(enhanced_event, :domain)
      assert Map.has_key?(enhanced_event, :correlation_id)
      assert Map.has_key?(enhanced_event, :priority)
      assert Map.has_key?(enhanced_event, :timestamp)
      assert Map.has_key?(enhanced_event, :broadcast_id)

      assert enhanced_event.domain == :osint
      assert enhanced_event.priority in [:normal, :high, :critical]
    end
  end
end
