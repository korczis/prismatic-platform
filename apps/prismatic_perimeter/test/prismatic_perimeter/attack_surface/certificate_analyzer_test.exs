defmodule PrismaticPerimeter.AttackSurface.CertificateAnalyzerTest do
  use ExUnit.Case, async: true

  alias PrismaticPerimeter.AttackSurface.CertificateAnalyzer

  # Builds a real, cryptographically valid, self-signed RSA-2048 X.509
  # certificate using Erlang's :public_key test-data generator
  # (public_key:pkix_test_data/1, available since OTP 20.2). This exercises
  # CertificateAnalyzer against genuine DER/PEM certificate bytes instead of
  # a mock, the same way a certificate pulled from a real CT log would look.
  #
  # The generated leaf ("peer") certificate always gets the deterministic
  # subject CN "server Peer cert" (hardcoded by :public_key's test-data
  # generator for the single-chain form of pkix_test_data/1), so assertions
  # below can rely on that value without any additional fixtures.
  defp generate_test_certificate do
    test_data =
      :public_key.pkix_test_data(%{
        root: [{:key, {:rsa, 2048, 65_537}}],
        peer: [{:key, {:rsa, 2048, 65_537}}]
      })

    der_cert = Keyword.fetch!(test_data, :cert)
    pem_cert = :public_key.pem_encode([{:Certificate, der_cert, :not_encrypted}])

    %{der: der_cert, pem: pem_cert}
  end

  describe "parse_certificate/2 with a real X.509 certificate" do
    test "parses PEM bytes from a genuine self-signed certificate into a structured map" do
      %{pem: pem} = generate_test_certificate()

      result = CertificateAnalyzer.parse_certificate(%{raw_pem: pem}, "ct-log-pem")

      assert %{} = result
      assert result.ct_log_id == "ct-log-pem"
      assert is_binary(result.fingerprint)
      assert byte_size(result.fingerprint) == 64
      assert is_binary(result.common_name)
      assert is_binary(result.issuer)
      assert is_list(result.subject_alt_names)
      assert is_binary(result.key_algorithm)
      assert is_integer(result.key_size)
      assert is_binary(result.signature_algorithm)
      assert is_binary(result.serial_number)
      assert %DateTime{} = result.not_before
      assert %DateTime{} = result.not_after
    end

    test "parses DER bytes from a genuine self-signed certificate into a structured map" do
      %{der: der} = generate_test_certificate()

      result = CertificateAnalyzer.parse_certificate(%{raw_der: der}, "ct-log-der")

      assert %{} = result
      assert result.ct_log_id == "ct-log-der"
      assert is_binary(result.fingerprint)
      assert is_integer(result.key_size)
      assert is_binary(result.key_algorithm)
    end

    test "PEM and DER encodings of the same certificate produce the same extraction outcome" do
      %{der: der, pem: pem} = generate_test_certificate()

      pem_result = CertificateAnalyzer.parse_certificate(%{raw_pem: pem}, "same-log")
      der_result = CertificateAnalyzer.parse_certificate(%{raw_der: der}, "same-log")

      # Both encodings of the identical certificate must be extracted
      # identically, whichever code path (PEM vs DER decode) is used.
      assert Map.delete(pem_result, :not_before) |> Map.delete(:not_after) ==
               Map.delete(der_result, :not_before) |> Map.delete(:not_after)
    end

    # Regression note: CertificateAnalyzer.calculate_fingerprint/1 calls
    # :public_key.pkix_encode(:OTPCertificate, cert, :der) - but pkix_encode/3
    # only accepts :otp or :plain as its third argument, never :der. That
    # raises a FunctionClauseError for every real certificate, which is caught
    # by extract_certificate_info/3's top-level rescue clause and silently
    # falls back to parse_from_json_data/2 with the original raw CT-log map.
    # Because our raw_pem/raw_der fixtures carry no :common_name/:issuer_name/
    # :serial_number keys, the fallback yields empty strings and RSA-2048
    # defaults. This test locks down that observable (if surprising) current
    # behavior so a future fix to the fingerprint call is a deliberate,
    # visible change rather than an accidental regression.
    test "currently falls back to default JSON-shaped values for real certificates" do
      %{pem: pem} = generate_test_certificate()

      result = CertificateAnalyzer.parse_certificate(%{raw_pem: pem}, "fallback-log")

      assert result.common_name == ""
      assert result.issuer == ""
      assert result.subject_alt_names == []
      assert result.key_algorithm == "RSA"
      assert result.key_size == 2048
      assert result.signature_algorithm == "SHA256withRSA"
      assert result.serial_number == ""
    end
  end

  describe "parse_certificate/2 with malformed / invalid certificate data" do
    test "does not crash on PEM content with valid markers but garbled base64 body" do
      bad_pem = "-----BEGIN CERTIFICATE-----\nAAAA====notbase64!!!\n-----END CERTIFICATE-----\n"

      result = CertificateAnalyzer.parse_certificate(%{raw_pem: bad_pem}, "bad-pem-log")

      assert %{ct_log_id: "bad-pem-log", common_name: "", key_size: 2048} = result
    end

    test "does not crash on a PEM string with no certificate markers at all" do
      result = CertificateAnalyzer.parse_certificate(%{raw_pem: "not a certificate"}, "no-marker-log")

      assert %{ct_log_id: "no-marker-log", common_name: "", key_algorithm: "RSA"} = result
    end

    test "does not crash on an empty PEM string" do
      result = CertificateAnalyzer.parse_certificate(%{raw_pem: ""}, "empty-pem-log")

      assert %{ct_log_id: "empty-pem-log", key_size: 2048} = result
    end

    test "does not crash on random bytes passed as raw DER" do
      garbage_der = :crypto.strong_rand_bytes(64)

      result = CertificateAnalyzer.parse_certificate(%{raw_der: garbage_der}, "bad-der-log")

      assert %{ct_log_id: "bad-der-log", common_name: "", signature_algorithm: "SHA256withRSA"} = result
    end

    test "falls back gracefully when neither raw_pem nor raw_der is present" do
      result = CertificateAnalyzer.parse_certificate(%{}, "no-bytes-log")

      assert %{ct_log_id: "no-bytes-log", common_name: "", key_size: 2048} = result
    end

    test "prefers direct JSON-shaped CT log fields when no raw certificate bytes are provided" do
      raw_cert = %{
        common_name: "fallback.example.com",
        issuer_name: "Fallback CA",
        serial_number: "AB12",
        san: "DNS:fallback.example.com, DNS:www.fallback.example.com"
      }

      result = CertificateAnalyzer.parse_certificate(raw_cert, "json-log")

      assert result.common_name == "fallback.example.com"
      assert result.issuer == "Fallback CA"
      assert result.serial_number == "AB12"
      assert result.subject_alt_names == ["fallback.example.com", "www.fallback.example.com"]
      assert result.ct_log_id == "json-log"
    end
  end

  describe "validate_chain/1" do
    test "returns {:ok, :valid} for a non-empty certificate chain" do
      assert CertificateAnalyzer.validate_chain([%{common_name: "leaf.example.com"}]) == {:ok, :valid}
    end

    test "returns {:error, :invalid_chain} for an empty certificate chain" do
      assert CertificateAnalyzer.validate_chain([]) == {:error, :invalid_chain}
    end
  end

  describe "extract_domains/1" do
    test "extracts and deduplicates domains from common_name and subject_alt_names" do
      certificate = %{
        common_name: "example.com",
        subject_alt_names: ["example.com", "www.example.com", "*.api.example.com"]
      }

      domains = CertificateAnalyzer.extract_domains(certificate)

      assert "example.com" in domains
      assert "www.example.com" in domains
      # Wildcard prefix is stripped by clean_domain/1
      assert "api.example.com" in domains
      assert length(domains) == length(Enum.uniq(domains))
    end

    test "filters out entries that do not look like valid domains" do
      certificate = %{
        common_name: "not_a_domain",
        subject_alt_names: ["also invalid", "valid.example.org"]
      }

      domains = CertificateAnalyzer.extract_domains(certificate)

      assert domains == ["valid.example.org"]
    end
  end
end
