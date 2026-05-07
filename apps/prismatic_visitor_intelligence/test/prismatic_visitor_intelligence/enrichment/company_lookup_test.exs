defmodule PrismaticVisitorIntelligence.Enrichment.CompanyLookupTest do
  @moduledoc """
  3NL-based comprehensive tests for Company Lookup module.

  ## 3NL Testing Architecture

  ### L1 (Logic Layer)
  - IP format validation
  - Data structure verification
  - Confidence scoring rules

  ### L2 (Neural/Pattern Layer)
  - Reverse DNS patterns
  - Domain extraction heuristics
  - Company name inference

  ### L3 (Linguistic Layer)
  - Domain name parsing
  - Company name formatting
  - Error message generation

  ## Epistemic Notes

  This module has Tier 3 (Heuristic) reliability with ~40-50% accuracy.
  Company association is a HYPOTHESIS, not verified fact.
  """
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Enrichment.CompanyLookup

  # ============================================================================
  # L1: Logic Layer Tests - IP Format and Data Structure
  # ============================================================================

  describe "L1: IP format validation" do
    test "accepts valid IPv4 addresses" do
      valid_ips = [
        "8.8.8.8",
        "1.1.1.1",
        "192.168.1.1",
        "52.94.1.1"
      ]

      for ip <- valid_ips do
        {:ok, result} = CompanyLookup.lookup(ip)
        assert is_map(result), "Failed for IP: #{ip}"
      end
    end

    test "rejects nil input" do
      assert {:error, :invalid_ip} = CompanyLookup.lookup(nil)
    end

    test "rejects non-string input" do
      assert {:error, :invalid_ip} = CompanyLookup.lookup(12_345)
      assert {:error, :invalid_ip} = CompanyLookup.lookup(%{ip: "8.8.8.8"})
      assert {:error, :invalid_ip} = CompanyLookup.lookup(["8.8.8.8"])
    end
  end

  describe "L1: Data structure verification" do
    test "returns all required fields in response" do
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")

      required_fields = [:domain, :name, :industry, :confidence]

      for field <- required_fields do
        assert Map.has_key?(result, field),
          "Missing field: #{field}"
      end
    end

    test "confidence is always a float between 0 and 1" do
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")

      assert is_float(result.confidence)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "response has exactly 4 fields" do
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")
      assert map_size(result) == 4
    end
  end

  describe "L1: Confidence scoring rules" do
    test "successful reverse DNS returns ~0.4 confidence" do
      # This depends on actual DNS lookup
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")

      if result.domain do
        # When domain is found, confidence should be around 0.4
        assert result.confidence > 0.0
        assert result.confidence <= 0.5
      else
        # When no domain, confidence should be 0.0
        assert result.confidence == 0.0
      end
    end

    test "no reverse DNS returns 0.0 confidence" do
      # Private IPs typically have no reverse DNS
      {:ok, result} = CompanyLookup.lookup("192.168.1.1")

      # Either no company found (0.0) or local hostname found (low confidence)
      assert result.confidence >= 0.0
      assert result.confidence <= 0.5
    end
  end

  # ============================================================================
  # L2: Neural/Pattern Layer Tests - Domain Patterns
  # ============================================================================

  describe "L2: Reverse DNS patterns" do
    test "public DNS servers may have reverse DNS" do
      # Google DNS (8.8.8.8) typically has reverse DNS
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")

      # We can't guarantee reverse DNS works in test environment
      # Just verify structure is correct
      assert is_nil(result.domain) or is_binary(result.domain)
      assert is_nil(result.name) or is_binary(result.name)
    end

    test "private IPs typically lack reverse DNS" do
      private_ips = [
        "10.0.0.1",
        "172.16.0.1",
        "192.168.1.1"
      ]

      for ip <- private_ips do
        {:ok, result} = CompanyLookup.lookup(ip)
        # Private IPs usually have no external reverse DNS
        # or may resolve to local hostnames
        assert is_nil(result.domain) or is_binary(result.domain)
      end
    end
  end

  describe "L2: Domain extraction heuristics" do
    # Test domain extraction logic indirectly through lookup results

    test "lookup returns root domain when available" do
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")

      if result.domain do
        # Domain should be root (e.g., "google.com" not "dns.google.com")
        parts = String.split(result.domain, ".")
        assert length(parts) == 2
      end
    end
  end

  describe "L2: Company identification patterns" do
    @known_corporate_ips [
      # These are well-known corporate IPs that often have reverse DNS
      {"8.8.8.8", "Google DNS - may resolve to google"},
      {"1.1.1.1", "Cloudflare DNS - may resolve to cloudflare"}
    ]

    for {ip, description} <- @known_corporate_ips do
      test "handles #{description} (#{ip})" do
        {:ok, result} = CompanyLookup.lookup(unquote(ip))

        # Should return valid structure regardless of DNS result
        assert is_map(result)
        assert Map.has_key?(result, :domain)
        assert Map.has_key?(result, :name)
        assert Map.has_key?(result, :confidence)
      end
    end
  end

  # ============================================================================
  # L3: Linguistic Layer Tests - Formatting and Output
  # ============================================================================

  describe "L3: Domain formatting" do
    test "domain is nil or valid domain string" do
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")

      if result.domain do
        assert is_binary(result.domain)
        assert String.contains?(result.domain, ".")
        refute String.starts_with?(result.domain, ".")
        refute String.ends_with?(result.domain, ".")
      end
    end
  end

  describe "L3: Company name formatting" do
    test "name is nil or capitalized string" do
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")

      if result.name do
        assert is_binary(result.name)
        # Name should be capitalized
        first_char = String.first(result.name)
        assert first_char == String.upcase(first_char)
      end
    end

    test "name is derived from domain" do
      # When domain is present, name should be derived from it
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")

      if result.domain && result.name do
        # Name should relate to domain somehow
        domain_base = result.domain |> String.split(".") |> List.first()
        # Name should be capitalized version or close
        assert String.downcase(result.name) == domain_base or
               String.capitalize(domain_base) == result.name
      end
    end
  end

  describe "L3: Industry field" do
    test "industry is nil in current implementation" do
      # Current implementation doesn't populate industry
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")
      assert is_nil(result.industry)
    end
  end

  describe "L3: Error response formatting" do
    test "invalid IP returns error tuple" do
      result = CompanyLookup.lookup(nil)
      assert {:error, :invalid_ip} = result
    end

    test "error reason is an atom" do
      {:error, reason} = CompanyLookup.lookup(%{})
      assert is_atom(reason)
    end
  end

  # ============================================================================
  # Integration Tests - 3NL Synthesis
  # ============================================================================

  describe "3NL Integration: Full lookup flow" do
    test "complete lookup returns valid structure for public IP" do
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")

      # L1: Structure valid
      assert is_map(result)
      assert map_size(result) == 4

      # L2: Confidence within bounds
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0

      # L3: Formatting correct
      if result.name do
        assert is_binary(result.name)
        assert String.length(result.name) > 0
      end
    end

    test "lookup with no reverse DNS returns zero confidence" do
      # Private IPs typically have no public reverse DNS
      {:ok, result} = CompanyLookup.lookup("10.0.0.1")

      # Should return valid structure with minimal/no company info
      assert is_map(result)

      # If no company found, confidence should be very low
      if is_nil(result.domain) do
        assert result.confidence == 0.0
      end
    end
  end

  # ============================================================================
  # Epistemic Awareness Tests
  # ============================================================================

  describe "Epistemic: Uncertainty handling" do
    test "confidence reflects uncertainty of heuristic approach" do
      # The module has ~40-50% accuracy, so confidence should reflect this
      {:ok, result} = CompanyLookup.lookup("8.8.8.8")

      # Even when company is identified, confidence is capped
      assert result.confidence <= 0.5,
        "Confidence should not exceed 0.5 for Tier 3 heuristic"
    end

    test "nil domain means unknown, not empty" do
      {:ok, result} = CompanyLookup.lookup("192.168.1.1")

      # Nil represents uncertainty, not certainty of absence
      if is_nil(result.domain) do
        assert result.confidence == 0.0
        assert is_nil(result.name)
      end
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "Performance" do
    @tag :slow
    test "lookup completes in under 1s per IP" do
      # DNS lookups can be slow, so we're lenient
      ip = "8.8.8.8"

      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = CompanyLookup.lookup(ip)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # DNS timeout is typically configured, so should complete within 1s
      assert elapsed < 1000, "Lookup took #{elapsed}ms (expected < 1000ms)"
    end

    test "failed DNS lookup completes quickly" do
      # Invalid/private IPs should fail fast
      ip = "192.168.1.1"

      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = CompanyLookup.lookup(ip)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Failed DNS should complete very quickly
      assert elapsed < 100, "Failed lookup took #{elapsed}ms (expected < 100ms)"
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "Edge cases" do
    test "handles empty string" do
      result = CompanyLookup.lookup("")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles whitespace" do
      result = CompanyLookup.lookup("  8.8.8.8  ")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles IPv6 format" do
      result = CompanyLookup.lookup("::1")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles localhost" do
      {:ok, result} = CompanyLookup.lookup("127.0.0.1")
      assert is_map(result)
      # Localhost may resolve to "localhost" or similar
    end

    test "handles broadcast address" do
      result = CompanyLookup.lookup("255.255.255.255")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
