defmodule PrismaticPerimeterWeb.AttackSurface.CertificateAnalyzerTest do
  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.AttackSurface.CertificateAnalyzer

  # Real self-signed X.509 certificate generated for this test suite via:
  #
  #   openssl req -x509 -newkey rsa:2048 -nodes -keyout test.key -out test.crt \
  #     -days 3650 -subj "/CN=test.prismatic.local" \
  #     -addext "subjectAltName=DNS:test.prismatic.local,DNS:www.test.prismatic.local"
  #
  # Subject/Issuer CN: test.prismatic.local
  # SANs: test.prismatic.local, www.test.prismatic.local
  # Key: RSA 2048-bit, signature: sha256WithRSAEncryption
  @cert_pem """
  -----BEGIN CERTIFICATE-----
  MIIDXDCCAkSgAwIBAgIUPfzIPxePoKtrA3md9ldaNmQyX2EwDQYJKoZIhvcNAQEL
  BQAwHzEdMBsGA1UEAwwUdGVzdC5wcmlzbWF0aWMubG9jYWwwHhcNMjYwNzExMTYx
  NjAxWhcNMzYwNzA4MTYxNjAxWjAfMR0wGwYDVQQDDBR0ZXN0LnByaXNtYXRpYy5s
  b2NhbDCCASIwDQYJKoZIhvcNAQEBBQADggEPADCCAQoCggEBANWd/1ye6ovQTHb4
  ACqH6Nc8SbHOxJcvI/hAci8c6dLbMJ4gZTUnGCbi93lJwfT08yG82ppjPXVAmWhU
  3q2+bclJ/Cr0iH3cM7o/qeF+NEiW1xn4AkapiCEKqAfw+zXMwnX0MLm/CfTfdJ0T
  9VmrW5t1FnZ9AaVgmP9ouVrEbD+7xs+/Imbc9r26tUFnzWZsNSylB+n7pF8r5gyt
  8mjZciWRVmklFL4oovsIX+YqbFqMlJJHFtXJfGmocOnwgcW2RRX2DSbtLyNCqFrG
  jIPDveNNCnqGVDaUwLZcq6BkNgXCVwLPIHK6hStJoO7VFysCrwan8axCwNGEoQEx
  xiJUcDcCAwEAAaOBjzCBjDAdBgNVHQ4EFgQUjPVPllJDchecogISUR+HUwOyUcww
  HwYDVR0jBBgwFoAUjPVPllJDchecogISUR+HUwOyUcwwDwYDVR0TAQH/BAUwAwEB
  /zA5BgNVHREEMjAwghR0ZXN0LnByaXNtYXRpYy5sb2NhbIIYd3d3LnRlc3QucHJp
  c21hdGljLmxvY2FsMA0GCSqGSIb3DQEBCwUAA4IBAQBHVNOLKmgLDzB/G6VhvyHe
  YkmbVw+tTseWPUmaFu5nZfD577ZyD4v0+CMhL7SwirWLzJxkjtKVt+jqXgVJuKN9
  J9S1qSIOGh/MI3eQxIPFP0lC6QjAZS500pDGPid4KUrzIerFrwKD3dEpxv8BQd+l
  LDYAjtbf58iGyLanjWYYrSnsKZYWPwbCNSQKNw2dyOsbAQP98fn3RNxjkpuYEHXR
  FigPIVe5K/yD/+LLqmWXzoTl0tlpWi8MVoHLKIpKnVfvnb36CNgkgdLXMWWmXoX9
  Pc+sXC6b4GjA9es40+FeAPjr0L09V6LmDdQkme2n2ow9dj83Cfojng0wUH3ycK7X
  -----END CERTIFICATE-----
  """

  defp der_bytes do
    [{:Certificate, der, _}] = :public_key.pem_decode(@cert_pem)
    der
  end

  # NOTE on real-world behavior discovered while writing these tests:
  #
  # `calculate_fingerprint/1` calls `:public_key.pkix_encode(:OTPCertificate, cert, :der)`,
  # but `:der` is not a valid `EncodingRule` for `pkix_encode/3` (only `:otp`/`:plain` are
  # accepted) - it raises a `FunctionClauseError`. That error is caught by the bare
  # `rescue` in `extract_certificate_info/3`, which then falls back to
  # `parse_from_json_data/2`. In practice this means a *real* PEM/DER certificate,
  # decoded successfully via `:public_key.pkix_decode_cert/2`, still ends up going
  # through the CT-log JSON-summary fallback path rather than genuine ASN.1 field
  # extraction - the tests below exercise and document that actual behavior rather
  # than an unreachable "successful ASN.1 extraction" path.
  describe "parse_certificate/2 with real PEM certificate" do
    test "falls back to CT-log JSON summary fields when real ASN.1 fingerprinting errors" do
      raw_cert = %{
        raw_pem: @cert_pem,
        common_name: "test.prismatic.local",
        issuer_name: "test.prismatic.local",
        serial_number: "3dfcc83f178fa0ab",
        key_algorithm: "RSA",
        key_size: 2048,
        signature_algorithm: "SHA256withRSA"
      }

      result = CertificateAnalyzer.parse_certificate(raw_cert, "log-1")

      assert result.common_name == "test.prismatic.local"
      assert result.issuer == "test.prismatic.local"
      assert result.key_algorithm == "RSA"
      assert result.key_size == 2048
      assert result.signature_algorithm == "SHA256withRSA"
      assert result.serial_number == "3dfcc83f178fa0ab"
      assert result.ct_log_id == "log-1"
      assert is_binary(result.fingerprint)
      assert String.length(result.fingerprint) == 64
      assert %DateTime{} = result.not_before
      assert %DateTime{} = result.not_after
    end

    test "extracts SANs from the :san JSON summary field alongside a real PEM cert" do
      raw_cert = %{
        raw_pem: @cert_pem,
        san: "DNS:test.prismatic.local,DNS:www.test.prismatic.local"
      }

      result = CertificateAnalyzer.parse_certificate(raw_cert, "log-2")

      assert "test.prismatic.local" in result.subject_alt_names
      assert "www.test.prismatic.local" in result.subject_alt_names
    end

    test "computes a stable sha256 fingerprint" do
      raw_cert = %{raw_pem: @cert_pem}

      result1 = CertificateAnalyzer.parse_certificate(raw_cert, "log-3")
      result2 = CertificateAnalyzer.parse_certificate(raw_cert, "log-3")

      # sha256 hex digest -> 64 lowercase hex chars
      assert result1.fingerprint == result2.fingerprint
      assert String.length(result1.fingerprint) == 64
      assert result1.fingerprint == String.downcase(result1.fingerprint)
    end
  end

  describe "parse_certificate/2 with real DER certificate" do
    test "decodes raw DER bytes and still resolves via the JSON summary fallback" do
      raw_cert = %{
        raw_der: der_bytes(),
        common_name: "test.prismatic.local",
        key_algorithm: "RSA",
        key_size: 2048
      }

      result = CertificateAnalyzer.parse_certificate(raw_cert, "log-der")

      assert result.common_name == "test.prismatic.local"
      assert result.key_algorithm == "RSA"
      assert result.key_size == 2048
      assert result.ct_log_id == "log-der"
    end
  end

  describe "parse_certificate/2 malformed / invalid input fallback paths" do
    test "falls back to JSON data parsing when raw_pem is garbage" do
      raw_cert = %{
        raw_pem: "not a real certificate at all",
        common_name: "fallback.example.com",
        serial_number: "deadbeef",
        issuer_name: "Fallback CA"
      }

      result = CertificateAnalyzer.parse_certificate(raw_cert, "log-bad-pem")

      assert result.common_name == "fallback.example.com"
      assert result.serial_number == "deadbeef"
      assert result.issuer == "Fallback CA"
      assert result.ct_log_id == "log-bad-pem"
      assert is_binary(result.fingerprint)
    end

    test "falls back to JSON data parsing when raw_der is garbage bytes" do
      raw_cert = %{
        raw_der: <<0, 1, 2, 3, 4, 5>>,
        common_name: "garbage-der.example.com"
      }

      result = CertificateAnalyzer.parse_certificate(raw_cert, "log-bad-der")

      assert result.common_name == "garbage-der.example.com"
      assert result.ct_log_id == "log-bad-der"
    end

    test "handles a raw_cert with neither raw_pem nor raw_der present" do
      raw_cert = %{common_name: "no-raw-bytes.example.com", san: "DNS:a.example.com,DNS:b.example.com"}

      result = CertificateAnalyzer.parse_certificate(raw_cert, "log-no-raw")

      assert result.common_name == "no-raw-bytes.example.com"
      assert result.subject_alt_names == ["a.example.com", "b.example.com"]
      assert result.key_algorithm == "RSA"
      assert result.key_size == 2048
      assert result.signature_algorithm == "SHA256withRSA"
    end

    test "handles an empty map gracefully" do
      result = CertificateAnalyzer.parse_certificate(%{}, "log-empty")

      assert result.common_name == ""
      assert result.subject_alt_names == []
      assert result.ct_log_id == "log-empty"
    end
  end

  describe "validate_chain/1" do
    test "returns {:ok, :valid} for a non-empty certificate chain" do
      fake_cert = %{common_name: "chain.example.com"}

      assert CertificateAnalyzer.validate_chain([fake_cert]) == {:ok, :valid}
    end

    test "returns {:error, :invalid_chain} for an empty chain" do
      assert CertificateAnalyzer.validate_chain([]) == {:error, :invalid_chain}
    end
  end

  describe "extract_domains/1" do
    test "collects common name and SANs, dedupes and normalizes case" do
      certificate = %{
        common_name: "Example.COM",
        subject_alt_names: ["www.example.com", "EXAMPLE.com", "*.wild.example.com"]
      }

      domains = CertificateAnalyzer.extract_domains(certificate)

      assert "example.com" in domains
      assert "www.example.com" in domains
      # Wildcard prefix stripped
      assert "wild.example.com" in domains
      # Deduped: "Example.COM" and "EXAMPLE.com" both normalize to "example.com"
      assert Enum.count(domains, &(&1 == "example.com")) == 1
    end

    test "rejects invalid / non-domain-shaped entries" do
      certificate = %{
        common_name: "not_a_valid_domain",
        subject_alt_names: ["", "still-invalid", 12_345]
      }

      domains = CertificateAnalyzer.extract_domains(certificate)

      assert domains == []
    end
  end
end
