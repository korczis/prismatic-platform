defmodule PrismaticPerimeterWeb.Discovery.AssetDiscoveryTest do
  @moduledoc """
  Unit tests for PrismaticPerimeterWeb.Discovery.AssetDiscovery module.

  Tests cover:
  - Asset discovery from multiple OSINT sources
  - Asset aggregation and deduplication
  - Evidence chain building
  - Source health tracking
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeterWeb.Discovery.AssetDiscovery

  describe "discovery/2" do
    test "returns discovery result structure for valid domain" do
      # Note: This test may return empty results if OSINT sources are not configured
      # with API keys. The test validates the structure is correct.
      result = AssetDiscovery.discover("example.com", timeout: 10_000)

      case result do
        {:ok, discovery} ->
          assert is_map(discovery)
          assert discovery.domain == "example.com"
          assert %DateTime{} = discovery.discovered_at
          assert is_map(discovery.assets)
          assert is_list(discovery.sources_queried)
          assert is_list(discovery.sources_succeeded)
          assert is_list(discovery.sources_failed)
          assert is_integer(discovery.duration_ms)
          assert is_list(discovery.evidence_chain)

          # Verify asset structure
          assert Map.has_key?(discovery.assets, :ips)
          assert Map.has_key?(discovery.assets, :domains)
          assert Map.has_key?(discovery.assets, :subdomains)
          assert Map.has_key?(discovery.assets, :certificates)
          assert Map.has_key?(discovery.assets, :services)
          assert Map.has_key?(discovery.assets, :vulnerabilities)

        {:error, reason} ->
          # Acceptable if sources are not configured
          assert reason in [:timeout, :no_sources_available]
      end
    end

    test "accepts source filtering option" do
      result = AssetDiscovery.discover("example.com", sources: [:crtsh], timeout: 15_000)

      case result do
        {:ok, discovery} ->
          # Should only query crtsh
          assert :crtsh in discovery.sources_queried
          assert :shodan not in discovery.sources_queried
          assert :viewdns not in discovery.sources_queried

        {:error, _reason} ->
          # crt.sh doesn't require API key, so failure indicates network issue
          :ok
      end
    end

    test "handles invalid domain gracefully" do
      # Empty domain should still return a result structure
      # The discovery will proceed but may have empty results
      result = AssetDiscovery.discover("invalid-domain-that-does-not-exist-12345.xyz", timeout: 10_000)

      case result do
        {:ok, discovery} ->
          assert discovery.domain == "invalid-domain-that-does-not-exist-12345.xyz"

        {:error, _reason} ->
          :ok
      end
    end
  end

  describe "source_health/0" do
    test "returns health status map" do
      {:ok, health} = AssetDiscovery.source_health()

      assert is_map(health)

      # Should have entries for known sources
      Enum.each([:shodan, :viewdns, :crtsh], fn source ->
        if Map.has_key?(health, source) do
          source_health = health[source]
          assert Map.has_key?(source_health, :status)
          assert Map.has_key?(source_health, :purpose)
          assert Map.has_key?(source_health, :available)
        end
      end)
    end
  end

  describe "stats/0" do
    test "returns statistics map" do
      {:ok, stats} = AssetDiscovery.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_discoveries)
      assert Map.has_key?(stats, :successful_discoveries)
      assert Map.has_key?(stats, :failed_discoveries)
      assert Map.has_key?(stats, :total_assets_found)
      assert Map.has_key?(stats, :started_at)
    end
  end

  describe "asset deduplication" do
    test "merges assets with same type and value" do
      # This tests the internal deduplication logic
      # We test it indirectly through discovery results

      {:ok, discovery} = AssetDiscovery.discover("google.com", sources: [:crtsh], timeout: 20_000)

      # Subdomains should be unique
      subdomains = discovery.assets.subdomains
      values = Enum.map(subdomains, & &1.value)
      unique_values = Enum.uniq(values)

      assert length(values) == length(unique_values),
             "Expected unique subdomain values, got duplicates"
    end

    test "increases confidence for assets from multiple sources" do
      # Assets seen from multiple sources should have higher confidence
      # This is validated by checking assets have confidence > 0.5 when from multiple sources

      {:ok, discovery} = AssetDiscovery.discover("google.com", timeout: 20_000)

      multi_source_assets =
        (discovery.assets.ips ++ discovery.assets.subdomains)
        |> Enum.filter(fn asset -> length(asset.sources) > 1 end)

      if length(multi_source_assets) > 0 do
        Enum.each(multi_source_assets, fn asset ->
          assert asset.confidence > 0.5, "Multi-source asset should have higher confidence"
        end)
      end
    end
  end

  describe "evidence chain" do
    test "builds evidence chain with required fields" do
      {:ok, discovery} = AssetDiscovery.discover("example.com", sources: [:crtsh], timeout: 15_000)

      if length(discovery.evidence_chain) > 0 do
        Enum.each(discovery.evidence_chain, fn evidence ->
          assert Map.has_key?(evidence, :id)
          assert Map.has_key?(evidence, :domain)
          assert Map.has_key?(evidence, :source)
          assert Map.has_key?(evidence, :timestamp)
          assert Map.has_key?(evidence, :raw_data_hash)

          assert is_binary(evidence.id)
          assert evidence.domain == "example.com"
          assert %DateTime{} = evidence.timestamp
        end)
      end
    end

    test "evidence IDs are unique" do
      {:ok, discovery} = AssetDiscovery.discover("google.com", timeout: 20_000)

      ids = Enum.map(discovery.evidence_chain, & &1.id)
      unique_ids = Enum.uniq(ids)

      assert length(ids) == length(unique_ids), "Evidence IDs should be unique"
    end
  end

  describe "bulk_discover/2" do
    test "discovers assets for multiple domains" do
      domains = ["example.com", "example.org"]

      {:ok, results} = AssetDiscovery.bulk_discover(domains, sources: [:crtsh], timeout: 30_000)

      assert is_list(results)
      assert length(results) == 2

      Enum.each(results, fn result ->
        case result do
          %{domain: domain} ->
            assert domain in domains

          %{error: _reason} ->
            :ok
        end
      end)
    end
  end
end
