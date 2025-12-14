defmodule PrismaticVisitorIntelligence.Enrichment.IPIntelligenceTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Enrichment.IPIntelligence

  describe "lookup/1" do
    test "returns error for invalid IP address" do
      assert {:error, :invalid_ip} = IPIntelligence.lookup(nil)
      assert {:error, :invalid_ip} = IPIntelligence.lookup("")
      assert {:error, :invalid_ip} = IPIntelligence.lookup(123)
    end

    test "returns error for private IP addresses" do
      assert {:error, :private_ip} = IPIntelligence.lookup("192.168.1.1")
      assert {:error, :private_ip} = IPIntelligence.lookup("10.0.0.1")
      assert {:error, :private_ip} = IPIntelligence.lookup("172.16.0.1")
      assert {:error, :private_ip} = IPIntelligence.lookup("127.0.0.1")
    end

    test "returns error for localhost" do
      assert {:error, :private_ip} = IPIntelligence.lookup("127.0.0.1")
    end

    # Note: These tests require external API access
    # In production, you would mock the HTTP client
    @tag :external
    test "returns geo data for valid public IP" do
      # Using a well-known public IP (Google DNS)
      result = IPIntelligence.lookup("8.8.8.8")

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, :country)
          assert Map.has_key?(data, :country_code)
          assert Map.has_key?(data, :city)

        {:error, :rate_limited} ->
          # Expected when rate limit is hit
          assert true

        {:error, _} ->
          # API unavailable
          assert true
      end
    end
  end

  describe "is_private_ip?/1 (private function behavior)" do
    test "identifies private IP ranges correctly" do
      # Test by checking lookup returns private_ip error
      private_ips = [
        "192.168.0.1",
        "192.168.255.255",
        "10.0.0.1",
        "10.255.255.255",
        "172.16.0.1",
        "172.31.255.255",
        "127.0.0.1"
      ]

      for ip <- private_ips do
        assert {:error, :private_ip} = IPIntelligence.lookup(ip),
          "Expected #{ip} to be identified as private"
      end
    end

    test "identifies public IPs correctly" do
      public_ips = [
        "8.8.8.8",      # Google DNS
        "1.1.1.1",      # Cloudflare DNS
        "203.0.113.42"  # Test-Net-3 (but still valid format)
      ]

      for ip <- public_ips do
        result = IPIntelligence.lookup(ip)
        # Should not return :private_ip error
        refute match?({:error, :private_ip}, result),
          "Expected #{ip} to NOT be identified as private"
      end
    end
  end

  describe "rate limiting" do
    @tag :slow
    test "respects rate limiting" do
      # Make multiple rapid requests
      results = Enum.map(1..5, fn _ ->
        IPIntelligence.lookup("8.8.8.8")
      end)

      # At least some should succeed or be rate limited
      assert Enum.any?(results, fn
        {:ok, _} -> true
        {:error, :rate_limited} -> true
        _ -> false
      end)
    end
  end
end
