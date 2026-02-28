defmodule PrismaticApi.ExtraMile2.RealtimeTest do
  @moduledoc """
  Tests for Extra Mile 2 Real-Time WebSocket API features.

  Tests subscription management and event broadcasting.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Realtime.SubscriptionManager

  describe "SubscriptionManager.pattern_matches?/2" do
    test "exact match" do
      assert SubscriptionManager.pattern_matches?("api:storage", "api:storage")
      assert SubscriptionManager.pattern_matches?("api:storage:get", "api:storage:get")
    end

    test "wildcard at end matches all" do
      assert SubscriptionManager.pattern_matches?("api:*", "api:storage")
      assert SubscriptionManager.pattern_matches?("api:*", "api:perimeter")
    end

    test "wildcard matches single segment" do
      assert SubscriptionManager.pattern_matches?("api:*:get", "api:storage:get")
      assert SubscriptionManager.pattern_matches?("api:*:*", "api:storage:get")
    end

    test "no match for different segments" do
      refute SubscriptionManager.pattern_matches?("api:storage", "api:perimeter")
      refute SubscriptionManager.pattern_matches?("api:storage:get", "api:storage:list")
    end

    test "partial pattern does not match longer topic" do
      refute SubscriptionManager.pattern_matches?("api:storage", "api:storage:get")
    end
  end
end
