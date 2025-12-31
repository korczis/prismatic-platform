defmodule Prismatic.VisitorIntelligence.Enrichment.IpinfoClientTest do
  use Prismatic.DataCase, async: false

  alias Prismatic.VisitorIntelligence.Enrichment.IpinfoClient
  alias Prismatic.VisitorIntelligence.Schemas.IpEnrichment

  describe "IPInfo client" do
    setup do
      # Start the client for testing
      {:ok, pid} = IpinfoClient.start_link([])

      # Clear any existing enrichments from database
      Repo.delete_all(IpEnrichment)

      {:ok, pid: pid}
    end

    test "enriches valid IP address", %{pid: _pid} do
      # Test with Google's public DNS
      result = IpinfoClient.enrich_ip("8.8.8.8")

      assert {:ok, data} = result
      assert data[:ip] == "8.8.8.8"
      assert data[:country] == "US"
      assert data[:org] =~ "Google"
      assert is_binary(data[:city])
      assert is_binary(data[:region])
      assert is_float(data[:latitude])
      assert is_float(data[:longitude])
    end

    test "caches enrichment results", %{pid: _pid} do
      ip = "8.8.8.8"

      # First call - hits API
      {:ok, data1} = IpinfoClient.enrich_ip(ip)

      # Second call - should hit cache (fast)
      start_time = System.monotonic_time(:millisecond)
      {:ok, data2} = IpinfoClient.enrich_ip(ip)
      duration = System.monotonic_time(:millisecond) - start_time

      # Cache hit should be very fast (< 10ms)
      assert duration < 10
      assert data1 == data2
    end

    test "persists enrichment to database", %{pid: _pid} do
      ip = "8.8.8.8"

      # Enrich IP
      {:ok, _data} = IpinfoClient.enrich_ip(ip)

      # Check database
      enrichment = Repo.get_by(IpEnrichment, ip_address: ip)
      assert enrichment != nil
      assert enrichment.country == "US"
      assert enrichment.org =~ "Google"
      assert enrichment.provider == "ipinfo"
    end

    test "handles invalid IP addresses gracefully", %{pid: _pid} do
      result = IpinfoClient.enrich_ip("not-an-ip")

      assert {:error, _reason} = result
    end

    test "handles private IP addresses", %{pid: _pid} do
      # Private IPs should return minimal info
      result = IpinfoClient.enrich_ip("192.168.1.1")

      assert {:ok, data} = result
      assert data[:bogon] == true
    end

    test "rate limit status tracking", %{pid: _pid} do
      status = IpinfoClient.get_rate_limit_status()

      assert is_map(status)
      assert is_integer(status.requests_used)
      assert is_integer(status.requests_remaining)
      # Free tier
      assert status.limit == 1_000
      assert is_map(status.stats)
    end

    test "clears cache on demand", %{pid: _pid} do
      ip = "8.8.8.8"

      # Populate cache
      {:ok, _data} = IpinfoClient.enrich_ip(ip)

      # Get initial stats
      status1 = IpinfoClient.get_rate_limit_status()
      initial_hits = status1.stats.hits

      # Clear cache
      IpinfoClient.clear_cache()

      # Next call should miss cache
      {:ok, _data} = IpinfoClient.enrich_ip(ip)

      status2 = IpinfoClient.get_rate_limit_status()
      assert status2.stats.misses > status1.stats.misses
    end

    @tag :integration
    test "handles API errors with retry", %{pid: _pid} do
      # Test with an IP that might trigger rate limiting or errors
      # This test is marked as integration since it depends on external API

      # Make multiple rapid requests
      ips = Enum.map(1..5, fn i -> "1.1.1.#{i}" end)

      results =
        Enum.map(ips, fn ip ->
          Task.async(fn -> IpinfoClient.enrich_ip(ip) end)
        end)
        |> Enum.map(&Task.await/1)

      # At least some should succeed
      successful =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      assert successful > 0
    end
  end
end
