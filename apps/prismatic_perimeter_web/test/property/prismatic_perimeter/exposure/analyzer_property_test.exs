defmodule PrismaticPerimeterWeb.Exposure.AnalyzerPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeterWeb.Exposure.Analyzer.

  Tests exposure analysis with valid domain inputs.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeterWeb.Exposure.Analyzer

  # Generator helpers
  defp domain_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 3, max_length: 15), fn name ->
      StreamData.bind(StreamData.member_of(["com", "org", "net"]), fn tld ->
        StreamData.constant("#{String.downcase(name)}.#{tld}")
      end)
    end)
  end

  describe "analyze/2" do
    @tag :property
    property "returns valid result for domain strings" do
      check all(domain <- domain_generator()) do
        result = Analyzer.analyze(domain, [])

        case result do
          {:ok, analysis} ->
            assert is_map(analysis)
            assert Map.has_key?(analysis, :domain) or Map.has_key?(analysis, :ssl_tls)

          {:error, _reason} ->
            assert true
        end
      end
    end
  end

  describe "analyze_ssl/1" do
    @tag :property
    property "returns valid result for domain strings (#2)" do
      check all(domain <- domain_generator()) do
        result = Analyzer.analyze_ssl(domain)

        case result do
          {:ok, ssl_result} -> assert is_map(ssl_result)
          {:error, _reason} -> assert true
        end
      end
    end
  end

  describe "analyze_headers/1" do
    @tag :property
    property "returns valid result for domain strings (#3)" do
      check all(domain <- domain_generator()) do
        result = Analyzer.analyze_headers(domain)

        case result do
          {:ok, headers_result} -> assert is_map(headers_result)
          {:error, _reason} -> assert true
        end
      end
    end
  end

  describe "analyze_dns_email/1" do
    @tag :property
    property "returns valid result for domain strings (#4)" do
      check all(domain <- domain_generator()) do
        result = Analyzer.analyze_dns_email(domain)

        case result do
          {:ok, dns_result} -> assert is_map(dns_result)
          {:error, _reason} -> assert true
        end
      end
    end
  end
end
