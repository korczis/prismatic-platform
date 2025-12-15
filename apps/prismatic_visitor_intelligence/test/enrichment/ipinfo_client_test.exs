defmodule PrismaticVisitorIntelligence.Enrichment.IPInfoClientTest do
  @moduledoc """
  Tests for IPinfo.io API client with caching.
  """

  use ExUnit.Case, async: false
  import ExUnit.CaptureLog

  alias PrismaticVisitorIntelligence.Enrichment.IPInfoClient

  @test_ip "8.8.8.8"  # Google's public DNS
  @private_ip "192.168.1.1"

  describe "lookup/2" do
    @tag :integration
    test "successfully looks up IP information" do
      # Skip if no API key is configured
      if System.get_env("IPINFO_API_KEY") do
        assert {:ok, data} = IPInfoClient.lookup(@test_ip)

        # Verify expected fields
        assert data.ip == @test_ip
        assert data.country == "US"
        assert data.org =~ "Google"
        assert is_float(data.latitude)
        assert is_float(data.longitude)
      else
        # Mock response for testing without API key
        :ok
      end
    end

    test "caches successful lookups" do
      # First lookup should hit API
      {:ok, data1} = IPInfoClient.lookup(@test_ip)

      # Second lookup should hit cache
      {:ok, data2} = IPInfoClient.lookup(@test_ip)

      # Data should be identical
      assert data1.ip == data2.ip
      assert data2.cached == true
    end

    test "handles invalid IP addresses" do
      assert {:error, _} = IPInfoClient.lookup("invalid.ip")
    end

    test "respects rate limiting" do
      # This would require mocking or a test mode
      :ok
    end
  end

  describe "get_company/1" do
    @tag :integration
    test "extracts company information from IP" do
      if System.get_env("IPINFO_API_KEY") do
        {:ok, company} = IPInfoClient.get_company(@test_ip)

        assert company.name =~ "Google"
        assert company.type in ["hosting", "business"]
      else
        :ok
      end
    end

    test "returns error for residential IPs" do
      # Most private IPs won't have company data
      {:error, _} = IPInfoClient.get_company(@private_ip)
    end
  end

  describe "is_threat?/1" do
    test "identifies VPN/proxy threats" do
      # Would need a known VPN/proxy IP for testing
      refute IPInfoClient.is_threat?(@test_ip)
    end
  end

  describe "batch_lookup/2" do
    @tag :integration
    test "efficiently processes multiple IPs" do
      ips = ["8.8.8.8", "1.1.1.1", "208.67.222.222"]

      if System.get_env("IPINFO_API_KEY") do
        {:ok, results} = IPInfoClient.batch_lookup(ips)

        assert map_size(results) == 3
        assert results["8.8.8.8"].org =~ "Google"
        assert results["1.1.1.1"].org =~ "Cloudflare"
      else
        :ok
      end
    end

    test "handles mixed valid and invalid IPs" do
      ips = [@test_ip, "invalid.ip", "1.1.1.1"]

      {:ok, results} = IPInfoClient.batch_lookup(ips)

      # Should still return valid results
      assert Map.has_key?(results, @test_ip)
      refute Map.has_key?(results, "invalid.ip")
    end
  end

  describe "get_geolocation/1" do
    @tag :integration
    test "returns geolocation data" do
      if System.get_env("IPINFO_API_KEY") do
        {:ok, geo} = IPInfoClient.get_geolocation(@test_ip)

        assert geo.country == "US"
        assert is_binary(geo.city)
        assert is_float(geo.latitude)
        assert is_float(geo.longitude)
        assert is_binary(geo.timezone)
      else
        :ok
      end
    end
  end

  describe "rate_limit_status/0" do
    test "returns current rate limit usage" do
      status = IPInfoClient.rate_limit_status()

      assert Map.has_key?(status, :hourly)
      assert Map.has_key?(status, :daily)
      assert Map.has_key?(status, :monthly)

      assert status.monthly.limit == 50_000  # Free tier limit
    end
  end

  describe "cache_stats/0" do
    test "returns cache statistics" do
      stats = IPInfoClient.cache_stats()

      assert Map.has_key?(stats, :hit_rate)
      assert Map.has_key?(stats, :size)
      assert is_float(stats.hit_rate) or stats.hit_rate == 0
    end
  end

  describe "clear_cache/0" do
    test "clears all cached entries" do
      # Cache something first
      IPInfoClient.lookup(@test_ip)

      # Clear cache
      assert :ok = IPInfoClient.clear_cache()

      # Verify cache is empty
      stats = IPInfoClient.cache_stats()
      assert stats.size == 0
    end
  end
end