defmodule PrismaticApi.Realtime.SubscriptionManagerTest do
  @moduledoc """
  Tests for SubscriptionManager WebSocket subscription handling.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Realtime.SubscriptionManager

  setup do
    case GenServer.whereis(SubscriptionManager) do
      nil -> start_supervised!(SubscriptionManager)
      _pid -> :ok
    end

    :ok
  end

  describe "subscribe/3" do
    test "subscribes a process to a pattern" do
      assert :ok = SubscriptionManager.subscribe(self(), "api:storage")
    end
  end

  describe "unsubscribe/2" do
    test "unsubscribes a process from a pattern" do
      SubscriptionManager.subscribe(self(), "api:storage")
      assert :ok = SubscriptionManager.unsubscribe(self(), "api:storage")
    end
  end

  describe "pattern_matches?/2" do
    test "exact match returns true" do
      assert SubscriptionManager.pattern_matches?("api:storage", "api:storage")
    end

    test "wildcard matches any segment" do
      assert SubscriptionManager.pattern_matches?("api:*", "api:storage")
    end

    test "wildcard at end matches remaining" do
      assert SubscriptionManager.pattern_matches?("api:storage:*", "api:storage:get")
    end

    test "non-matching patterns return false" do
      refute SubscriptionManager.pattern_matches?("api:storage", "api:auth")
    end
  end

  describe "subscription_count/0" do
    test "returns count of subscriptions" do
      count = SubscriptionManager.subscription_count()
      assert is_integer(count)
    end
  end

  describe "analytics/0" do
    test "returns analytics map" do
      analytics = SubscriptionManager.analytics()
      assert is_map(analytics)
      assert Map.has_key?(analytics, :total_subscriptions)
    end
  end
end
