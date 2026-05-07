defmodule PrismaticVisitorIntelligence.Enrichment.IPIntelligenceTest do
  @moduledoc """
  3NL-based comprehensive tests for IP Intelligence module.

  ## 3NL Testing Architecture

  ### L1 (Logic Layer)
  - IP format validation
  - Data structure verification
  - Datacenter detection rules

  ### L2 (Neural/Pattern Layer)
  - IP range pattern matching
  - VPN/proxy detection patterns
  - Datacenter signature recognition

  ### L3 (Linguistic Layer)
  - API response parsing
  - Error message generation
  - Report formatting
  """
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Enrichment.IPIntelligence

  # ============================================================================
  # L1: Logic Layer Tests - IP Format Validation
  # ============================================================================

  describe "L1: IP format validation" do
    test "accepts valid IPv4 addresses" do
      valid_ips = [
        "192.168.1.1",
        "10.0.0.1",
        "172.16.0.1",
        "8.8.8.8",
        "1.1.1.1"
      ]

      for ip <- valid_ips do
        {:ok, result} = IPIntelligence.lookup(ip)
        assert result.ip == ip, "Failed for IP: #{ip}"
      end
    end

    test "rejects nil input" do
      assert {:error, :invalid_ip} = IPIntelligence.lookup(nil)
    end

    test "rejects non-string input" do
      assert {:error, :invalid_ip} = IPIntelligence.lookup(12_345)
      assert {:error, :invalid_ip} = IPIntelligence.lookup(%{ip: "8.8.8.8"})
      assert {:error, :invalid_ip} = IPIntelligence.lookup(["8.8.8.8"])
    end
  end

  describe "L1: Data structure verification" do
    test "returns all required fields in response" do
      {:ok, result} = IPIntelligence.lookup("8.8.8.8")

      required_fields = [
        :ip, :country, :city, :region,
        :latitude, :longitude, :asn, :org,
        :is_vpn, :is_proxy, :is_datacenter
      ]

      for field <- required_fields do
        assert Map.has_key?(result, field),
          "Missing field: #{field}"
      end
    end

    test "ip field matches input" do
      ip = "192.168.1.100"
      {:ok, result} = IPIntelligence.lookup(ip)
      assert result.ip == ip
    end

    test "boolean fields are actual booleans" do
      {:ok, result} = IPIntelligence.lookup("8.8.8.8")

      assert is_boolean(result.is_vpn)
      assert is_boolean(result.is_proxy)
      assert is_boolean(result.is_datacenter)
    end
  end

  # ============================================================================
  # L2: Neural/Pattern Layer Tests - IP Range Recognition
  # ============================================================================

  describe "L2: Datacenter IP detection" do
    @datacenter_ips [
      {"52.94.1.1", "AWS"},
      {"54.239.1.1", "AWS"},
      {"35.190.1.1", "GCP"},
      {"34.102.1.1", "GCP"},
      {"13.107.1.1", "Azure"},
      {"40.126.1.1", "Azure"}
    ]

    for {ip, provider} <- @datacenter_ips do
      test "detects #{provider} datacenter IP: #{ip}" do
        {:ok, result} = IPIntelligence.lookup(unquote(ip))
        assert result.is_datacenter == true,
          "Expected #{unquote(ip)} to be detected as datacenter (#{unquote(provider)})"
      end
    end

    test "does not flag non-datacenter IPs" do
      non_datacenter_ips = [
        "8.8.8.8",      # Google DNS (not cloud)
        "1.1.1.1",      # Cloudflare DNS
        "192.168.1.1",  # Private
        "203.0.113.1"   # Documentation
      ]

      for ip <- non_datacenter_ips do
        {:ok, result} = IPIntelligence.lookup(ip)
        assert result.is_datacenter == false,
          "Expected #{ip} NOT to be detected as datacenter"
      end
    end
  end

  describe "L2: Private IP ranges" do
    @private_ranges [
      {"10.0.0.1", "Class A private"},
      {"10.255.255.255", "Class A private"},
      {"172.16.0.1", "Class B private"},
      {"172.31.255.255", "Class B private"},
      {"192.168.0.1", "Class C private"},
      {"192.168.255.255", "Class C private"}
    ]

    for {ip, description} <- @private_ranges do
      test "handles #{description}: #{ip}" do
        # Private IPs should return basic lookup (no GeoIP)
        {:ok, result} = IPIntelligence.lookup(unquote(ip))
        assert result.ip == unquote(ip)
        # Private IPs typically have no geographic data
        assert result.is_datacenter == false
      end
    end
  end

  describe "L2: Special IP ranges" do
    @special_ips [
      {"127.0.0.1", "localhost"},
      {"0.0.0.0", "unspecified"},
      {"255.255.255.255", "broadcast"}
    ]

    for {ip, description} <- @special_ips do
      test "handles #{description} IP: #{ip}" do
        # Should return result without crashing
        {:ok, result} = IPIntelligence.lookup(unquote(ip))
        assert result.ip == unquote(ip)
      end
    end
  end

  # ============================================================================
  # L3: Linguistic Layer Tests - Response Parsing & Formatting
  # ============================================================================

  describe "L3: Response formatting" do
    test "country field is nil or string" do
      {:ok, result} = IPIntelligence.lookup("8.8.8.8")
      assert is_nil(result.country) or is_binary(result.country)
    end

    test "city field is nil or string" do
      {:ok, result} = IPIntelligence.lookup("8.8.8.8")
      assert is_nil(result.city) or is_binary(result.city)
    end

    test "coordinates are nil or floats" do
      {:ok, result} = IPIntelligence.lookup("8.8.8.8")

      if result.latitude do
        assert is_float(result.latitude)
        assert result.latitude >= -90.0 and result.latitude <= 90.0
      end

      if result.longitude do
        assert is_float(result.longitude)
        assert result.longitude >= -180.0 and result.longitude <= 180.0
      end
    end

    test "ASN field is nil or string" do
      {:ok, result} = IPIntelligence.lookup("8.8.8.8")
      assert is_nil(result.asn) or is_binary(result.asn)
    end
  end

  describe "L3: Error response formatting" do
    test "invalid IP returns error tuple" do
      result = IPIntelligence.lookup(nil)
      assert {:error, :invalid_ip} = result
    end

    test "error is an atom" do
      {:error, reason} = IPIntelligence.lookup(%{})
      assert is_atom(reason)
    end
  end

  # ============================================================================
  # Integration Tests - 3NL Synthesis
  # ============================================================================

  describe "3NL Integration: Full lookup flow" do
    test "complete lookup returns valid structure for public IP" do
      {:ok, result} = IPIntelligence.lookup("8.8.8.8")

      # L1: Structure valid
      assert is_map(result)
      assert Map.has_key?(result, :ip)

      # L2: Pattern detection
      assert is_boolean(result.is_datacenter)
      assert is_boolean(result.is_vpn)
      assert is_boolean(result.is_proxy)

      # L3: Formatted response
      assert result.ip == "8.8.8.8"
    end

    test "complete lookup for AWS datacenter IP" do
      {:ok, result} = IPIntelligence.lookup("52.94.100.200")

      # L1: Valid structure
      assert is_map(result)

      # L2: Datacenter detected
      assert result.is_datacenter == true

      # L3: IP preserved
      assert result.ip == "52.94.100.200"
    end

    test "complete lookup for private network IP" do
      {:ok, result} = IPIntelligence.lookup("192.168.1.1")

      # L1: Valid structure
      assert is_map(result)

      # L2: Not datacenter
      assert result.is_datacenter == false

      # L3: IP preserved
      assert result.ip == "192.168.1.1"
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "Performance" do
    test "lookup completes in under 100ms for 10 IPs" do
      ips = for i <- 1..10, do: "8.8.8.#{i}"

      start_time = System.monotonic_time(:millisecond)

      results = Enum.map(ips, fn ip ->
        IPIntelligence.lookup(ip)
      end)

      elapsed = System.monotonic_time(:millisecond) - start_time

      assert length(results) == 10
      assert Enum.all?(results, fn
        {:ok, _} -> true
        _ -> false
      end)

      assert elapsed < 100, "10 lookups took #{elapsed}ms (expected < 100ms)"
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "Edge cases" do
    test "handles empty string" do
      # Should handle gracefully
      result = IPIntelligence.lookup("")
      # May succeed with empty IP or error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles whitespace" do
      result = IPIntelligence.lookup("  8.8.8.8  ")
      # Implementation may or may not trim
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles IPv6 format" do
      # IPv6 support depends on implementation
      result = IPIntelligence.lookup("::1")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
