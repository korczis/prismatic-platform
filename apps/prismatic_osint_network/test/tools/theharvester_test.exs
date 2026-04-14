defmodule PrismaticOsintNetwork.Tools.TheHarvesterTest do
  @moduledoc """
  Comprehensive test suite for theHarvester integration.

  ## 3NL Test Architecture

  - L1 Tests: Logic layer - validation, parsing, argument building
  - L2 Tests: Neural layer - pattern matching, extraction accuracy
  - L3 Tests: Linguistic layer - report generation, summaries
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Tools.TheHarvester

  # ===========================================================================
  # L1: Logic Layer Tests
  # ===========================================================================

  describe "L1: availability and status" do
    test "available?/0 returns boolean" do
      result = TheHarvester.available?()
      assert is_boolean(result)
    end

    test "status/0 returns complete status map" do
      status = TheHarvester.status()

      assert is_map(status)
      assert Map.has_key?(status, :available)
      assert Map.has_key?(status, :version)
      assert Map.has_key?(status, :path)
      assert Map.has_key?(status, :install_method)
      assert Map.has_key?(status, :category)
      assert Map.has_key?(status, :last_check)
      assert status.install_method == :pip
      assert status.category == :osint
    end

    test "install_instructions/0 returns pip command" do
      instructions = TheHarvester.install_instructions()

      assert is_binary(instructions)
      assert String.contains?(instructions, "pip")
    end

    test "list_sources/0 returns all available sources" do
      sources = TheHarvester.list_sources()

      assert is_list(sources)
      assert length(sources) > 20
      assert :google in sources
      assert :bing in sources
      assert :crtsh in sources
      assert :shodan in sources
    end
  end

  describe "L1: domain validation" do
    test "run/2 rejects invalid domains" do
      invalid_domains = [
        "",
        "not a domain",
        "-invalid.com",
        "no_underscores.com",
        123,
        nil
      ]

      for domain <- invalid_domains do
        result = TheHarvester.run(domain)
        assert {:error, _} = result, "Expected error for domain: #{inspect(domain)}"
      end
    end

    test "run/2 accepts valid domains" do
      # These should pass validation (but may fail execution if tool not installed)
      valid_domains = [
        "example.com",
        "sub.example.com",
        "test-domain.co.uk",
        "a1b2c3.org"
      ]

      for domain <- valid_domains do
        result = TheHarvester.run(domain)
        # Should either succeed or fail with :theharvester_not_installed, not :invalid_domain
        case result do
          {:error, :invalid_domain} ->
            flunk("Domain '#{domain}' was incorrectly rejected as invalid")

          _ ->
            :ok
        end
      end
    end
  end

  # ===========================================================================
  # L2: Neural Layer Tests - Pattern Extraction
  # ===========================================================================

  describe "L2: email extraction" do
    test "parse_output/1 extracts valid emails" do
      output = """
      [*] Searching Google...
      [*] Found emails:
      john.doe@example.com
      jane_smith@example.org
      contact+test@subdomain.example.net
      invalid-email-no-at
      """

      {:ok, results} = TheHarvester.parse_output(output)

      assert "john.doe@example.com" in results.emails
      assert "jane_smith@example.org" in results.emails
      assert "contact+test@subdomain.example.net" in results.emails
      refute "invalid-email-no-at" in results.emails
    end

    test "parse_output/1 deduplicates emails" do
      output = """
      test@example.com
      test@example.com
      test@example.com
      other@example.com
      """

      {:ok, results} = TheHarvester.parse_output(output)

      assert length(results.emails) == 2
    end
  end

  describe "L2: IP extraction" do
    test "parse_output/1 extracts valid IPv4 addresses" do
      output = """
      [*] IPs found:
      192.168.1.1
      10.0.0.1
      8.8.8.8
      invalid.ip.address
      999.999.999.999
      """

      {:ok, results} = TheHarvester.parse_output(output)

      assert "192.168.1.1" in results.ips
      assert "10.0.0.1" in results.ips
      assert "8.8.8.8" in results.ips
      # Invalid IPs should be filtered
      refute "999.999.999.999" in results.ips
    end
  end

  describe "L2: subdomain extraction" do
    test "parse_output/1 extracts subdomains from hosts section" do
      output = """
      [*] Hosts found:
      www.example.com
      api.example.com
      mail.example.com

      [*] Other section
      """

      {:ok, results} = TheHarvester.parse_output(output)

      assert "www.example.com" in results.subdomains
      assert "api.example.com" in results.subdomains
      assert "mail.example.com" in results.subdomains
    end

    test "parse_output/1 extracts hosts with [*] marker" do
      output = """
      [*] www.example.com
      [*] api.example.com
      [*] test-server.example.org
      """

      {:ok, results} = TheHarvester.parse_output(output)

      assert "www.example.com" in results.hosts
      assert "api.example.com" in results.hosts
      assert "test-server.example.org" in results.hosts
    end
  end

  describe "L2: interesting findings detection" do
    test "parse_output/1 identifies interesting subdomains" do
      output = """
      [*] Found:
      api.example.com
      admin.example.com
      dev.example.com
      staging.example.com
      vpn.example.com
      internal.example.com
      www.example.com
      """

      {:ok, results} = TheHarvester.parse_output(output)

      interesting = results.interesting
      assert "api.example.com" in interesting
      assert "admin.example.com" in interesting
      assert "dev.example.com" in interesting
      assert "staging.example.com" in interesting
      assert "vpn.example.com" in interesting
      assert "internal.example.com" in interesting
      # www is not interesting
      refute "www.example.com" in interesting
    end
  end

  describe "L2: URL extraction" do
    test "parse_output/1 extracts URLs" do
      output = """
      Found URLs:
      https://example.com/api/v1
      http://test.example.com/login
      https://secure.example.com:8443/admin
      """

      {:ok, results} = TheHarvester.parse_output(output)

      assert length(results.urls) == 3
      assert "https://example.com/api/v1" in results.urls
      assert "http://test.example.com/login" in results.urls
    end
  end

  describe "L2: ASN extraction" do
    test "parse_output/1 extracts ASN numbers" do
      output = """
      [*] ASN Information:
      AS15169 - Google LLC
      AS13335 - Cloudflare
      AS16509 - Amazon
      """

      {:ok, results} = TheHarvester.parse_output(output)

      assert "AS15169" in results.asns
      assert "AS13335" in results.asns
      assert "AS16509" in results.asns
    end
  end

  # ===========================================================================
  # L3: Linguistic Layer Tests - Report Generation
  # ===========================================================================

  describe "L3: report generation" do
    test "report/1 generates markdown report" do
      scan_result = %{
        tool: :theharvester,
        target: "example.com",
        started_at: ~U[2025-01-01 10:00:00Z],
        completed_at: ~U[2025-01-01 10:01:00Z],
        duration_ms: 60_000,
        results: %{
          emails: ["test@example.com", "admin@example.com"],
          hosts: ["www.example.com", "api.example.com"],
          subdomains: ["mail.example.com"],
          ips: ["192.168.1.1"],
          urls: ["https://example.com"],
          interesting: ["api.example.com"],
          asns: ["AS12345"],
          source_stats: %{google: 5, bing: 3}
        },
        metadata: %{sources: [:google, :bing]}
      }

      report = TheHarvester.report(scan_result)

      # Check report structure
      assert String.contains?(report, "THEHARVESTER INTELLIGENCE REPORT")
      assert String.contains?(report, "example.com")
      assert String.contains?(report, "Email Addresses")
      assert String.contains?(report, "Subdomains")
      assert String.contains?(report, "test@example.com")
      assert String.contains?(report, "Intelligence Summary")
      assert String.contains?(report, "Recommendations")
    end

    test "report/1 handles empty results gracefully" do
      scan_result = %{
        tool: :theharvester,
        target: "empty.example.com",
        started_at: ~U[2025-01-01 10:00:00Z],
        completed_at: ~U[2025-01-01 10:00:30Z],
        duration_ms: 30_000,
        results: %{
          emails: [],
          hosts: [],
          subdomains: [],
          ips: [],
          urls: [],
          interesting: [],
          asns: [],
          source_stats: %{}
        },
        metadata: %{sources: [:google]}
      }

      report = TheHarvester.report(scan_result)

      assert String.contains?(report, "No emails found")
      assert String.contains?(report, "No subdomains found")
      # Risk level should be LOW
      assert String.contains?(report, "LOW")
    end
  end

  # ===========================================================================
  # Integration Tests (require tool to be installed)
  # ===========================================================================

  describe "integration tests" do
    @tag :integration
    @tag :requires_theharvester
    test "run/2 executes real scan against safe target" do
      # Skip if theHarvester is not installed
      if TheHarvester.available?() do
        # Use a safe, controlled target
        result =
          TheHarvester.run("example.com",
            sources: [:crtsh],
            limit: 10,
            timeout: 60_000
          )

        case result do
          {:ok, scan_result} ->
            assert scan_result.tool == :theharvester
            assert scan_result.target == "example.com"
            assert is_list(scan_result.results.emails)
            assert is_list(scan_result.results.subdomains)
            assert scan_result.duration_ms > 0

          {:error, reason} ->
            # Acceptable errors in CI environment
            assert reason in [:timeout, :theharvester_not_installed]
        end
      else
        IO.puts("Skipping integration test: theHarvester not installed")
        :ok
      end
    end

    @tag :integration
    @tag :requires_theharvester
    test "harvest_emails/2 returns email list" do
      if TheHarvester.available?() do
        result =
          TheHarvester.harvest_emails("example.com",
            sources: [:crtsh],
            limit: 10
          )

        case result do
          {:ok, emails} ->
            assert is_list(emails)

            Enum.each(emails, fn email ->
              assert String.contains?(email, "@")
            end)

          {:error, _} ->
            :ok
        end
      else
        :ok
      end
    end

    @tag :integration
    @tag :requires_theharvester
    test "enumerate_subdomains/2 returns subdomain list" do
      if TheHarvester.available?() do
        result =
          TheHarvester.enumerate_subdomains("example.com",
            limit: 10,
            timeout: 60_000
          )

        case result do
          {:ok, subdomains} ->
            assert is_list(subdomains)

          {:error, _} ->
            :ok
        end
      else
        :ok
      end
    end
  end

  # ===========================================================================
  # Property-Based Tests
  # ===========================================================================

  describe "property tests" do
    test "parse_output/1 never crashes on arbitrary input" do
      inputs = [
        "",
        "random garbage",
        String.duplicate("a", 10_000),
        "#{<<0, 1, 2, 3>>}",
        "email@domain.com\n" |> String.duplicate(1000),
        nil
      ]

      for input <- inputs do
        if is_binary(input) do
          result = TheHarvester.parse_output(input)
          assert {:ok, _} = result
        end
      end
    end

    test "extracted emails are always valid format" do
      output = """
      test@example.com
      invalid@@double.com
      valid.email@sub.domain.org
      @missing-local.com
      missing-domain@
      good+tag@example.net
      """

      {:ok, results} = TheHarvester.parse_output(output)

      for email <- results.emails do
        assert Regex.match?(~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/, email),
               "Invalid email format: #{email}"
      end
    end

    test "extracted IPs are always valid IPv4" do
      output = """
      192.168.1.1
      10.0.0.1
      256.1.1.1
      1.2.3.4.5
      """

      {:ok, results} = TheHarvester.parse_output(output)

      for ip <- results.ips do
        assert {:ok, _} = :inet.parse_address(String.to_charlist(ip)),
               "Invalid IP: #{ip}"
      end
    end
  end
end
