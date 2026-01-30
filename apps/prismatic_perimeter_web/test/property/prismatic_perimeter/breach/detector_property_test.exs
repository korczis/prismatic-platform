defmodule PrismaticPerimeterWeb.Breach.DetectorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeterWeb.Breach.Detector.

  Tests breach detection functionality with valid domain strings.
  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticPerimeterWeb.Breach.Detector

  # Generator for valid domain strings
  defp domain_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 1, max_length: 20), fn name ->
      StreamData.bind(StreamData.member_of(["com", "org", "net", "io", "cz"]), fn tld ->
        StreamData.constant("#{name}.#{tld}")
      end)
    end)
  end

  describe "detect/2" do
    @tag :property
    property "returns {:ok, map} or {:error, term} for valid domain strings" do
      check all domain <- domain_generator() do
        result = Detector.detect(domain, [])

        case result do
          {:ok, detection} ->
            assert is_map(detection)
            assert Map.has_key?(detection, :domain)
            assert Map.has_key?(detection, :timestamp)
            assert Map.has_key?(detection, :breach_summary)
            assert detection.domain == domain

          {:error, _reason} ->
            assert true
        end
      end
    end

    @tag :property
    property "returns error for invalid domain types" do
      check all invalid <- StreamData.one_of([
                   StreamData.integer(),
                   StreamData.atom(:alphanumeric),
                   StreamData.list_of(StreamData.integer())
                 ]) do
        result = Detector.detect(invalid, [])

        assert match?({:error, {:invalid_domain, _}}, result)
      end
    end
  end

  describe "has_breaches?/1" do
    @tag :property
    property "returns boolean for valid domains" do
      check all domain <- domain_generator() do
        result = Detector.has_breaches?(domain)
        assert is_boolean(result)
      end
    end
  end

  describe "breach_count/1" do
    @tag :property
    property "returns non-negative integer for valid domains" do
      check all domain <- domain_generator() do
        result = Detector.breach_count(domain)
        assert is_integer(result)
        assert result >= 0
      end
    end
  end
end
