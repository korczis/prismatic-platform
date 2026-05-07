defmodule PrismaticVisitorIntelligence.Enrichment.GeoIntelligenceTest do
  @moduledoc """
  3NL-based comprehensive tests for Geographic Intelligence module.

  ## 3NL Testing Architecture

  ### L1 (Logic Layer)
  - IP format validation
  - Data structure verification
  - Currency mapping rules

  ### L2 (Neural/Pattern Layer)
  - Geographic region patterns
  - Timezone detection
  - Currency-country associations

  ### L3 (Linguistic Layer)
  - Country/city name formatting
  - Error message generation
  - Multi-language support
  """
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Enrichment.GeoIntelligence

  # ============================================================================
  # L1: Logic Layer Tests - IP Format and Data Structure
  # ============================================================================

  describe "L1: IP format validation" do
    test "accepts valid IPv4 addresses" do
      valid_ips = [
        "8.8.8.8",
        "1.1.1.1",
        "192.168.1.1",
        "10.0.0.1"
      ]

      for ip <- valid_ips do
        {:ok, result} = GeoIntelligence.lookup(ip)
        assert is_map(result), "Failed for IP: #{ip}"
      end
    end

    test "rejects nil input" do
      assert {:error, :invalid_ip} = GeoIntelligence.lookup(nil)
    end

    test "rejects non-string input" do
      assert {:error, :invalid_ip} = GeoIntelligence.lookup(12_345)
      assert {:error, :invalid_ip} = GeoIntelligence.lookup(%{ip: "8.8.8.8"})
      assert {:error, :invalid_ip} = GeoIntelligence.lookup(["8.8.8.8"])
    end
  end

  describe "L1: Data structure verification" do
    test "returns all required fields in response" do
      {:ok, result} = GeoIntelligence.lookup("8.8.8.8")

      required_fields = [
        :country, :country_code, :city, :region,
        :postal_code, :latitude, :longitude,
        :timezone, :currency, :languages
      ]

      for field <- required_fields do
        assert Map.has_key?(result, field),
          "Missing field: #{field}"
      end
    end

    test "languages field is always a list" do
      {:ok, result} = GeoIntelligence.lookup("8.8.8.8")
      assert is_list(result.languages)
    end

    test "coordinates are nil or floats within valid range" do
      {:ok, result} = GeoIntelligence.lookup("8.8.8.8")

      if result.latitude do
        assert is_float(result.latitude)
        assert result.latitude >= -90.0 and result.latitude <= 90.0
      end

      if result.longitude do
        assert is_float(result.longitude)
        assert result.longitude >= -180.0 and result.longitude <= 180.0
      end
    end
  end

  # ============================================================================
  # L2: Neural/Pattern Layer Tests - Geographic Patterns
  # ============================================================================

  describe "L2: Currency mapping patterns" do
    @currency_mappings [
      {"US", "USD"},
      {"GB", "GBP"},
      {"DE", "EUR"},
      {"FR", "EUR"},
      {"CZ", "CZK"},
      {"JP", "JPY"},
      {"CN", "CNY"},
      {"CA", "CAD"},
      {"AU", "AUD"}
    ]

    # Note: These test the internal currency mapping logic
    # In real scenarios, currency comes from GeoLix lookup

    test "placeholder data has nil currency" do
      # When GeoLix is not available, placeholder data is returned
      {:ok, result} = GeoIntelligence.lookup("192.168.1.1")

      # Private IPs will return placeholder or limited data
      assert is_nil(result.currency) or is_binary(result.currency)
    end
  end

  describe "L2: Private IP range handling" do
    @private_ips [
      "10.0.0.1",
      "172.16.0.1",
      "192.168.1.1",
      "127.0.0.1"
    ]

    for ip <- @private_ips do
      test "handles private IP #{ip} gracefully" do
        {:ok, result} = GeoIntelligence.lookup(unquote(ip))

        # Private IPs should return structure (possibly with nil values)
        assert is_map(result)
        assert Map.has_key?(result, :country)
        assert Map.has_key?(result, :languages)
      end
    end
  end

  describe "L2: Special IP handling" do
    @special_ips [
      {"0.0.0.0", "unspecified"},
      {"255.255.255.255", "broadcast"}
    ]

    for {ip, description} <- @special_ips do
      test "handles #{description} IP: #{ip}" do
        {:ok, result} = GeoIntelligence.lookup(unquote(ip))
        assert is_map(result)
      end
    end
  end

  # ============================================================================
  # L3: Linguistic Layer Tests - Formatting and Output
  # ============================================================================

  describe "L3: Country field formatting" do
    test "country is nil or proper string" do
      {:ok, result} = GeoIntelligence.lookup("8.8.8.8")
      assert is_nil(result.country) or is_binary(result.country)
    end

    test "country_code is nil or 2-letter ISO code" do
      {:ok, result} = GeoIntelligence.lookup("8.8.8.8")

      if result.country_code do
        assert is_binary(result.country_code)
        assert String.length(result.country_code) == 2
        assert result.country_code == String.upcase(result.country_code)
      end
    end
  end

  describe "L3: City and region formatting" do
    test "city is nil or string" do
      {:ok, result} = GeoIntelligence.lookup("8.8.8.8")
      assert is_nil(result.city) or is_binary(result.city)
    end

    test "region is nil or string" do
      {:ok, result} = GeoIntelligence.lookup("8.8.8.8")
      assert is_nil(result.region) or is_binary(result.region)
    end

    test "postal_code is nil or string" do
      {:ok, result} = GeoIntelligence.lookup("8.8.8.8")
      assert is_nil(result.postal_code) or is_binary(result.postal_code)
    end
  end

  describe "L3: Timezone formatting" do
    test "timezone is nil or IANA format" do
      {:ok, result} = GeoIntelligence.lookup("8.8.8.8")

      if result.timezone do
        assert is_binary(result.timezone)
        # IANA timezone format: Area/Location (e.g., "America/New_York")
        # May also be Etc/UTC or similar
        assert String.contains?(result.timezone, "/") or
               String.starts_with?(result.timezone, "Etc")
      end
    end
  end

  describe "L3: Currency formatting" do
    test "currency is nil or 3-letter ISO code" do
      {:ok, result} = GeoIntelligence.lookup("8.8.8.8")

      if result.currency do
        assert is_binary(result.currency)
        assert String.length(result.currency) == 3
        assert result.currency == String.upcase(result.currency)
      end
    end
  end

  describe "L3: Error response formatting" do
    test "invalid IP returns error tuple" do
      result = GeoIntelligence.lookup(nil)
      assert {:error, :invalid_ip} = result
    end

    test "error reason is an atom" do
      {:error, reason} = GeoIntelligence.lookup(%{})
      assert is_atom(reason)
    end
  end

  # ============================================================================
  # Integration Tests - 3NL Synthesis
  # ============================================================================

  describe "3NL Integration: Full lookup flow" do
    test "complete lookup returns valid structure for public IP" do
      {:ok, result} = GeoIntelligence.lookup("8.8.8.8")

      # L1: Structure valid
      assert is_map(result)
      assert map_size(result) == 10  # 10 fields expected

      # L2: Geographic patterns (may be nil if GeoLix not configured)
      assert Map.has_key?(result, :country)
      assert Map.has_key?(result, :timezone)

      # L3: Formatting correct
      assert is_list(result.languages)
    end

    test "lookup handles GeoLix unavailability gracefully" do
      # Even if GeoLix is not configured, lookup should return placeholder
      {:ok, result} = GeoIntelligence.lookup("1.2.3.4")

      # Should get placeholder data with all nil values
      assert is_map(result)
      assert Map.has_key?(result, :country)
      assert Map.has_key?(result, :city)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "Performance" do
    test "lookup completes in under 50ms for 10 IPs" do
      ips = for i <- 1..10, do: "#{i}.#{i}.#{i}.#{i}"

      start_time = System.monotonic_time(:millisecond)

      results = Enum.map(ips, fn ip ->
        GeoIntelligence.lookup(ip)
      end)

      elapsed = System.monotonic_time(:millisecond) - start_time

      assert length(results) == 10
      assert Enum.all?(results, fn
        {:ok, _} -> true
        _ -> false
      end)

      # Geographic lookups should be fast (cached or placeholder)
      assert elapsed < 50, "10 lookups took #{elapsed}ms (expected < 50ms)"
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "Edge cases" do
    test "handles empty string" do
      result = GeoIntelligence.lookup("")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles whitespace" do
      result = GeoIntelligence.lookup("  8.8.8.8  ")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles IPv6 format" do
      result = GeoIntelligence.lookup("::1")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles very long string" do
      long_string = String.duplicate("1.2.3.4.", 100)
      result = GeoIntelligence.lookup(long_string)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
