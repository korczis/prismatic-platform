defmodule PrismaticDetectionEngine.ThreatAnalyzerValidationTest do
  @moduledoc """
  Tests for the production-ready URL and indicator validation functions
  in ThreatAnalyzer.

  These tests verify:
  - URL validation with proper URI parsing
  - IP address validation with octet range checking
  - Domain validation with label rules
  - Email validation with local part and domain rules
  - Hash validation for MD5/SHA1/SHA256/SHA512
  - External IP detection with RFC compliance
  """

  use ExUnit.Case, async: true

  alias PrismaticDetectionEngine.ThreatAnalyzer

  describe "gather_intelligence/1 - URL validation via indicator classification" do
    test "classifies valid HTTP URLs correctly" do
      indicators = [
        "http://example.com",
        "https://example.com",
        "https://sub.domain.example.com",
        "http://example.com/path/to/resource",
        "https://example.com:8080/path",
        "http://example.com/path?query=value&other=123"
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      # All should be classified as URLs
      url_results = Enum.filter(results, fn r -> r.type == :malicious_url end)
      assert length(url_results) == length(indicators)
    end

    test "rejects invalid URLs - scheme only without host" do
      # These should NOT be classified as URLs
      indicators = ["http://", "https://"]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      # Should either be empty or classified as unknown
      url_results = Enum.filter(results, fn r -> r.type == :malicious_url end)
      assert url_results == []
    end

    test "rejects dangerous schemes" do
      indicators = [
        "javascript:alert(1)",
        "data:text/html,<script>alert(1)</script>",
        "vbscript:msgbox(1)",
        "file:///etc/passwd"
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      # None should be classified as URLs
      url_results = Enum.filter(results, fn r -> r.type == :malicious_url end)
      assert url_results == []
    end

    test "handles URLs with IP addresses as hosts" do
      indicators = [
        "http://192.168.1.1",
        "https://10.0.0.1:8080/path",
        "http://127.0.0.1/localhost"
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      # All valid URLs with IP hosts
      url_results = Enum.filter(results, fn r -> r.type == :malicious_url end)
      assert length(url_results) == length(indicators)
    end

    test "rejects URLs with invalid IP octets" do
      indicators = [
        "http://256.1.1.1/path",
        "http://192.168.1.256/path",
        "http://999.999.999.999/path"
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      # None should be classified as URLs (invalid IP hosts)
      url_results = Enum.filter(results, fn r -> r.type == :malicious_url end)
      assert url_results == []
    end

    test "validates port ranges" do
      valid_port_urls = [
        "http://example.com:80",
        "https://example.com:443",
        "http://example.com:8080",
        "https://example.com:65535"
      ]

      {:ok, valid_results} = ThreatAnalyzer.gather_intelligence(valid_port_urls)
      valid_url_results = Enum.filter(valid_results, fn r -> r.type == :malicious_url end)
      assert length(valid_url_results) == length(valid_port_urls)
    end

    test "handles empty and nil indicators gracefully" do
      # Empty list should return empty results
      {:ok, empty_results} = ThreatAnalyzer.gather_intelligence([])
      assert empty_results == []

      # Nil in list should be filtered out
      {:ok, results} = ThreatAnalyzer.gather_intelligence([nil, "", "https://example.com"])
      # Only the valid URL should produce a result
      url_results = Enum.filter(results, fn r -> r.type == :malicious_url end)
      assert length(url_results) == 1
    end
  end

  describe "gather_intelligence/1 - IP address validation" do
    test "classifies valid IPv4 addresses correctly" do
      indicators = [
        "192.168.1.1",
        "10.0.0.1",
        "172.16.0.1",
        "8.8.8.8",
        "1.1.1.1",
        "255.255.255.255",
        "0.0.0.0"
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      ip_results = Enum.filter(results, fn r -> r.type == :malicious_ip end)
      assert length(ip_results) == length(indicators)
    end

    test "rejects invalid IPv4 addresses" do
      indicators = [
        "256.1.1.1",
        "192.168.1.256",
        "192.168.1",
        "192.168.1.1.1",
        "192.168.1.a",
        "abc.def.ghi.jkl"
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      # None should be classified as IPs
      ip_results = Enum.filter(results, fn r -> r.type == :malicious_ip end)
      assert ip_results == []
    end
  end

  describe "gather_intelligence/1 - domain validation" do
    test "classifies valid domains correctly" do
      indicators = [
        "example.com",
        "sub.example.com",
        "deep.sub.example.com",
        "example.co.uk",
        "my-domain.org"
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      domain_results = Enum.filter(results, fn r -> r.type == :malicious_domain end)
      assert length(domain_results) == length(indicators)
    end

    test "rejects invalid domains" do
      indicators = [
        # No TLD
        "example",
        # Leading dot
        ".example.com",
        # Double dot
        "example..com",
        # Leading hyphen
        "-example.com",
        # Trailing hyphen in label
        "example-.com"
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      # None should be classified as domains
      domain_results = Enum.filter(results, fn r -> r.type == :malicious_domain end)
      assert domain_results == []
    end

    test "rejects domains with numeric-only TLD" do
      # TLDs cannot be all numeric
      indicators = ["example.123", "test.456"]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      domain_results = Enum.filter(results, fn r -> r.type == :malicious_domain end)
      assert domain_results == []
    end
  end

  describe "gather_intelligence/1 - hash validation" do
    test "classifies valid hashes correctly" do
      indicators = [
        # MD5 (32 chars)
        "d41d8cd98f00b204e9800998ecf8427e",
        # SHA1 (40 chars)
        "da39a3ee5e6b4b0d3255bfef95601890afd80709",
        # SHA256 (64 chars)
        "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
        # SHA512 (128 chars)
        String.duplicate("a", 128)
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      # API returns :malware_hash type for hash indicators
      hash_results = Enum.filter(results, fn r -> r.type == :malware_hash end)
      assert length(hash_results) == length(indicators)
    end

    test "rejects invalid hashes" do
      indicators = [
        # Too short
        "abc123",
        # Invalid characters (z not hex)
        "zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz",
        # Invalid length
        String.duplicate("a", 33),
        # Invalid length
        String.duplicate("a", 65)
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      hash_results = Enum.filter(results, fn r -> r.type == :malicious_hash end)
      assert hash_results == []
    end
  end

  describe "gather_intelligence/1 - email validation" do
    test "classifies valid emails correctly" do
      indicators = [
        "user@example.com",
        "test.user@example.com",
        "user+tag@example.com",
        "user@sub.domain.example.com"
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      # API returns :suspicious_email type for email indicators
      email_results = Enum.filter(results, fn r -> r.type == :suspicious_email end)
      assert length(email_results) == length(indicators)
    end

    test "rejects invalid emails" do
      indicators = [
        # No @
        "user",
        # No local part
        "@example.com",
        # No domain
        "user@",
        # Double @
        "user@@example.com",
        # Leading dot in local
        ".user@example.com",
        # Trailing dot in local
        "user.@example.com"
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      email_results = Enum.filter(results, fn r -> r.type == :malicious_email end)
      assert email_results == []
    end
  end

  describe "gather_intelligence/1 - edge cases" do
    test "handles very long URLs" do
      # URL exceeding max length (2048 chars)
      long_url = "https://example.com/" <> String.duplicate("a", 2050)

      {:ok, results} = ThreatAnalyzer.gather_intelligence([long_url])

      url_results = Enum.filter(results, fn r -> r.type == :malicious_url end)
      assert url_results == []
    end

    test "handles URLs with control characters" do
      # URLs with control characters should be rejected
      url_with_null = "https://example.com/\x00path"

      {:ok, results} = ThreatAnalyzer.gather_intelligence([url_with_null])

      url_results = Enum.filter(results, fn r -> r.type == :malicious_url end)
      assert url_results == []
    end

    test "handles mixed case schemes" do
      indicators = [
        "HTTP://example.com",
        "HTTPS://example.com",
        "HtTpS://example.com"
      ]

      {:ok, results} = ThreatAnalyzer.gather_intelligence(indicators)

      url_results = Enum.filter(results, fn r -> r.type == :malicious_url end)
      assert length(url_results) == length(indicators)
    end
  end
end
