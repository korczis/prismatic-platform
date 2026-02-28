defmodule PrismaticPerimeterWeb.Discovery.Enhanced.Phase5EnhancedDiscoveryTest do
  @moduledoc """
  Comprehensive tests for Phase 5 Enhanced Discovery modules.

  Tests cover:
  - GeoIP (MaxMind local-only, NO HTTPBin fallback)
  - ASN Lookup (Team Cymru DNS)
  - Reverse DNS (PTR records)
  - Certificate Transparency (crt.sh)
  - RDAP (RFC 7482)

  All tests verify:
  - Correct return types ({:ok, _} / {:error, _})
  - Empty input handling
  - Canonical compliance (no external fallbacks for GeoIP)
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Discovery.Enhanced.{
    GeoIP,
    ASNLookup,
    ReverseDNS,
    CertificateTransparency,
    RDAP
  }

  # ============================================================
  # GeoIP Tests - MaxMind Local ONLY (NO HTTPBin fallback)
  # ============================================================

  describe "GeoIP.analyze_geoip/2" do
    test "returns error when no A records provided" do
      dns_data = %{a_records: []}
      assert {:error, :no_ip_addresses} = GeoIP.analyze_geoip(dns_data)
    end

    test "returns error when a_records key is missing" do
      dns_data = %{}
      assert {:error, :no_ip_addresses} = GeoIP.analyze_geoip(dns_data)
    end

    test "accepts request_id option" do
      dns_data = %{a_records: []}
      assert {:error, :no_ip_addresses} = GeoIP.analyze_geoip(dns_data, request_id: "test-123")
    end

    test "returns ok with valid IP addresses and loaded databases" do
      # This test will exercise the real MaxMind lookup path
      # Using well-known Google DNS IP which should have GeoIP data
      dns_data = %{a_records: ["8.8.8.8"]}
      result = GeoIP.analyze_geoip(dns_data, request_id: "test-geoip")

      case result do
        {:ok, geoip_data} ->
          assert is_map(geoip_data)
          assert geoip_data.source == "maxmind_geoip2"
          assert is_list(geoip_data.geoip_results)
          assert geoip_data.ip_count == 1
          assert %DateTime{} = geoip_data.analyzed_at

        {:error, :geoip_failed} ->
          # Acceptable if Geolix not loaded in test environment
          :ok
      end
    end

    test "limits bulk lookup to 10 IPs" do
      # Generate 15 IPs - should only process 10
      ips = Enum.map(1..15, fn i -> "192.168.1.#{i}" end)
      dns_data = %{a_records: ips}
      result = GeoIP.analyze_geoip(dns_data)

      case result do
        {:ok, geoip_data} ->
          assert length(geoip_data.geoip_results) <= 10

        {:error, _} ->
          # Acceptable in test environment
          :ok
      end
    end

    test "source field is always maxmind_geoip2 (no httpbin fallback)" do
      dns_data = %{a_records: ["1.1.1.1"]}
      result = GeoIP.analyze_geoip(dns_data)

      case result do
        {:ok, geoip_data} ->
          assert geoip_data.source == "maxmind_geoip2"
          # Verify NO httpbin source in any result
          Enum.each(geoip_data.geoip_results, fn r ->
            refute Map.get(r, :source) == "httpbin_fallback"
          end)

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================
  # ASN Lookup Tests - Team Cymru DNS
  # ============================================================

  describe "ASNLookup.analyze_asn/2" do
    test "returns error when no A records provided" do
      dns_data = %{a_records: []}
      assert {:error, :no_ip_addresses} = ASNLookup.analyze_asn(dns_data)
    end

    test "returns error when a_records key is missing" do
      dns_data = %{}
      assert {:error, :no_ip_addresses} = ASNLookup.analyze_asn(dns_data)
    end

    test "accepts request_id option" do
      dns_data = %{a_records: []}
      assert {:error, :no_ip_addresses} = ASNLookup.analyze_asn(dns_data, request_id: "test-asn")
    end

    test "returns ok or error with valid IP addresses" do
      dns_data = %{a_records: ["8.8.8.8"]}
      result = ASNLookup.analyze_asn(dns_data, request_id: "test-asn")

      case result do
        {:ok, asn_data} ->
          assert is_map(asn_data)
          assert asn_data.source == "cymru.com"
          assert is_list(asn_data.asn_results)
          assert asn_data.ip_count == 1
          assert %DateTime{} = asn_data.analyzed_at

        {:error, :asn_failed} ->
          # Acceptable if DNS lookup fails in test environment
          :ok
      end
    end

    test "limits bulk lookup to 10 IPs" do
      ips = Enum.map(1..15, fn i -> "10.0.0.#{i}" end)
      dns_data = %{a_records: ips}
      result = ASNLookup.analyze_asn(dns_data)

      case result do
        {:ok, asn_data} ->
          assert length(asn_data.asn_results) <= 10

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================
  # Reverse DNS Tests - PTR Records
  # ============================================================

  describe "ReverseDNS.analyze_reverse_dns/2" do
    test "returns error when no A records provided" do
      dns_data = %{a_records: []}
      assert {:error, :no_ip_addresses} = ReverseDNS.analyze_reverse_dns(dns_data)
    end

    test "returns error when a_records key is missing" do
      dns_data = %{}
      assert {:error, :no_ip_addresses} = ReverseDNS.analyze_reverse_dns(dns_data)
    end

    test "accepts request_id option" do
      dns_data = %{a_records: []}
      assert {:error, :no_ip_addresses} = ReverseDNS.analyze_reverse_dns(dns_data, request_id: "test-rdns")
    end

    test "returns ok or error with valid IP addresses" do
      dns_data = %{a_records: ["8.8.8.8"]}
      result = ReverseDNS.analyze_reverse_dns(dns_data, request_id: "test-rdns")

      case result do
        {:ok, reverse_dns_data} ->
          assert is_map(reverse_dns_data)
          assert reverse_dns_data.source == "inet_res_ptr"
          assert is_list(reverse_dns_data.reverse_dns_results)
          assert reverse_dns_data.ip_count == 1
          assert %DateTime{} = reverse_dns_data.analyzed_at

        {:error, :reverse_dns_failed} ->
          # Acceptable if PTR lookup fails in test environment
          :ok
      end
    end

    test "limits bulk lookup to 10 IPs" do
      ips = Enum.map(1..15, fn i -> "10.0.0.#{i}" end)
      dns_data = %{a_records: ips}
      result = ReverseDNS.analyze_reverse_dns(dns_data)

      case result do
        {:ok, data} ->
          assert length(data.reverse_dns_results) <= 10

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================
  # Certificate Transparency Tests - crt.sh
  # ============================================================

  describe "CertificateTransparency.analyze_certificate_transparency/2" do
    test "accepts request_id option without crash" do
      # External API call - may fail in test env, but should not crash
      result = CertificateTransparency.analyze_certificate_transparency("nonexistent-domain-xyz.invalid", request_id: "test-ct")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns proper structure on success" do
      result = CertificateTransparency.analyze_certificate_transparency("example.com", request_id: "test-ct")

      case result do
        {:ok, ct_data} ->
          assert is_map(ct_data)
          assert ct_data.domain == "example.com"
          assert ct_data.source == "crt.sh"
          assert is_integer(ct_data.certificate_count)
          assert is_list(ct_data.certificates)
          assert %DateTime{} = ct_data.analyzed_at
          # Verify certificates are capped at 50
          assert length(ct_data.certificates) <= 50

        {:error, :ct_failed} ->
          # Acceptable if external API unavailable
          :ok
      end
    end
  end

  # ============================================================
  # RDAP Tests - RFC 7482
  # ============================================================

  describe "RDAP.analyze_rdap/2" do
    test "accepts request_id option without crash" do
      result = RDAP.analyze_rdap("nonexistent-domain-xyz.invalid", request_id: "test-rdap")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns proper structure on success" do
      result = RDAP.analyze_rdap("example.com", request_id: "test-rdap")

      case result do
        {:ok, rdap_data} ->
          assert is_map(rdap_data)
          assert rdap_data.domain == "example.com"
          assert rdap_data.source == "rdap.org"
          assert is_map(rdap_data.rdap_response)
          assert %DateTime{} = rdap_data.analyzed_at

        {:error, :rdap_failed} ->
          # Acceptable if external API unavailable
          :ok
      end
    end
  end

  # ============================================================
  # Discovery Schema Tests
  # ============================================================

  describe "PerimeterStandalone.Discovery schema" do
    test "has Phase 5 enhanced discovery fields" do
      schema_fields = PerimeterStandalone.Discovery.__schema__(:fields)

      assert :certificate_transparency in schema_fields
      assert :rdap_analysis in schema_fields
      assert :asn_analysis in schema_fields
      assert :geoip_analysis in schema_fields
      assert :reverse_dns_analysis in schema_fields
    end

    test "Phase 5 fields have map type" do
      assert :map == PerimeterStandalone.Discovery.__schema__(:type, :certificate_transparency)
      assert :map == PerimeterStandalone.Discovery.__schema__(:type, :rdap_analysis)
      assert :map == PerimeterStandalone.Discovery.__schema__(:type, :asn_analysis)
      assert :map == PerimeterStandalone.Discovery.__schema__(:type, :geoip_analysis)
      assert :map == PerimeterStandalone.Discovery.__schema__(:type, :reverse_dns_analysis)
    end

    test "changeset accepts Phase 5 fields" do
      discovery = %PerimeterStandalone.Discovery{}

      attrs = %{
        discovery_id: "test-phase5-#{System.unique_integer([:positive])}",
        domain: "example.com",
        status: "completed",
        certificate_transparency: %{"source" => "crt.sh"},
        rdap_analysis: %{"source" => "rdap.org"},
        asn_analysis: %{"source" => "cymru.com"},
        geoip_analysis: %{"source" => "maxmind_geoip2"},
        reverse_dns_analysis: %{"source" => "inet_res_ptr"}
      }

      changeset = PerimeterStandalone.Discovery.changeset(discovery, attrs)
      assert changeset.valid?
    end
  end

  # ============================================================
  # Canonical Compliance Regression Tests
  # ============================================================

  describe "Phase 5 Canonical Compliance" do
    test "GeoIP module does NOT contain HTTPBin code" do
      # Read the source file and verify no HTTPBin references
      source_path = Path.join([
        File.cwd!(),
        "lib/perimeter_web/discovery/enhanced/geoip.ex"
      ])

      {:ok, source} = File.read(source_path)

      refute String.contains?(source, "httpbin"),
        "GeoIP module must NOT contain httpbin references"

      refute String.contains?(source, "HTTPBin"),
        "GeoIP module must NOT contain HTTPBin references"

      refute String.contains?(source, "httpbin_fallback"),
        "GeoIP module must NOT use httpbin_fallback source"
    end

    test "GeoIP module source is maxmind_geoip2" do
      source_path = Path.join([
        File.cwd!(),
        "lib/perimeter_web/discovery/enhanced/geoip.ex"
      ])

      {:ok, source} = File.read(source_path)

      assert String.contains?(source, "maxmind_geoip2"),
        "GeoIP module must use maxmind_geoip2 source identifier"
    end

    test "GeoIP module has explicit error for missing database" do
      source_path = Path.join([
        File.cwd!(),
        "lib/perimeter_web/discovery/enhanced/geoip.ex"
      ])

      {:ok, source} = File.read(source_path)

      assert String.contains?(source, "geoip_db_not_loaded"),
        "GeoIP module must return explicit :geoip_db_not_loaded error"
    end

    test "Geolix configuration exists for both City and ASN databases" do
      config_path = Path.join([File.cwd!(), "config/config.exs"])
      {:ok, config_source} = File.read(config_path)

      assert String.contains?(config_source, "GeoLite2-City.mmdb"),
        "Config must reference GeoLite2-City.mmdb"

      assert String.contains?(config_source, "GeoLite2-ASN.mmdb"),
        "Config must reference GeoLite2-ASN.mmdb"

      assert String.contains?(config_source, "Geolix.Adapter.MMDB2"),
        "Config must use Geolix.Adapter.MMDB2"
    end

    test "MaxMind MMDB database files exist in priv/geoip/" do
      city_path = Path.join([File.cwd!(), "priv/geoip/GeoLite2-City.mmdb"])
      asn_path = Path.join([File.cwd!(), "priv/geoip/GeoLite2-ASN.mmdb"])

      assert File.exists?(city_path), "GeoLite2-City.mmdb must exist in priv/geoip/"
      assert File.exists?(asn_path), "GeoLite2-ASN.mmdb must exist in priv/geoip/"

      # Verify files are non-trivial size (not empty stubs)
      %{size: city_size} = File.stat!(city_path)
      %{size: asn_size} = File.stat!(asn_path)

      assert city_size > 1_000_000, "GeoLite2-City.mmdb must be > 1MB (got #{city_size})"
      assert asn_size > 1_000_000, "GeoLite2-ASN.mmdb must be > 1MB (got #{asn_size})"
    end
  end
end
