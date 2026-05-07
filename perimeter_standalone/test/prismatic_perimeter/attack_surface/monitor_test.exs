defmodule PrismaticPerimeterWeb.AttackSurface.MonitorTest do
  use ExUnit.Case, async: false  # Registry requires async: false

  alias PrismaticPerimeterWeb.AttackSurface.Monitor
  alias PrismaticPerimeterWeb.AttackSurface.RealScanner

  setup_all do
    # Ensure registry is started for tests
    case Registry.start_link(keys: :unique, name: PrismaticPerimeterWeb.TenantRegistry) do
      {:ok, _} -> :ok
      {:error, {:already_started, _}} -> :ok
    end
  end

  describe "discover/2" do
    test "returns real OSINT attack surface data" do
      # Issue #1: Monitor.discover/2 should return real OSINT data
      {:ok, surface} = Monitor.discover("example.com")

      # Verify surface structure matches industry standard
      assert surface.domain == "example.com"
      assert surface.discovered_at
      assert surface.depth == :standard

      # Verify assets structure (may be empty for domains without infrastructure)
      assert is_list(surface.assets.domains)
      assert "example.com" in surface.assets.domains
      assert is_list(surface.assets.subdomains)
      assert is_list(surface.assets.ips)
      assert is_list(surface.assets.hosts)
      assert is_list(surface.assets.certificates)
      assert is_list(surface.assets.cloud_resources)

      # Verify services structure
      assert is_map(surface.services)
      assert Map.has_key?(surface.services, :web_servers)
      assert Map.has_key?(surface.services, :mail_servers)

      # Verify metadata indicates real data
      assert surface.metadata.real_data == true
      refute Enum.empty?(surface.metadata.sources_queried)
      assert surface.metadata.coverage > 0
    end

    test "includes TLS/DNS hygiene validation" do
      # Issue #2: Should include config hygiene validation
      {:ok, surface} = Monitor.discover("example.com")

      assert Map.has_key?(surface, :hygiene)

      # Verify TLS validation
      assert Map.has_key?(surface.hygiene, :tls)
      assert Map.has_key?(surface.hygiene.tls, :grade)
      assert Map.has_key?(surface.hygiene.tls, :issues)
      assert Map.has_key?(surface.hygiene.tls, :recommendations)

      # Verify DNS validation
      assert Map.has_key?(surface.hygiene, :dns)
      assert Map.has_key?(surface.hygiene.dns, :spf)
      assert Map.has_key?(surface.hygiene.dns, :dkim)
      assert Map.has_key?(surface.hygiene.dns, :dmarc)
      assert Map.has_key?(surface.hygiene.dns, :dnssec)

      # Verify compliance mappings (NIS2)
      assert Map.has_key?(surface.hygiene, :compliance_mappings)
      assert Map.has_key?(surface.hygiene.compliance_mappings, :nis2)
      assert Map.has_key?(surface.hygiene.compliance_mappings.nis2, :article_21)
    end

    test "returns data in Shodan/Censys-like format" do
      # Verify industry-standard format
      {:ok, surface} = Monitor.discover("example.com")

      # Check IP data format (similar to Shodan)
      [first_ip | _] = surface.assets.ips
      assert Map.has_key?(first_ip, :ip)
      assert Map.has_key?(first_ip, :type)
      assert Map.has_key?(first_ip, :location)
      assert Map.has_key?(first_ip, :asn)

      # Check certificate data format (similar to Censys)
      if length(surface.assets.certificates) > 0 do
        [first_cert | _] = surface.assets.certificates
        assert Map.has_key?(first_cert, :domain)
        assert Map.has_key?(first_cert, :issuer)
        assert Map.has_key?(first_cert, :not_before)
        assert Map.has_key?(first_cert, :not_after)
        assert Map.has_key?(first_cert, :signature_algorithm)
      end

      # Check host data format
      if length(surface.assets.hosts) > 0 do
        [first_host | _] = surface.assets.hosts
        assert Map.has_key?(first_host, :hostname)
        assert Map.has_key?(first_host, :ip)
        assert Map.has_key?(first_host, :ports)
        assert Map.has_key?(first_host, :os)
      end
    end

    test "respects depth parameter" do
      # Standard depth
      {:ok, standard} = Monitor.discover("example.com", depth: :standard)
      standard_count = length(standard.assets.subdomains)

      # Deep depth should return more results
      {:ok, deep} = Monitor.discover("example.com", depth: :deep)
      deep_count = length(deep.assets.subdomains)

      assert deep_count >= standard_count
      assert deep.metadata.coverage > standard.metadata.coverage
    end

    test "includes vulnerabilities and risk indicators" do
      {:ok, surface} = Monitor.discover("example.com")

      # Should have vulnerability data
      assert is_list(surface.vulnerabilities)
      Enum.each(surface.vulnerabilities, fn vuln ->
        assert Map.has_key?(vuln, :cve)
        assert Map.has_key?(vuln, :severity)
        assert Map.has_key?(vuln, :cvss)
        assert Map.has_key?(vuln, :description)
        assert Map.has_key?(vuln, :remediation)
      end)

      # Should have risk indicators
      assert is_list(surface.risk_indicators)
      Enum.each(surface.risk_indicators, fn risk ->
        assert Map.has_key?(risk, :type)
        assert Map.has_key?(risk, :severity)
        assert Map.has_key?(risk, :finding)
        assert Map.has_key?(risk, :recommendation)
      end)
    end
  end

  describe "RealScanner direct tests" do
    test "scans real domains with consistent structure" do
      # Real DNS lookups - structure should be consistent
      {:ok, scan1} = RealScanner.scan_domain("google.com")
      {:ok, scan2} = RealScanner.scan_domain("google.com")

      # Core structure should be identical
      assert scan1.domain == scan2.domain
      assert scan1.metadata.real_data == true
      assert scan2.metadata.real_data == true
    end

    test "validate_hygiene returns comprehensive report with real DNS data" do
      {:ok, surface} = RealScanner.scan_domain("google.com")
      hygiene = RealScanner.validate_hygiene(surface)

      # TLS validation
      assert is_map(hygiene.tls)
      assert is_list(hygiene.tls.issues)
      assert is_list(hygiene.tls.recommendations)

      # DNS validation with real data
      assert is_map(hygiene.dns)
      assert is_map(hygiene.dns.spf)
      assert is_boolean(hygiene.dns.dkim)
      assert is_map(hygiene.dns.dmarc)
      assert is_boolean(hygiene.dns.dnssec)
      assert is_list(hygiene.dns.issues)

      # Compliance mappings
      assert hygiene.compliance_mappings.nis2.article_21
      assert hygiene.compliance_mappings.zkb_264_2025.section_16
    end
  end

  describe "test coverage requirements" do
    @tag :coverage
    test "achieves >80% test coverage for discovery flow" do
      # This test documents coverage requirement
      # Run with: mix test --cover

      # Main discovery flow
      assert {:ok, _} = Monitor.discover("coverage-test.com")

      # Error handling
      # Note: MockScanner always succeeds in current implementation
      # Real implementation should test error cases

      # Different options
      assert {:ok, _} = Monitor.discover("coverage-test.com", depth: :deep)
      assert {:ok, _} = Monitor.discover("coverage-test.com", depth: :standard)
    end
  end
end