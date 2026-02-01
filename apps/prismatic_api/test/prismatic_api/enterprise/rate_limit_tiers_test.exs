defmodule PrismaticApi.Enterprise.RateLimitTiersTest do
  @moduledoc """
  Comprehensive tests for RateLimitTiers.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Enterprise.RateLimitTiers

  setup do
    case GenServer.whereis(RateLimitTiers) do
      nil -> start_supervised!(RateLimitTiers)
      _pid -> :ok
    end

    :ok
  end

  describe "get_tier/1" do
    test "returns free tier configuration" do
      tier = RateLimitTiers.get_tier(:free)
      assert tier.name == :free
      assert tier.requests_per_minute == 60
      assert tier.daily_quota == 10_000
    end

    test "returns pro tier configuration" do
      tier = RateLimitTiers.get_tier(:pro)
      assert tier.name == :pro
      assert tier.requests_per_minute == 600
    end

    test "returns enterprise tier configuration" do
      tier = RateLimitTiers.get_tier(:enterprise)
      assert tier.name == :enterprise
      assert tier.daily_quota == :unlimited
    end

    test "returns unlimited tier configuration" do
      tier = RateLimitTiers.get_tier(:unlimited)
      assert tier.requests_per_minute == :unlimited
    end

    test "returns free tier for unknown tier" do
      tier = RateLimitTiers.get_tier(:unknown)
      assert tier.name == :free
    end
  end

  describe "all_tiers/0" do
    test "returns all tier configurations" do
      tiers = RateLimitTiers.all_tiers()
      assert Map.has_key?(tiers, :free)
      assert Map.has_key?(tiers, :pro)
      assert Map.has_key?(tiers, :enterprise)
      assert Map.has_key?(tiers, :unlimited)
    end
  end

  describe "check_rate_limit/3" do
    test "allows request under limit" do
      client_id = "under_#{:rand.uniform(10000)}"
      assert :ok = RateLimitTiers.check_rate_limit(client_id, :free, 1)
    end

    test "enforces rate limit after exceeding" do
      client_id = "exceed_#{:rand.uniform(10000)}"
      Enum.each(1..70, fn _ -> RateLimitTiers.check_rate_limit(client_id, :free, 1) end)

      result = RateLimitTiers.check_rate_limit(client_id, :free, 1)
      assert {:error, :rate_limited, retry_after} = result
      assert retry_after > 0
    end

    test "allows unlimited tier without limit" do
      client_id = "unlimited_#{:rand.uniform(10000)}"

      results =
        Enum.map(1..100, fn _ -> RateLimitTiers.check_rate_limit(client_id, :unlimited, 1) end)

      assert Enum.all?(results, &(&1 == :ok))
    end
  end

  describe "get_status/2" do
    test "returns current rate limit status" do
      client_id = "status_#{:rand.uniform(10000)}"
      Enum.each(1..5, fn _ -> RateLimitTiers.check_rate_limit(client_id, :pro, 1) end)

      status = RateLimitTiers.get_status(client_id, :pro)
      assert status.tier == :pro
      assert status.rate_limit.current == 5
    end
  end

  describe "reset_limit/1" do
    test "resets rate limit for client" do
      client_id = "reset_#{:rand.uniform(10000)}"
      Enum.each(1..50, fn _ -> RateLimitTiers.check_rate_limit(client_id, :free, 1) end)

      RateLimitTiers.reset_limit(client_id)
      status = RateLimitTiers.get_status(client_id, :free)
      assert status.rate_limit.current == 0
    end
  end

  describe "set_custom_limit/2" do
    test "sets custom rate limit for client" do
      client_id = "custom_#{:rand.uniform(10000)}"
      RateLimitTiers.set_custom_limit(client_id, 200)

      results = Enum.map(1..100, fn _ -> RateLimitTiers.check_rate_limit(client_id, :free, 1) end)
      assert Enum.all?(results, &(&1 == :ok))
    end
  end

  describe "stats/0" do
    test "returns rate limiting statistics" do
      client_id = "stats_#{:rand.uniform(10000)}"
      Enum.each(1..10, fn _ -> RateLimitTiers.check_rate_limit(client_id, :free, 1) end)

      stats = RateLimitTiers.stats()
      assert stats.total_requests >= 10
    end
  end

  describe "tier features" do
    test "free tier has basic features" do
      tier = RateLimitTiers.get_tier(:free)
      assert :rest_api in tier.features
      refute :graphql in tier.features
    end

    test "pro tier has additional features" do
      tier = RateLimitTiers.get_tier(:pro)
      assert :graphql in tier.features
      assert :webhooks in tier.features
    end

    test "enterprise tier has all features" do
      tier = RateLimitTiers.get_tier(:enterprise)
      assert :realtime in tier.features
      assert :sla in tier.features
    end
  end

  describe "burst capacity" do
    test "allows burst above normal limit" do
      client_id = "burst_#{:rand.uniform(10000)}"
      results = Enum.map(1..70, fn _ -> RateLimitTiers.check_rate_limit(client_id, :free, 1) end)
      assert Enum.all?(results, &(&1 == :ok))

      result = RateLimitTiers.check_rate_limit(client_id, :free, 1)
      assert {:error, :rate_limited, _} = result
    end
  end
end
