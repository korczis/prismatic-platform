defmodule PrismaticPerimeterWeb.Discovery.NetworkAnalyzerUnitTest do
  @moduledoc """
  Unit tests for NetworkAnalyzer pure functions.

  Tests cover:
  - TLS unverified result construction
  - TLS version formatting
  - DNS result formatting
  - HTTP header formatting
  - Certificate parsing edge cases
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Discovery.NetworkAnalyzer

  describe "build_unverified_tls_result/2" do
    @tag :unit
    test "includes all security fields for unverified TLS" do
      ssl_info = [protocol: :"tlsv1.3", selected_cipher_suite: {:aes, :gcm, :sha256}]

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert result.verified == false
      assert result.verify_mode == "none"
      assert result.hostname_verified == false
      assert result.trust_status == "unverified"
      assert is_binary(result.security_warning)
      assert String.contains?(result.security_warning, "verification disabled")
    end

    @tag :unit
    test "formats TLS 1.3 protocol version correctly" do
      ssl_info = [protocol: :"tlsv1.3"]

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert result.protocol_version == "TLSv1.3"
    end

    @tag :unit
    test "formats TLS 1.2 protocol version correctly" do
      ssl_info = [protocol: :"tlsv1.2"]

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert result.protocol_version == "TLSv1.2"
    end

    @tag :unit
    test "handles nil protocol version" do
      ssl_info = []

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert result.protocol_version == "unknown"
    end

    @tag :unit
    test "handles nil cipher suite" do
      ssl_info = [protocol: :"tlsv1.3"]

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert result.cipher_suite == "unknown"
    end

    @tag :unit
    test "formats cipher suite tuple as underscore-joined string" do
      ssl_info = [
        protocol: :"tlsv1.3",
        selected_cipher_suite: {:aes_256_gcm, :sha384}
      ]

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert is_binary(result.cipher_suite)
      assert String.contains?(result.cipher_suite, "_")
    end

    @tag :unit
    test "includes analyzed_at timestamp" do
      ssl_info = [protocol: :"tlsv1.3"]

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert %DateTime{} = result.analyzed_at
    end

    @tag :unit
    test "accepts optional certificate parameter" do
      ssl_info = [protocol: :"tlsv1.3"]
      cert = %{issuer: "Test CA", subject: "test.com"}

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info, cert)

      assert result.certificate == cert
    end

    @tag :unit
    test "certificate defaults to nil when not provided" do
      ssl_info = [protocol: :"tlsv1.3"]

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert result.certificate == nil
    end

    @tag :unit
    test "handles SSLv3 protocol version" do
      ssl_info = [protocol: :sslv3]

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert result.protocol_version == "SSLv3"
    end

    @tag :unit
    test "handles TLS 1.0 protocol version" do
      ssl_info = [protocol: :tlsv1]

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert result.protocol_version == "TLSv1.0"
    end

    @tag :unit
    test "handles TLS 1.1 protocol version" do
      ssl_info = [protocol: :"tlsv1.1"]

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert result.protocol_version == "TLSv1.1"
    end

    @tag :unit
    test "handles unknown atom protocol version" do
      ssl_info = [protocol: :unknown_version]

      result = NetworkAnalyzer.build_unverified_tls_result(ssl_info)

      assert is_binary(result.protocol_version)
    end
  end

  describe "analyze_dns/2 contract" do
    @tag :unit
    test "returns tagged tuple for any input" do
      result = NetworkAnalyzer.analyze_dns("nonexistent.test.invalid", [])

      assert match?({:ok, _}, result) or match?({:error, :dns_failed}, result)
    end

    @tag :unit
    test "returns {:error, :dns_failed} for invalid domain" do
      result = NetworkAnalyzer.analyze_dns("...invalid...domain...", [])

      assert {:error, :dns_failed} = result
    end

    @tag :unit
    test "accepts depth option" do
      result = NetworkAnalyzer.analyze_dns("nonexistent.test.invalid", depth: :shallow)

      assert match?({:ok, _}, result) or match?({:error, :dns_failed}, result)
    end
  end

  describe "analyze_tls/3 contract" do
    @tag :unit
    test "returns tagged tuple" do
      dns_data = %{a_records: ["127.0.0.1"]}

      result = NetworkAnalyzer.analyze_tls("localhost.invalid", dns_data, [])

      assert match?({:ok, _}, result) or match?({:error, :tls_failed}, result)
    end

    @tag :unit
    test "returns {:error, :tls_failed} for unreachable host" do
      dns_data = %{a_records: []}

      result = NetworkAnalyzer.analyze_tls("nonexistent.test.invalid", dns_data, [])

      assert {:error, :tls_failed} = result
    end
  end

  describe "analyze_http/3 contract" do
    @tag :unit
    test "returns tagged tuple" do
      dns_data = %{a_records: []}

      result = NetworkAnalyzer.analyze_http("nonexistent.test.invalid", dns_data, [])

      assert match?({:ok, _}, result) or match?({:error, :http_failed}, result)
    end
  end
end
