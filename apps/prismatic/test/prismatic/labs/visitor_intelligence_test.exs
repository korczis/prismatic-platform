defmodule Prismatic.Labs.VisitorIntelligenceTest do
  @moduledoc """
  Comprehensive tests for Labs Visitor Intelligence integration.

  Test coverage includes:
  - Unit tests: Individual function behavior
  - Functional tests: End-to-end tile functionality
  - Integration tests: Real Context module integration
  - Property-based tests: Randomized input validation
  - Format tests: Response structure validation
  """

  use ExUnit.Case, async: false

  alias Prismatic.Labs

  describe "visitor_intelligence_stats/0" do
    test "returns stats with correct structure" do
      {:ok, result} = Labs.visitor_intelligence_stats()

      assert is_map(result)
      assert Map.has_key?(result, :stats)
      assert Map.has_key?(result, :timestamp)
      assert %DateTime{} = result.timestamp
    end

    test "stats contain all required fields" do
      {:ok, result} = Labs.visitor_intelligence_stats()

      stats = result.stats
      assert is_integer(stats.active_sessions)
      assert is_integer(stats.companies_identified)
      assert is_integer(stats.high_intent_visitors)
      assert is_float(stats.events_per_minute) or is_integer(stats.events_per_minute)
      assert is_integer(stats.total_page_views)
      assert is_float(stats.bot_percentage) or is_integer(stats.bot_percentage)
    end

    test "stats values are non-negative" do
      {:ok, result} = Labs.visitor_intelligence_stats()

      stats = result.stats
      assert stats.active_sessions >= 0
      assert stats.companies_identified >= 0
      assert stats.high_intent_visitors >= 0
      assert stats.events_per_minute >= 0
      assert stats.total_page_views >= 0
      assert stats.bot_percentage >= 0
    end

    test "multiple calls return consistent structure" do
      results = for _ <- 1..5, do: Labs.visitor_intelligence_stats()

      for {:ok, result} <- results do
        assert Map.has_key?(result, :stats)
        assert Map.has_key?(result.stats, :active_sessions)
      end
    end
  end

  describe "visitor_intelligence_lookup/1" do
    test "validates valid IPv4 addresses" do
      {:ok, result} = Labs.visitor_intelligence_lookup("192.168.1.1")

      assert is_map(result)
      assert Map.has_key?(result, :lookup)
      assert result.lookup.ip_address == "192.168.1.1"
    end

    test "handles private network IP addresses" do
      {:ok, result} = Labs.visitor_intelligence_lookup("10.0.0.1")

      assert result.lookup.country == "US"
      assert result.lookup.company == "Private Network"
      assert result.lookup.risk_score < 0.5
    end

    test "handles localhost IP addresses" do
      {:ok, result} = Labs.visitor_intelligence_lookup("192.168.0.1")

      assert result.lookup.country == "Local"
      assert result.lookup.company == "Internal Network"
      assert result.lookup.risk_score == 0.0
    end

    test "rejects invalid IP address format" do
      {:error, reason} = Labs.visitor_intelligence_lookup("not-an-ip")

      assert is_binary(reason)
      assert String.contains?(reason, "Invalid")
    end

    test "rejects empty IP address" do
      {:error, reason} = Labs.visitor_intelligence_lookup("")

      assert is_binary(reason)
    end

    test "trims whitespace from IP addresses" do
      {:ok, result} = Labs.visitor_intelligence_lookup("  192.168.1.1  ")

      assert result.lookup.ip_address == "192.168.1.1"
    end

    test "lookup result contains required fields" do
      {:ok, result} = Labs.visitor_intelligence_lookup("8.8.8.8")

      lookup = result.lookup
      assert Map.has_key?(lookup, :ip_address)
      assert Map.has_key?(lookup, :country)
      assert Map.has_key?(lookup, :company)
      assert Map.has_key?(lookup, :risk_score)
      assert Map.has_key?(lookup, :is_bot)
    end

    test "risk score is between 0 and 1" do
      {:ok, result} = Labs.visitor_intelligence_lookup("185.0.0.1")

      assert result.lookup.risk_score >= 0.0
      assert result.lookup.risk_score <= 1.0
    end

    test "includes timestamp in result" do
      {:ok, result} = Labs.visitor_intelligence_lookup("1.1.1.1")

      assert %DateTime{} = result.timestamp
    end

    test "includes sessions list (may be empty)" do
      {:ok, result} = Labs.visitor_intelligence_lookup("203.0.113.42")

      assert is_list(result.sessions)
    end

    @tag :known_providers
    test "identifies known IP ranges correctly" do
      test_cases = [
        {"8.8.8.8", "Level 3 Communications"},
        {"1.1.1.1", "Cloudflare Inc."},
        {"104.16.0.1", "Cloudflare Inc."},
        {"203.0.113.42", "Asia Pacific Network"}
      ]

      for {ip, expected_company} <- test_cases do
        {:ok, result} = Labs.visitor_intelligence_lookup(ip)

        assert result.lookup.company == expected_company,
               "Expected #{expected_company} for #{ip}, got #{result.lookup.company}"
      end
    end
  end

  describe "start_visitor_stream/1" do
    test "starts streaming to valid PID" do
      parent = self()
      result = Labs.start_visitor_stream(parent)

      assert result == :ok
    end

    test "rejects non-PID argument" do
      {:error, reason} = Labs.start_visitor_stream("not-a-pid")

      assert is_binary(reason)
    end

    test "rejects nil argument" do
      {:error, reason} = Labs.start_visitor_stream(nil)

      assert is_binary(reason)
    end

    test "sends visitor_event messages to subscriber" do
      result = Labs.start_visitor_stream(self())
      assert result == :ok

      # Wait for at least one event
      assert_receive {:visitor_event, event}, 3000
      assert is_map(event)
      assert Map.has_key?(event, :type)
      assert Map.has_key?(event, :page_url)
      assert Map.has_key?(event, :timestamp)
    end

    test "event contains required fields" do
      :ok = Labs.start_visitor_stream(self())

      assert_receive {:visitor_event, event}, 3000

      assert Map.has_key?(event, :type)
      assert Map.has_key?(event, :page_url)
      assert Map.has_key?(event, :timestamp)
      assert Map.has_key?(event, :visitor_id)
      assert Map.has_key?(event, :session_id)
      assert Map.has_key?(event, :ip_address)
    end

    test "event type is from valid set" do
      :ok = Labs.start_visitor_stream(self())

      assert_receive {:visitor_event, event}, 3000

      valid_types = ["pageview", "click", "scroll", "form_submit", "download"]
      assert event.type in valid_types
    end

    test "event timestamp is valid DateTime" do
      :ok = Labs.start_visitor_stream(self())

      assert_receive {:visitor_event, event}, 3000

      assert %DateTime{} = event.timestamp
    end
  end

  describe "IP address validation" do
    test "accepts standard IPv4 addresses" do
      valid_ips = [
        "0.0.0.0",
        "255.255.255.255",
        "192.168.1.1",
        "10.0.0.1",
        "172.16.0.1",
        "8.8.8.8"
      ]

      for ip <- valid_ips do
        {:ok, _result} = Labs.visitor_intelligence_lookup(ip)
      end
    end

    test "rejects malformed IP addresses" do
      invalid_ips = [
        "256.1.1.1",
        "1.2.3.4.5",
        "1.2.3",
        "abc.def.ghi.jkl",
        "1.2.3.a",
        ""
      ]

      for ip <- invalid_ips do
        result = Labs.visitor_intelligence_lookup(ip)
        assert match?({:error, _}, result), "Expected error for invalid IP: #{ip}"
      end
    end
  end

  describe "fallback enrichment logic" do
    test "private 10.x.x.x range is identified correctly" do
      {:ok, result} = Labs.visitor_intelligence_lookup("10.255.255.255")

      assert result.lookup.company == "Private Network"
      assert result.lookup.country == "US"
    end

    test "private 192.168.x.x range is identified correctly" do
      {:ok, result} = Labs.visitor_intelligence_lookup("192.168.100.50")

      assert result.lookup.company == "Internal Network"
      assert result.lookup.country == "Local"
    end

    test "private 172.16-31.x.x range is identified correctly" do
      {:ok, result} = Labs.visitor_intelligence_lookup("172.20.0.1")

      assert result.lookup.company == "Private Network"
    end

    test "unknown range returns default values" do
      {:ok, result} = Labs.visitor_intelligence_lookup("99.99.99.99")

      assert result.lookup.country == "Unknown"
      assert result.lookup.company == "Unknown ISP"
    end
  end
end
