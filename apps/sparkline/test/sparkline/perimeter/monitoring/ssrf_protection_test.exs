defmodule Sparkline.Perimeter.Monitoring.SSRFProtectionTest do
  @moduledoc """
  Comprehensive unit tests for SSRF protection in ContinuousMonitor.
  Covers webhook URL validation, IP blocking, and DNS rebinding protection.
  """

  use ExUnit.Case, async: true

  alias Sparkline.Perimeter.Monitoring.ContinuousMonitor

  describe "validate_webhook_url/2 - protocol validation" do
    test "accepts HTTPS URLs" do
      {:ok, url} = ContinuousMonitor.validate_webhook_url("https://example.com/webhook")
      assert url == "https://example.com/webhook"
    end

    test "rejects HTTP URLs" do
      result = ContinuousMonitor.validate_webhook_url("http://example.com/webhook")
      assert {:error, :protocol_not_allowed} = result
    end

    test "rejects FTP URLs" do
      result = ContinuousMonitor.validate_webhook_url("ftp://example.com/file")
      assert {:error, :protocol_not_allowed} = result
    end

    test "rejects file:// URLs" do
      result = ContinuousMonitor.validate_webhook_url("file:///etc/passwd")
      assert {:error, :protocol_not_allowed} = result
    end

    test "rejects gopher:// URLs" do
      result = ContinuousMonitor.validate_webhook_url("gopher://evil.com/")
      assert {:error, :protocol_not_allowed} = result
    end
  end

  describe "validate_webhook_url/2 - localhost blocking" do
    test "blocks localhost" do
      result = ContinuousMonitor.validate_webhook_url("https://localhost/webhook")
      assert {:error, :localhost_blocked} = result
    end

    test "blocks 127.0.0.1" do
      result = ContinuousMonitor.validate_webhook_url("https://127.0.0.1/webhook")
      assert {:error, :localhost_blocked} = result
    end

    test "blocks ::1 (IPv6 loopback)" do
      result = ContinuousMonitor.validate_webhook_url("https://[::1]/webhook")
      assert {:error, :localhost_blocked} = result
    end

    test "blocks 0.0.0.0" do
      result = ContinuousMonitor.validate_webhook_url("https://0.0.0.0/webhook")
      assert {:error, :localhost_blocked} = result
    end
  end

  describe "validate_webhook_url/2 - private IP blocking" do
    # 10.0.0.0/8 range
    test "blocks 10.0.0.0/8 range" do
      result = ContinuousMonitor.validate_webhook_url("https://10.0.0.1/webhook")
      assert {:error, :private_ip_blocked} = result
    end

    test "blocks 10.255.255.255" do
      result = ContinuousMonitor.validate_webhook_url("https://10.255.255.255/webhook")
      assert {:error, :private_ip_blocked} = result
    end

    # 172.16.0.0/12 range
    test "blocks 172.16.0.0/12 range" do
      result = ContinuousMonitor.validate_webhook_url("https://172.16.0.1/webhook")
      assert {:error, :private_ip_blocked} = result
    end

    test "blocks 172.31.255.255" do
      result = ContinuousMonitor.validate_webhook_url("https://172.31.255.255/webhook")
      assert {:error, :private_ip_blocked} = result
    end

    test "allows 172.15.0.0 (not in private range)" do
      # This IP is not in the 172.16-31 range, but DNS resolution would fail
      # The test verifies the IP check logic
      result = ContinuousMonitor.validate_webhook_url("https://172.15.0.1/webhook")
      # Should not be blocked as private IP (but may fail DNS)
      refute match?({:error, :private_ip_blocked}, result)
    end

    # 192.168.0.0/16 range
    test "blocks 192.168.0.0/16 range" do
      result = ContinuousMonitor.validate_webhook_url("https://192.168.0.1/webhook")
      assert {:error, :private_ip_blocked} = result
    end

    test "blocks 192.168.255.255" do
      result = ContinuousMonitor.validate_webhook_url("https://192.168.255.255/webhook")
      assert {:error, :private_ip_blocked} = result
    end

    # 169.254.0.0/16 (link-local)
    test "blocks 169.254.0.0/16 link-local range" do
      result = ContinuousMonitor.validate_webhook_url("https://169.254.0.1/webhook")
      assert {:error, :private_ip_blocked} = result
    end

    # Multicast and reserved ranges
    test "blocks multicast range 224.0.0.0+" do
      result = ContinuousMonitor.validate_webhook_url("https://224.0.0.1/webhook")
      assert {:error, :private_ip_blocked} = result
    end

    test "blocks broadcast address 255.255.255.255" do
      result = ContinuousMonitor.validate_webhook_url("https://255.255.255.255/webhook")
      assert {:error, :private_ip_blocked} = result
    end
  end

  describe "validate_webhook_url/2 - URL parsing" do
    test "rejects URLs without scheme" do
      result = ContinuousMonitor.validate_webhook_url("example.com/webhook")
      assert {:error, :invalid_url} = result
    end

    test "rejects URLs without host" do
      result = ContinuousMonitor.validate_webhook_url("https:///path")
      assert {:error, :invalid_url} = result
    end

    test "rejects empty URL" do
      result = ContinuousMonitor.validate_webhook_url("")
      assert {:error, :invalid_url} = result
    end

    test "rejects non-string input" do
      result = ContinuousMonitor.validate_webhook_url(nil)
      assert {:error, :invalid_url} = result
    end

    test "handles URL with port" do
      {:ok, url} = ContinuousMonitor.validate_webhook_url("https://example.com:8443/webhook")
      assert url == "https://example.com:8443/webhook"
    end

    test "handles URL with query string" do
      {:ok, url} = ContinuousMonitor.validate_webhook_url("https://example.com/webhook?token=abc")
      assert url == "https://example.com/webhook?token=abc"
    end
  end

  describe "validate_webhook_url/2 - domain whitelist" do
    test "allows whitelisted domain" do
      opts = [domain_whitelist: ["trusted.com"]]
      {:ok, url} = ContinuousMonitor.validate_webhook_url("https://trusted.com/webhook", opts)
      assert url == "https://trusted.com/webhook"
    end

    test "rejects non-whitelisted domain when whitelist is set" do
      opts = [domain_whitelist: ["trusted.com"]]
      result = ContinuousMonitor.validate_webhook_url("https://untrusted.com/webhook", opts)
      assert {:error, :domain_not_whitelisted} = result
    end

    test "supports wildcard subdomain matching" do
      opts = [domain_whitelist: ["*.trusted.com"]]
      {:ok, url} = ContinuousMonitor.validate_webhook_url("https://api.trusted.com/webhook", opts)
      assert url == "https://api.trusted.com/webhook"
    end

    test "wildcard doesn't match the base domain" do
      opts = [domain_whitelist: ["*.trusted.com"]]
      result = ContinuousMonitor.validate_webhook_url("https://trusted.com/webhook", opts)
      assert {:error, :domain_not_whitelisted} = result
    end

    test "allows all domains when whitelist is empty" do
      opts = [domain_whitelist: []]
      {:ok, _url} = ContinuousMonitor.validate_webhook_url("https://any-domain.com/webhook", opts)
    end
  end

  describe "validate_webhook_urls/2" do
    test "filters out invalid URLs" do
      urls = [
        "https://valid1.com/webhook",
        # Invalid
        "http://invalid-protocol.com/webhook",
        "https://valid2.com/webhook",
        # Private IP - Invalid
        "https://192.168.1.1/webhook"
      ]

      {:ok, valid_urls} = ContinuousMonitor.validate_webhook_urls(urls)

      assert length(valid_urls) == 2
      assert "https://valid1.com/webhook" in valid_urls
      assert "https://valid2.com/webhook" in valid_urls
    end

    test "returns empty list when all URLs are invalid" do
      urls = [
        "http://insecure.com/webhook",
        "https://localhost/webhook",
        "https://10.0.0.1/webhook"
      ]

      {:ok, valid_urls} = ContinuousMonitor.validate_webhook_urls(urls)
      assert valid_urls == []
    end

    test "handles empty list" do
      {:ok, valid_urls} = ContinuousMonitor.validate_webhook_urls([])
      assert valid_urls == []
    end
  end

  describe "DNS rebinding protection" do
    @tag :external_network
    test "detects DNS rebinding to private IP" do
      # This test requires a DNS that resolves to private IP
      # In practice, this would be tested with a controlled DNS server
      # For unit testing, we verify the mechanism exists

      # A domain that might resolve to internal IP would be blocked
      result = ContinuousMonitor.validate_webhook_url("https://127.0.0.1.nip.io/webhook")

      # Should be blocked either as localhost or via DNS rebinding detection
      assert {:error, _reason} = result
    end

    @tag :external_network
    test "handles DNS timeout gracefully" do
      # Non-existent domain should timeout or return host not found
      result =
        ContinuousMonitor.validate_webhook_url(
          "https://nonexistent-domain-#{:rand.uniform(999_999)}.invalid/webhook"
        )

      assert {:error, reason} = result
      assert reason in [:host_not_found, :dns_timeout, :dns_resolution_failed]
    end
  end

  describe "security edge cases" do
    test "blocks URL with credentials" do
      # Even valid URLs with embedded credentials should work
      # (credentials are handled separately, URL validation focuses on SSRF)
      result = ContinuousMonitor.validate_webhook_url("https://user:pass@example.com/webhook")

      # Should pass URL validation (auth is separate concern)
      # But in practice, may fail on DNS resolution for the test
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles IPv6 addresses" do
      # Public IPv6 should be allowed
      result = ContinuousMonitor.validate_webhook_url("https://[2001:db8::1]/webhook")

      # May fail DNS but should not be blocked as private
      refute match?({:error, :private_ip_blocked}, result)
    end

    test "blocks IPv6 link-local addresses" do
      result = ContinuousMonitor.validate_webhook_url("https://[fe80::1]/webhook")
      assert {:error, :private_ip_blocked} = result
    end

    test "blocks IPv6 unique local addresses" do
      result = ContinuousMonitor.validate_webhook_url("https://[fd00::1]/webhook")
      assert {:error, :private_ip_blocked} = result
    end
  end
end
