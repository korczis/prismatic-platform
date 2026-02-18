defmodule PrismaticHydra.Schedule.PolicyTest do
  use ExUnit.Case, async: true

  alias PrismaticHydra.Schedule.Policy

  describe "for_category/1" do
    test "returns policy for czech category" do
      policy = Policy.for_category(:czech)
      assert %Policy{} = policy
      assert policy.category == :czech
      assert policy.poll_interval_seconds == 21_600
      assert policy.max_concurrent == 5
      assert policy.rate_limit_rpm == 60
      assert policy.priority == 2
    end

    test "returns policy for global category" do
      policy = Policy.for_category(:global)
      assert policy.category == :global
      assert policy.poll_interval_seconds == 86_400
      assert policy.max_concurrent == 10
      assert policy.priority == 5
    end

    test "returns policy for sanctions category" do
      policy = Policy.for_category(:sanctions)
      assert policy.category == :sanctions
      assert policy.priority == 1
      assert policy.max_retries == 5
      assert policy.backoff_base_ms == 5_000
    end

    test "returns policy for eu category" do
      policy = Policy.for_category(:eu)
      assert policy.category == :eu
      assert policy.priority == 3
    end

    test "returns policy for uk category" do
      policy = Policy.for_category(:uk)
      assert policy.category == :uk
      assert policy.priority == 4
    end

    test "returns policy for us category" do
      policy = Policy.for_category(:us)
      assert policy.category == :us
      assert policy.priority == 4
    end

    test "returns policy for universal category" do
      policy = Policy.for_category(:universal)
      assert policy.category == :universal
      assert policy.poll_interval_seconds == 3_600
      assert policy.retry_strategy == :linear
    end

    test "returns default policy for unknown category" do
      policy = Policy.for_category(:unknown)
      assert %Policy{} = policy
      assert policy.category == :unknown
      assert policy.poll_interval_seconds == 86_400
      assert policy.priority == 5
    end
  end

  describe "all_policies/0" do
    test "returns map of all policies" do
      policies = Policy.all_policies()
      assert is_map(policies)
      assert map_size(policies) == 7
    end

    test "contains all expected categories" do
      policies = Policy.all_policies()
      assert Map.has_key?(policies, :czech)
      assert Map.has_key?(policies, :global)
      assert Map.has_key?(policies, :sanctions)
      assert Map.has_key?(policies, :eu)
      assert Map.has_key?(policies, :uk)
      assert Map.has_key?(policies, :us)
      assert Map.has_key?(policies, :universal)
    end
  end

  describe "configured_categories/0" do
    test "returns list of configured categories" do
      categories = Policy.configured_categories()
      assert is_list(categories)
      assert :czech in categories
      assert :global in categories
      assert :sanctions in categories
    end
  end

  describe "data_stale?/2" do
    test "returns false for recent data" do
      policy = Policy.for_category(:czech)
      recent = DateTime.utc_now()
      refute Policy.data_stale?(policy, recent)
    end

    test "returns true for old data" do
      policy = Policy.for_category(:czech)
      old = DateTime.add(DateTime.utc_now(), -100_000, :second)
      assert Policy.data_stale?(policy, old)
    end

    test "returns true for nil last_seen" do
      policy = Policy.for_category(:czech)
      assert Policy.data_stale?(policy, nil)
    end
  end

  describe "should_poll?/2" do
    test "returns true for nil last_polled" do
      policy = Policy.for_category(:czech)
      assert Policy.should_poll?(policy, nil)
    end

    test "returns false for recently polled" do
      policy = Policy.for_category(:czech)
      recent = DateTime.utc_now()
      refute Policy.should_poll?(policy, recent)
    end

    test "returns true when interval exceeded" do
      policy = Policy.for_category(:universal)
      # Universal has 1-hour poll interval
      old = DateTime.add(DateTime.utc_now(), -7_200, :second)
      assert Policy.should_poll?(policy, old)
    end
  end

  describe "compute_backoff/2" do
    test "exponential backoff doubles each attempt" do
      policy = %Policy{category: :test, retry_strategy: :exponential, backoff_base_ms: 1_000}
      assert Policy.compute_backoff(policy, 0) == 1_000
      assert Policy.compute_backoff(policy, 1) == 2_000
      assert Policy.compute_backoff(policy, 2) == 4_000
      assert Policy.compute_backoff(policy, 3) == 8_000
    end

    test "linear backoff increments linearly" do
      policy = %Policy{category: :test, retry_strategy: :linear, backoff_base_ms: 500}
      assert Policy.compute_backoff(policy, 0) == 500
      assert Policy.compute_backoff(policy, 1) == 1_000
      assert Policy.compute_backoff(policy, 2) == 1_500
    end

    test "no backoff returns 0" do
      policy = %Policy{category: :test, retry_strategy: :none, backoff_base_ms: 1_000}
      assert Policy.compute_backoff(policy, 0) == 0
      assert Policy.compute_backoff(policy, 5) == 0
    end
  end

  describe "should_retry?/2" do
    test "returns true when under max retries" do
      policy = %Policy{category: :test, max_retries: 3, retry_strategy: :exponential}
      assert Policy.should_retry?(policy, 0)
      assert Policy.should_retry?(policy, 1)
      assert Policy.should_retry?(policy, 2)
    end

    test "returns false when at or over max retries" do
      policy = %Policy{category: :test, max_retries: 3, retry_strategy: :exponential}
      refute Policy.should_retry?(policy, 3)
      refute Policy.should_retry?(policy, 4)
    end

    test "returns false for no-retry strategy" do
      policy = %Policy{category: :test, max_retries: 3, retry_strategy: :none}
      refute Policy.should_retry?(policy, 0)
    end
  end

  describe "to_map/1" do
    test "converts policy to serializable map" do
      policy = Policy.for_category(:czech)
      map = Policy.to_map(policy)

      assert map.category == "czech"
      assert is_integer(map.poll_interval_seconds)
      assert is_integer(map.max_concurrent)
      assert is_integer(map.rate_limit_rpm)
      assert is_integer(map.priority)
      assert is_binary(map.retry_strategy)
    end
  end
end
