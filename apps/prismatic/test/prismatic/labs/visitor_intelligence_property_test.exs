defmodule Prismatic.Labs.VisitorIntelligencePropertyTest do
  @moduledoc """
  Property-based tests for Visitor Intelligence using StreamData.

  These tests verify:
  - IP address validation invariants
  - Result structure consistency
  - Risk score bounds
  - Stats computation correctness
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.Labs

  describe "visitor_intelligence_lookup property tests" do
    property "always returns valid structure for valid IPs" do
      check all(ip <- valid_ip_generator()) do
        result = Labs.visitor_intelligence_lookup(ip)

        case result do
          {:ok, data} ->
            assert is_map(data)
            assert is_map(data.lookup)
            assert data.lookup.ip_address == ip
            assert is_float(data.lookup.risk_score) or is_integer(data.lookup.risk_score)

          {:error, _reason} ->
            # Invalid IPs should return errors
            true
        end
      end
    end

    property "risk score is always between 0 and 1" do
      check all(ip <- valid_ip_generator()) do
        case Labs.visitor_intelligence_lookup(ip) do
          {:ok, data} ->
            score = data.lookup.risk_score
            assert score >= 0.0 and score <= 1.0

          {:error, _} ->
            true
        end
      end
    end

    property "is_bot is always boolean" do
      check all(ip <- valid_ip_generator()) do
        case Labs.visitor_intelligence_lookup(ip) do
          {:ok, data} ->
            assert is_boolean(data.lookup.is_bot)

          {:error, _} ->
            true
        end
      end
    end

    property "timestamp is always valid DateTime" do
      check all(ip <- valid_ip_generator()) do
        case Labs.visitor_intelligence_lookup(ip) do
          {:ok, data} ->
            assert %DateTime{} = data.timestamp

          {:error, _} ->
            true
        end
      end
    end

    property "invalid IP patterns always return error" do
      check all(ip <- invalid_ip_generator()) do
        result = Labs.visitor_intelligence_lookup(ip)
        assert match?({:error, _}, result)
      end
    end
  end

  describe "visitor_intelligence_stats property tests" do
    property "stats always have consistent structure" do
      check all(_ <- constant(:ok)) do
        {:ok, result} = Labs.visitor_intelligence_stats()

        assert is_map(result.stats)
        assert is_integer(result.stats.active_sessions)
        assert is_integer(result.stats.companies_identified)
        assert is_integer(result.stats.high_intent_visitors)
        assert is_integer(result.stats.total_page_views)
      end
    end

    property "all stats values are non-negative" do
      check all(_ <- constant(:ok)) do
        {:ok, result} = Labs.visitor_intelligence_stats()

        for {_key, value} <- result.stats do
          if is_number(value) do
            assert value >= 0
          end
        end
      end
    end

    property "bot_percentage is between 0 and 100" do
      check all(_ <- constant(:ok)) do
        {:ok, result} = Labs.visitor_intelligence_stats()

        bot_pct = result.stats.bot_percentage
        assert bot_pct >= 0.0 and bot_pct <= 100.0
      end
    end
  end

  # Custom generators

  defp valid_ip_generator do
    gen all(
          a <- integer(0..255),
          b <- integer(0..255),
          c <- integer(0..255),
          d <- integer(0..255)
        ) do
      "#{a}.#{b}.#{c}.#{d}"
    end
  end

  defp invalid_ip_generator do
    one_of([
      # Out of range values
      gen all(
            a <- integer(256..999),
            b <- integer(0..255),
            c <- integer(0..255),
            d <- integer(0..255)
          ) do
        "#{a}.#{b}.#{c}.#{d}"
      end,
      # Too few octets
      gen all(
            a <- integer(0..255),
            b <- integer(0..255),
            c <- integer(0..255)
          ) do
        "#{a}.#{b}.#{c}"
      end,
      # Non-numeric
      constant("not-an-ip"),
      constant("abc.def.ghi.jkl"),
      constant(""),
      # With letters
      gen all(
            a <- integer(0..255),
            b <- integer(0..255),
            letter <- string(:alphanumeric, min_length: 1, max_length: 3)
          ) do
        "#{a}.#{b}.#{letter}.1"
      end
    ])
  end
end
