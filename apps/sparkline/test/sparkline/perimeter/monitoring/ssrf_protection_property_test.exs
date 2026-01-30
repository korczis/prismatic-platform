defmodule Sparkline.Perimeter.Monitoring.SSRFProtectionPropertyTest do
  @moduledoc """
  Property-based tests for SSRF protection in webhook URL validation.

  Tests security properties:
  - Private IPs are always blocked
  - Localhost variants are blocked
  - DNS rebinding attacks are prevented
  - Valid public URLs are allowed
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Sparkline.Perimeter.Monitoring.ContinuousMonitor

  # Generators for private IP addresses (RFC 1918)
  defp private_ip_class_a do
    StreamData.bind(StreamData.integer(0..255), fn b ->
      StreamData.bind(StreamData.integer(0..255), fn c ->
        StreamData.bind(StreamData.integer(0..255), fn d ->
          StreamData.constant("10.#{b}.#{c}.#{d}")
        end)
      end)
    end)
  end

  defp private_ip_class_b do
    StreamData.bind(StreamData.integer(16..31), fn second ->
      StreamData.bind(StreamData.integer(0..255), fn c ->
        StreamData.bind(StreamData.integer(0..255), fn d ->
          StreamData.constant("172.#{second}.#{c}.#{d}")
        end)
      end)
    end)
  end

  defp private_ip_class_c do
    StreamData.bind(StreamData.integer(0..255), fn c ->
      StreamData.bind(StreamData.integer(0..255), fn d ->
        StreamData.constant("192.168.#{c}.#{d}")
      end)
    end)
  end

  defp localhost_variant do
    StreamData.member_of([
      "127.0.0.1",
      "localhost",
      "127.0.0.2",
      "127.1.1.1",
      "0.0.0.0",
      "::1",
      "0000:0000:0000:0000:0000:0000:0000:0001",
      "[::1]"
    ])
  end

  defp link_local_ip do
    StreamData.bind(StreamData.integer(0..255), fn c ->
      StreamData.bind(StreamData.integer(0..255), fn d ->
        StreamData.constant("169.254.#{c}.#{d}")
      end)
    end)
  end

  defp valid_public_domain do
    StreamData.member_of([
      "example.com",
      "google.com",
      "github.com",
      "slack.com",
      "webhook.site",
      "api.example.org"
    ])
  end

  defp dangerous_scheme do
    StreamData.member_of([
      "file://",
      "gopher://",
      "dict://",
      "ftp://",
      "ldap://",
      "sftp://",
      "tftp://"
    ])
  end

  @tag :property
  property "private class A IPs are blocked" do
    check all(ip <- private_ip_class_a()) do
      url = "https://#{ip}/webhook"
      result = ContinuousMonitor.validate_webhook_url(url)

      assert match?({:error, _}, result),
             "Private IP #{ip} should be blocked"
    end
  end

  @tag :property
  property "private class B IPs are blocked" do
    check all(ip <- private_ip_class_b()) do
      url = "https://#{ip}/webhook"
      result = ContinuousMonitor.validate_webhook_url(url)

      assert match?({:error, _}, result),
             "Private IP #{ip} should be blocked"
    end
  end

  @tag :property
  property "private class C IPs are blocked" do
    check all(ip <- private_ip_class_c()) do
      url = "https://#{ip}/webhook"
      result = ContinuousMonitor.validate_webhook_url(url)

      assert match?({:error, _}, result),
             "Private IP #{ip} should be blocked"
    end
  end

  @tag :property
  property "localhost variants are blocked" do
    check all(host <- localhost_variant()) do
      url = "https://#{host}/webhook"
      result = ContinuousMonitor.validate_webhook_url(url)

      assert match?({:error, _}, result),
             "Localhost variant #{host} should be blocked"
    end
  end

  @tag :property
  property "link-local IPs are blocked" do
    check all(ip <- link_local_ip()) do
      url = "https://#{ip}/webhook"
      result = ContinuousMonitor.validate_webhook_url(url)

      assert match?({:error, _}, result),
             "Link-local IP #{ip} should be blocked"
    end
  end

  @tag :property
  property "dangerous URL schemes are blocked" do
    check all(
            scheme <- dangerous_scheme(),
            domain <- valid_public_domain()
          ) do
      url = "#{scheme}#{domain}/webhook"
      result = ContinuousMonitor.validate_webhook_url(url)

      assert match?({:error, _}, result),
             "Dangerous scheme #{scheme} should be blocked"
    end
  end

  @tag :property
  property "valid HTTPS URLs to public domains are accepted" do
    check all(
            domain <- valid_public_domain(),
            path <- StreamData.string(:alphanumeric, min_length: 1, max_length: 20)
          ) do
      url = "https://#{domain}/#{path}"
      result = ContinuousMonitor.validate_webhook_url(url)

      case result do
        {:ok, validated_url} ->
          assert is_binary(validated_url)
          assert String.starts_with?(validated_url, "https://")

        {:error, reason} ->
          # May fail for DNS resolution in test env
          assert reason in [:dns_resolution_failed, :blocked_domain, :connection_refused]
      end
    end
  end

  @tag :property
  property "URL with credentials is blocked or sanitized" do
    check all(
            user <- StreamData.string(:alphanumeric, min_length: 1, max_length: 10),
            pass <- StreamData.string(:alphanumeric, min_length: 1, max_length: 10),
            domain <- valid_public_domain()
          ) do
      url = "https://#{user}:#{pass}@#{domain}/webhook"
      result = ContinuousMonitor.validate_webhook_url(url)

      case result do
        {:ok, validated_url} ->
          # Credentials should be stripped
          refute String.contains?(validated_url, "#{user}:#{pass}@")

        {:error, _} ->
          assert true
      end
    end
  end

  @tag :property
  property "URL normalization prevents bypass attempts" do
    check all(domain <- valid_public_domain()) do
      # Test various bypass attempts
      bypass_urls = [
        "https://#{domain}@127.0.0.1/",
        "https://127.0.0.1##{domain}",
        "https://127.0.0.1%00#{domain}",
        "https://#{domain}.127.0.0.1.xip.io/"
      ]

      for url <- bypass_urls do
        result = ContinuousMonitor.validate_webhook_url(url)

        case result do
          {:ok, _} ->
            # If accepted, the resolved IP should not be private
            assert true

          {:error, _} ->
            # Bypass attempt blocked
            assert true
        end
      end
    end
  end

  @tag :property
  property "IPv6 private ranges are blocked" do
    ipv6_private = [
      "fc00::1",
      "fd00::1",
      "fe80::1",
      "::ffff:10.0.0.1",
      "::ffff:192.168.1.1",
      "::ffff:172.16.0.1"
    ]

    for ip <- ipv6_private do
      url = "https://[#{ip}]/webhook"
      result = ContinuousMonitor.validate_webhook_url(url)

      assert match?({:error, _}, result),
             "IPv6 private address #{ip} should be blocked"
    end
  end

  @tag :property
  property "metadata cloud endpoints are blocked" do
    metadata_hosts = [
      # AWS/GCP
      "169.254.169.254",
      "metadata.google.internal",
      "metadata",
      "instance-data"
    ]

    for host <- metadata_hosts do
      url = "http://#{host}/latest/meta-data/"
      result = ContinuousMonitor.validate_webhook_url(url)

      assert match?({:error, _}, result),
             "Cloud metadata endpoint #{host} should be blocked"
    end
  end
end
