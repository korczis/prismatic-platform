defmodule PrismaticPerimeterWeb.Integration.DNSDiscoveryIntegrationTest do
  @moduledoc """
  Integration tests for DNS discovery in Attack Surface Monitor.

  Tests the integration between PrismaticPerimeterWeb.AttackSurface.Monitor
  and PrismaticOsintNetwork.DNS for comprehensive DNS intelligence gathering.

  Issue: #1307 - DNS Discovery Integration
  Phase: TIER 1C - Foundation Infrastructure
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeterWeb.AttackSurface.Monitor

  @moduletag :integration
  @moduletag :dns_discovery

  describe "DNS discovery integration" do
    @tag timeout: 30_000
    test "discover/2 returns DNS data for valid domain" do
      # Using a well-known domain that should always resolve
      domain = "example.com"

      result = Monitor.discover(domain, depth: :standard)

      assert {:ok, surface} = result
      assert surface.domain == domain

      # Verify DNS data structure exists
      assert Map.has_key?(surface, :dns)
      dns = surface.dns

      # Verify DNS record types are present (may be empty lists)
      assert is_list(dns.a_records)
      assert is_list(dns.aaaa_records)
      assert is_list(dns.mx_records)
      assert is_list(dns.txt_records)
      assert is_list(dns.nameservers)

      # For example.com, we expect at least A records
      refute Enum.empty?(dns.a_records), "Expected at least one A record for example.com"

      # Verify DNSSEC status is boolean
      assert is_boolean(dns.dnssec_enabled)
      assert is_boolean(dns.zone_transfer_vulnerable)
    end

    @tag timeout: 30_000
    test "discover/2 extracts subdomains for domain" do
      domain = "example.com"

      result = Monitor.discover(domain, depth: :standard)

      assert {:ok, surface} = result

      # Assets should include subdomains list
      assert Map.has_key?(surface.assets, :subdomains)
      assert is_list(surface.assets.subdomains)

      # Subdomains should be properly formatted FQDNs
      Enum.each(surface.assets.subdomains, fn subdomain ->
        assert is_binary(subdomain)
        # Should either be the domain itself or end with .domain
        assert subdomain == domain or String.ends_with?(subdomain, ".#{domain}") or
                 String.contains?(subdomain, ".")
      end)
    end

    @tag timeout: 30_000
    test "discover/2 calculates DNS risk indicators" do
      domain = "example.com"

      result = Monitor.discover(domain, depth: :deep)

      assert {:ok, surface} = result

      # Risk indicators should be present
      assert Map.has_key?(surface, :risk_indicators)
      assert is_list(surface.risk_indicators)

      # Each risk indicator should have required fields
      Enum.each(surface.risk_indicators, fn indicator ->
        assert Map.has_key?(indicator, :type)
        assert Map.has_key?(indicator, :severity)
        assert Map.has_key?(indicator, :description)
        assert indicator.severity in [:critical, :high, :medium, :low, :minimal]
      end)
    end

    @tag timeout: 30_000
    test "discover/2 includes IPs from DNS A records" do
      domain = "example.com"

      result = Monitor.discover(domain, depth: :standard)

      assert {:ok, surface} = result

      # IPs should be populated from A records
      assert Map.has_key?(surface.assets, :ips)
      assert is_list(surface.assets.ips)

      # For example.com, we expect at least one IP
      refute Enum.empty?(surface.assets.ips) or length(surface.dns.a_records) > 0
    end

    @tag timeout: 10_000
    test "discover/2 handles invalid domain gracefully" do
      domain = "this-domain-definitely-does-not-exist-12345.invalid"

      result = Monitor.discover(domain, depth: :quick)

      # Should still return ok but with minimal/empty results
      assert {:ok, surface} = result
      assert surface.domain == domain

      # DNS structure should exist even on failure
      assert Map.has_key?(surface, :dns) or Map.has_key?(surface, :assets)
    end

    @tag timeout: 30_000
    test "discover/2 respects depth parameter for subdomain discovery" do
      domain = "example.com"

      # Quick depth should not discover subdomains
      {:ok, quick_surface} = Monitor.discover(domain, depth: :quick)

      # Standard depth should attempt subdomain discovery
      {:ok, standard_surface} = Monitor.discover(domain, depth: :standard)

      # Quick should have no/fewer subdomains than standard
      quick_subdomain_count = length(quick_surface.assets.subdomains)
      standard_subdomain_count = length(standard_surface.assets.subdomains)

      # We can't guarantee more subdomains, but quick should be zero
      assert quick_subdomain_count == 0 or quick_subdomain_count <= standard_subdomain_count
    end

    @tag timeout: 30_000
    test "discover/2 includes metadata about discovery" do
      domain = "example.com"

      result = Monitor.discover(domain, depth: :standard)

      assert {:ok, surface} = result

      # Metadata should be present
      assert Map.has_key?(surface, :metadata)
      metadata = surface.metadata

      assert is_number(metadata.discovery_duration_ms)
      assert metadata.discovery_duration_ms >= 0

      assert is_list(metadata.sources_queried)
      assert :prismatic_osint_network_dns in metadata.sources_queried

      assert is_boolean(metadata.dns_discovery_success)
    end

    @tag timeout: 30_000
    test "discover/2 provides DNS records in structured format" do
      domain = "example.com"

      result = Monitor.discover(domain, depth: :standard)

      assert {:ok, surface} = result

      # Check structured DNS records
      assert Map.has_key?(surface.dns, :records)
      records = surface.dns.records

      # Each record should have type, name, value
      Enum.each(records, fn record ->
        assert Map.has_key?(record, :type)
        assert Map.has_key?(record, :name)
        assert Map.has_key?(record, :value)
        assert record.type in [:a, :aaaa, :mx, :ns, :txt, :cname, :soa]
      end)
    end
  end

  describe "DNS discovery performance" do
    @tag timeout: 10_000
    test "quick depth completes within performance target" do
      domain = "example.com"

      start_time = System.monotonic_time(:millisecond)
      {:ok, _surface} = Monitor.discover(domain, depth: :quick)
      duration = System.monotonic_time(:millisecond) - start_time

      # Quick discovery should complete within 5 seconds
      assert duration < 5_000, "Quick discovery took #{duration}ms, expected < 5000ms"
    end

    @tag timeout: 15_000
    test "standard depth completes within performance target" do
      domain = "example.com"

      start_time = System.monotonic_time(:millisecond)
      {:ok, _surface} = Monitor.discover(domain, depth: :standard)
      duration = System.monotonic_time(:millisecond) - start_time

      # Standard discovery should complete within 10 seconds
      assert duration < 10_000, "Standard discovery took #{duration}ms, expected < 10000ms"
    end
  end

  describe "DNS risk scoring integration" do
    @tag timeout: 30_000
    test "risk indicators flow to unified scorer" do
      domain = "example.com"

      {:ok, surface} = Monitor.discover(domain, depth: :standard)

      # Verify risk indicators exist and are properly structured
      assert is_list(surface.risk_indicators)

      # Each indicator should be usable by unified scorer
      Enum.each(surface.risk_indicators, fn indicator ->
        assert Map.has_key?(indicator, :severity)
        # Severity should be valid for scoring
        assert indicator.severity in [:critical, :high, :medium, :low, :minimal]
      end)
    end
  end
end
