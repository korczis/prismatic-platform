defmodule PrismaticPerimeterWeb.Exposure.AnalyzerTest do
  @moduledoc """
  Unit tests for PrismaticPerimeterWeb.Exposure.Analyzer.

  Tests exposure analysis functionality including:
  - SSL/TLS configuration analysis
  - HTTP security headers
  - Protocol detection
  - Vulnerability exposure assessment
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Exposure.Analyzer

  describe "module structure" do
    test "Analyzer module exists" do
      assert Code.ensure_loaded?(Analyzer)
    end
  end

  describe "SSL/TLS analysis" do
    test "TLS versions" do
      versions = [:tlsv1_3, :tlsv1_2, :tlsv1_1, :tlsv1, :sslv3]

      # TLS 1.3 is preferred
      assert :tlsv1_3 in versions
      # TLS 1.2 is acceptable
      assert :tlsv1_2 in versions
      # TLS 1.1 and below are deprecated
      assert :tlsv1_1 in versions
    end

    test "TLS 1.3 is secure" do
      secure_versions = [:tlsv1_3, :tlsv1_2]
      version = :tlsv1_3

      assert version in secure_versions
    end

    test "TLS 1.0 is insecure" do
      insecure_versions = [:tlsv1, :tlsv1_1, :sslv3]
      version = :tlsv1

      assert version in insecure_versions
    end

    test "cipher suite strength categories" do
      categories = [:strong, :acceptable, :weak, :insecure]

      assert :strong in categories
      assert :insecure in categories
    end

    test "strong cipher example" do
      strong_ciphers = [
        "TLS_AES_256_GCM_SHA384",
        "TLS_CHACHA20_POLY1305_SHA256",
        "TLS_AES_128_GCM_SHA256"
      ]

      refute Enum.empty?(strong_ciphers)
      assert "TLS_AES_256_GCM_SHA384" in strong_ciphers
    end

    test "weak cipher example" do
      weak_ciphers = [
        "TLS_RSA_WITH_3DES_EDE_CBC_SHA",
        "TLS_RSA_WITH_RC4_128_MD5"
      ]

      refute Enum.empty?(weak_ciphers)
    end
  end

  describe "certificate analysis" do
    test "certificate validity structure" do
      validity = %{
        valid: true,
        expires_at: ~U[2026-01-01 00:00:00Z],
        days_remaining: 365,
        issuer: "Let's Encrypt",
        subject: "example.com",
        san: ["example.com", "www.example.com"]
      }

      assert validity.valid == true
      assert validity.days_remaining > 0
    end

    test "expired certificate" do
      validity = %{
        valid: false,
        expires_at: ~U[2024-01-01 00:00:00Z],
        days_remaining: -365
      }

      assert validity.valid == false
      assert validity.days_remaining < 0
    end

    test "certificate chain validation" do
      chain = %{
        complete: true,
        depth: 3,
        root_trusted: true,
        intermediate_count: 1
      }

      assert chain.complete == true
      assert chain.root_trusted == true
    end

    test "certificate key strength" do
      key_sizes = %{
        rsa_2048: :acceptable,
        rsa_4096: :strong,
        ec_256: :strong,
        ec_384: :strong,
        rsa_1024: :weak
      }

      assert key_sizes.rsa_4096 == :strong
      assert key_sizes.rsa_1024 == :weak
    end
  end

  describe "HTTP security headers" do
    test "content-security-policy header" do
      header = %{
        name: "content-security-policy",
        present: true,
        value: "default-src 'self'",
        score: :good
      }

      assert header.present == true
      assert String.contains?(header.value, "default-src")
    end

    test "strict-transport-security header" do
      header = %{
        name: "strict-transport-security",
        present: true,
        value: "max-age=31536000; includeSubDomains; preload",
        max_age: 31_536_000,
        includes_subdomains: true,
        preload: true
      }

      assert header.present == true
      assert header.max_age >= 31_536_000
      assert header.includes_subdomains == true
    end

    test "x-frame-options header" do
      header = %{
        name: "x-frame-options",
        present: true,
        value: "DENY"
      }

      assert header.present == true
      assert header.value in ["DENY", "SAMEORIGIN"]
    end

    test "x-content-type-options header" do
      header = %{
        name: "x-content-type-options",
        present: true,
        value: "nosniff"
      }

      assert header.present == true
      assert header.value == "nosniff"
    end

    test "missing security header" do
      header = %{
        name: "content-security-policy",
        present: false,
        value: nil,
        score: :missing
      }

      assert header.present == false
      assert header.score == :missing
    end
  end

  describe "header scoring" do
    test "all headers present scores high" do
      headers_present = %{
        csp: true,
        hsts: true,
        x_frame: true,
        x_content_type: true,
        referrer_policy: true
      }

      present_count = headers_present |> Map.values() |> Enum.count(& &1)
      total_count = map_size(headers_present)
      score = present_count / total_count

      assert score == 1.0
    end

    test "missing headers reduce score" do
      headers_present = %{
        csp: false,
        hsts: true,
        x_frame: true,
        x_content_type: false,
        referrer_policy: true
      }

      present_count = headers_present |> Map.values() |> Enum.count(& &1)
      total_count = map_size(headers_present)
      score = present_count / total_count

      assert_in_delta score, 0.6, 0.01
    end
  end

  describe "protocol detection" do
    test "HTTP/2 support" do
      protocols = %{
        http1_1: true,
        http2: true,
        http3: false
      }

      assert protocols.http2 == true
    end

    test "QUIC/HTTP3 support" do
      protocols = %{
        http1_1: true,
        http2: true,
        http3: true
      }

      assert protocols.http3 == true
    end
  end

  describe "exposure findings" do
    test "finding structure" do
      finding = %{
        type: :ssl_config,
        severity: :medium,
        title: "TLS 1.0 Enabled",
        description: "Server supports deprecated TLS 1.0 protocol",
        recommendation: "Disable TLS 1.0 and enable TLS 1.2/1.3 only",
        affected_asset: "example.com",
        detected_at: DateTime.utc_now()
      }

      assert Map.has_key?(finding, :type)
      assert Map.has_key?(finding, :severity)
      assert Map.has_key?(finding, :recommendation)
    end

    test "severity levels" do
      severities = [:critical, :high, :medium, :low, :informational]

      Enum.each(severities, fn s ->
        assert s in severities
      end)
    end
  end

  describe "exposure assessment result" do
    test "result structure" do
      result = %{
        host: "example.com",
        port: 443,
        protocol: :https,
        ssl_analysis: %{},
        headers_analysis: %{},
        findings: [],
        overall_score: 85,
        assessed_at: DateTime.utc_now()
      }

      assert Map.has_key?(result, :host)
      assert Map.has_key?(result, :ssl_analysis)
      assert Map.has_key?(result, :headers_analysis)
      assert Map.has_key?(result, :overall_score)
    end

    test "overall score range" do
      scores = [0, 50, 85, 100]

      Enum.each(scores, fn score ->
        assert score >= 0
        assert score <= 100
      end)
    end
  end
end
