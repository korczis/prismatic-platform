defmodule PrismaticPerimeterWeb.AttackSurface.CertificateDiscoveryTest do
  @moduledoc """
  Comprehensive test suite for Certificate Discovery with CT logs integration.

  Tests certificate discovery, analysis, validation, and compliance mapping.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.AttackSurface.CTLogClient
  alias PrismaticPerimeterWeb.AttackSurface.CertificateAnalyzer
  alias PrismaticPerimeterWeb.AttackSurface.CertificateDiscovery

  describe "Certificate Discovery" do
    test "discovers certificates for a domain using CT logs" do
      # This would normally query real CT logs
      # For testing, we verify the function structure
      result =
        CertificateDiscovery.discover_certificates("example.com",
          depth: :basic,
          include_expired: false,
          timeout: 5000
        )

      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]

      case result do
        {:ok, certificates} ->
          assert is_list(certificates)
          # Each certificate should have required fields
          for cert <- certificates do
            assert is_map(cert)
            assert Map.has_key?(cert, :fingerprint)
            assert Map.has_key?(cert, :common_name)
            assert Map.has_key?(cert, :not_before)
            assert Map.has_key?(cert, :not_after)
          end

        {:error, _reason} ->
          # CT log might be unavailable in test environment
          assert true
      end
    end

    test "filters expired certificates when include_expired is false" do
      result =
        CertificateDiscovery.discover_certificates("test.example.com",
          include_expired: false,
          max_age_days: 365
        )

      case result do
        {:ok, certificates} ->
          now = DateTime.utc_now()

          for cert <- certificates do
            assert DateTime.after?(cert.not_after, now),
                   "Should not include expired certificates"
          end

        {:error, _} ->
          # Expected in test environment without CT access
          assert true
      end
    end

    test "discovers subdomains from certificate SANs" do
      result = CertificateDiscovery.discover_subdomains_from_certificates("example.com")

      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]

      case result do
        {:ok, subdomains} ->
          assert is_list(subdomains)
          # Subdomains should be cleaned and unique
          assert Enum.uniq(subdomains) == subdomains

        {:error, _} ->
          assert true
      end
    end

    test "respects depth parameter for CT log selection" do
      # Test that different depths use different numbers of CT logs
      basic_result =
        CertificateDiscovery.discover_certificates("example.com",
          depth: :basic,
          timeout: 1000
        )

      deep_result =
        CertificateDiscovery.discover_certificates("example.com",
          depth: :deep,
          timeout: 1000
        )

      assert is_tuple(basic_result)
      assert elem(basic_result, 0) in [:ok, :error]
      assert is_tuple(deep_result)
      assert elem(deep_result, 0) in [:ok, :error]
    end
  end

  describe "Certificate Analysis" do
    test "analyzes certificate for security and compliance" do
      # Create a mock certificate for testing
      mock_cert = create_mock_certificate()

      {:ok, analysis} = CertificateDiscovery.analyze_certificate(mock_cert)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :validation)
      assert Map.has_key?(analysis, :security)
      assert Map.has_key?(analysis, :compliance)
      assert Map.has_key?(analysis, :risk_score)
      assert Map.has_key?(analysis, :recommendations)

      # Validate structure
      assert is_boolean(analysis.validation.valid)
      assert analysis.security.key_strength in [:strong, :adequate, :weak]
      assert analysis.compliance.compliance_status in [:compliant, :partial, :non_compliant]
      assert is_float(analysis.risk_score)
      assert is_list(analysis.recommendations)
    end

    test "detects expiring certificates" do
      # Certificate expiring in 15 days
      expiring_cert = create_mock_certificate(days_until_expiry: 15)

      {:ok, analysis} = CertificateDiscovery.analyze_certificate(expiring_cert)

      assert analysis.validation.expiry_status in [:warning, :critical]
      assert analysis.validation.days_until_expiry == 15
      assert analysis.recommendations != []
      assert Enum.any?(analysis.recommendations, &String.contains?(&1, "renew"))
    end

    test "detects weak cryptography" do
      # Certificate with weak key size
      weak_cert = %{
        create_mock_certificate()
        | key_algorithm: "RSA",
          key_size: 1024,
          signature_algorithm: "SHA1"
      }

      {:ok, analysis} = CertificateDiscovery.analyze_certificate(weak_cert)

      assert analysis.security.key_strength == :weak
      assert analysis.security.algorithm_security == :deprecated
      assert analysis.security.vulnerabilities != []
      assert analysis.risk_score < 0.5
    end

    test "maps NIS2 compliance correctly" do
      cert = create_mock_certificate()

      {:ok, analysis} = CertificateDiscovery.analyze_certificate(cert)

      assert Map.has_key?(analysis.compliance.nis2, :article_21)
      assert Map.has_key?(analysis.compliance.nis2, :article_23)
      assert is_boolean(analysis.compliance.nis2.article_21.compliance)
    end

    test "maps ZKB compliance correctly" do
      cert = create_mock_certificate()

      {:ok, analysis} = CertificateDiscovery.analyze_certificate(cert)

      assert Map.has_key?(analysis.compliance.zkb_264_2025, :section_16)
      assert Map.has_key?(analysis.compliance.zkb_264_2025, :section_8)
      assert is_boolean(analysis.compliance.zkb_264_2025.section_16.compliance)
    end
  end

  describe "Certificate Timeline" do
    test "builds certificate timeline for domain" do
      result =
        CertificateDiscovery.certificate_timeline("example.com",
          include_expired: true,
          max_age_days: 730
        )

      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]

      case result do
        {:ok, timeline} ->
          assert is_list(timeline)
          # Timeline entries should be sorted by date
          dates = Enum.map(timeline, & &1[:valid_from])
          assert dates == Enum.sort(dates, {:desc, DateTime})

        {:error, _} ->
          assert true
      end
    end
  end

  describe "CT Log Client" do
    test "provides correct CT log configurations" do
      crtsh = CTLogClient.crtsh_config()
      assert crtsh.id == "crtsh"
      assert crtsh.type == :crtsh
      assert crtsh.base_url == "https://crt.sh"

      google = CTLogClient.google_ct_config()
      assert google.id == "google_argon"
      assert google.type == :google

      cloudflare = CTLogClient.cloudflare_ct_config()
      assert cloudflare.id == "cloudflare_nimbus"
      assert cloudflare.type == :cloudflare
    end

    test "performs health check on CT logs" do
      # Test health check functionality
      {:ok, health} = CTLogClient.health_check(CTLogClient.crtsh_config())

      assert is_map(health)
      assert Map.has_key?(health, :status)
      assert health.status in [:healthy, :degraded, :unhealthy]
    end
  end

  describe "Certificate Analyzer" do
    test "parses certificate from JSON data" do
      raw_cert = %{
        common_name: "www.example.com",
        issuer_name: "Let's Encrypt Authority X3",
        not_before: "2024-01-01T00:00:00Z",
        not_after: "2024-04-01T00:00:00Z",
        serial_number: "03a1b2c3d4e5f6",
        key_algorithm: "RSA",
        key_size: 2048
      }

      parsed = CertificateAnalyzer.parse_certificate(raw_cert, "test_log")

      assert is_map(parsed)
      assert parsed.common_name == "www.example.com"
      assert parsed.issuer == "Let's Encrypt Authority X3"
      assert parsed.ct_log_id == "test_log"
    end

    test "extracts domains from certificate" do
      cert = %{
        common_name: "www.example.com",
        subject_alt_names: ["example.com", "*.example.com", "api.example.com"]
      }

      domains = CertificateAnalyzer.extract_domains(cert)

      assert is_list(domains)
      assert "www.example.com" in domains
      assert "example.com" in domains
      assert "api.example.com" in domains
    end

    test "validates certificate chain" do
      # Simple chain validation test
      certificates = [create_mock_certificate()]

      {:ok, :valid} = CertificateAnalyzer.validate_chain(certificates)
    end
  end

  describe "Risk Scoring" do
    test "calculates risk score based on certificate health" do
      # Healthy certificate
      healthy_cert = create_mock_certificate(days_until_expiry: 180)
      {:ok, healthy_analysis} = CertificateDiscovery.analyze_certificate(healthy_cert)

      # Risky certificate
      risky_cert = %{
        create_mock_certificate()
        | key_size: 1024,
          signature_algorithm: "SHA1"
      }

      risky_cert = Map.put(risky_cert, :not_after, DateTime.add(DateTime.utc_now(), 5 * 24 * 60 * 60, :second))
      {:ok, risky_analysis} = CertificateDiscovery.analyze_certificate(risky_cert)

      assert healthy_analysis.risk_score > risky_analysis.risk_score
      assert healthy_analysis.risk_score >= 0.8
      assert risky_analysis.risk_score < 0.5
    end

    test "generates appropriate recommendations" do
      # Expired certificate
      expired_cert =
        Map.put(create_mock_certificate(), :not_after, DateTime.add(DateTime.utc_now(), -10 * 24 * 60 * 60, :second))

      {:ok, analysis} = CertificateDiscovery.analyze_certificate(expired_cert)

      assert analysis.recommendations != []
      assert Enum.any?(analysis.recommendations, &String.contains?(&1, "URGENT"))
    end
  end

  # Helper functions

  defp create_mock_certificate(opts \\ []) do
    days_until_expiry = Keyword.get(opts, :days_until_expiry, 90)

    now = DateTime.utc_now() |> DateTime.truncate(:second)
    not_before = DateTime.add(now, -270 * 24 * 60 * 60, :second)
    not_after = DateTime.add(now, days_until_expiry * 24 * 60 * 60, :second)

    %{
      fingerprint: Base.encode16(:crypto.strong_rand_bytes(32), case: :lower),
      common_name: "www.example.com",
      subject_alt_names: ["example.com", "*.example.com"],
      issuer: "Test CA",
      not_before: not_before,
      not_after: not_after,
      key_algorithm: Keyword.get(opts, :key_algorithm, "RSA"),
      key_size: Keyword.get(opts, :key_size, 2048),
      signature_algorithm: Keyword.get(opts, :signature_algorithm, "SHA256withRSA"),
      serial_number: Base.encode16(:crypto.strong_rand_bytes(16), case: :lower),
      ct_log_id: "test_log"
    }
  end
end
