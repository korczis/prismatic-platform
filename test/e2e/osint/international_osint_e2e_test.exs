defmodule PrismaticWeb.E2E.OSINT.InternationalTest do
  @moduledoc """
  E2E tests for International OSINT operations.

  Tests international OSINT platforms:
  - Shodan IP/host intelligence
  - Censys certificate/host search
  - VirusTotal malware analysis
  - Domain intelligence gathering
  - Email breach database lookups
  - Social media OSINT
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.OSINTMocks

  @moduletag :e2e
  @moduletag :osint
  @moduletag :international
  @moduletag timeout: 90_000

  setup do
    {:ok, mock_server} = PrismaticPlatform.MockServices.start_link(log_requests: true)

    # Configure all international OSINT mocks
    OSINTMocks.configure_shodan(scenario: :success, latency_ms: 200)
    OSINTMocks.configure_censys(scenario: :success, latency_ms: 180)
    OSINTMocks.configure_virustotal(scenario: :success, latency_ms: 250)

    on_exit(fn -> PrismaticPlatform.MockServices.stop(mock_server) end)

    {:ok, mock_server: mock_server}
  end

  @tag :smoke
  @tag :authenticated
  feature "queries Shodan for IP intelligence", %{session: session} do
    # Configure Shodan mock response
    OSINTMocks.configure_shodan(
      scenario: :success,
      latency_ms: 200,
      response_data: %{
        ip: "8.8.8.8",
        hostnames: ["dns.google"],
        ports: [53, 443],
        vulns: [],
        org: "Google LLC",
        asn: "AS15169",
        country_name: "United States"
      }
    )

    session
    |> visit("/osint/international")
    |> click(link("Shodan"))
    |> fill_in(text_field("IP Address"), with: "8.8.8.8")
    |> click(button("Search Shodan"))
    |> wait_for_text("dns.google", timeout: 5000)

    # Verify Shodan results
    session
    |> assert_has(css(".ip-address", text: "8.8.8.8"))
    |> assert_has(css(".hostname", text: "dns.google"))
    |> assert_has(css(".organization", text: "Google LLC"))
    |> assert_has(css(".asn", text: "AS15169"))
    |> assert_has(css(".open-ports", text: "53, 443"))
  end

  @tag :authenticated
  test "queries Shodan with vulnerable host", %{session: session} do
    OSINTMocks.configure_shodan(
      scenario: :success,
      latency_ms: 200,
      response_data: %{
        ip: "192.0.2.1",
        ports: [22, 80, 443],
        vulns: ["CVE-2021-44228", "CVE-2022-12345"],
        org: "Example Corp",
        asn: "AS12345"
      }
    )

    session
    |> visit("/osint/international/shodan")
    |> fill_in(text_field("IP Address"), with: "192.0.2.1")
    |> click(button("Search Shodan"))
    |> wait_for_text("CVE-2021-44228", timeout: 5000)

    # Verify vulnerability alerts
    session
    |> assert_has(css(".vulnerability.high", text: "CVE-2021-44228"))
    |> assert_has(css(".vulnerability-count", text: "2"))
    |> assert_has(css(".alert-danger", text: "Vulnerabilities detected"))
  end

  @tag :authenticated
  test "searches Censys for certificate information", %{session: session} do
    OSINTMocks.configure_censys(
      scenario: :success,
      latency_ms: 180,
      response_data: %{
        parsed: %{
          subject_dn: "CN=example.com",
          issuer_dn: "CN=Let's Encrypt Authority X3",
          validity: %{
            start: "2024-01-15T00:00:00Z",
            end: "2024-04-15T23:59:59Z"
          },
          names: ["example.com", "www.example.com"]
        }
      }
    )

    session
    |> visit("/osint/international/censys")
    |> fill_in(text_field("Domain"), with: "example.com")
    |> select_dropdown("#search-type", "Certificates")
    |> click(button("Search Censys"))
    |> wait_for_text("Let's Encrypt", timeout: 5000)

    # Verify certificate details
    session
    |> assert_has(css(".cert-subject", text: "CN=example.com"))
    |> assert_has(css(".cert-issuer", text: "Let's Encrypt"))
    |> assert_has(css(".cert-san", text: "www.example.com"))
  end

  @tag :authenticated
  test "searches Censys for host information", %{session: session} do
    OSINTMocks.configure_censys(
      scenario: :success,
      latency_ms: 180,
      response_data: %{
        ip: "93.184.216.34",
        services: [
          %{port: 80, service_name: "HTTP"},
          %{port: 443, service_name: "HTTPS"}
        ],
        location: %{
          country: "United States",
          city: "Norwell"
        }
      }
    )

    session
    |> visit("/osint/international/censys")
    |> fill_in(text_field("IP Address"), with: "93.184.216.34")
    |> select_dropdown("#search-type", "Hosts")
    |> click(button("Search Censys"))
    |> wait_for_text("93.184.216.34", timeout: 5000)

    # Verify host details
    session
    |> assert_has(css(".host-ip", text: "93.184.216.34"))
    |> assert_has(css(".service", text: "HTTP"))
    |> assert_has(css(".service", text: "HTTPS"))
    |> assert_has(css(".location-country", text: "United States"))
  end

  @tag :authenticated
  test "analyzes file with VirusTotal", %{session: session} do
    OSINTMocks.configure_virustotal(
      scenario: :success,
      latency_ms: 250,
      response_data: %{
        data: %{
          attributes: %{
            last_analysis_stats: %{
              malicious: 0,
              suspicious: 0,
              undetected: 65,
              harmless: 0
            },
            sha256: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
            meaningful_name: "test_document.pdf"
          }
        }
      }
    )

    session
    |> visit("/osint/international/virustotal")
    |> fill_in(text_field("File Hash"), with: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
    |> click(button("Analyze Hash"))
    |> wait_for_text("test_document.pdf", timeout: 5000)

    # Verify analysis results
    session
    |> assert_has(css(".file-name", text: "test_document.pdf"))
    |> assert_has(css(".detection-ratio", text: "0/65"))
    |> assert_has(css(".status.clean", text: "Clean"))
  end

  @tag :authenticated
  test "analyzes malicious file with VirusTotal", %{session: session} do
    OSINTMocks.configure_virustotal(
      scenario: :malware_detected,
      latency_ms: 250,
      response_data: %{
        data: %{
          attributes: %{
            last_analysis_stats: %{
              malicious: 45,
              suspicious: 5,
              undetected: 15,
              harmless: 0
            },
            sha256: "44d88612fea8a8f36de82e1278abb02f",
            meaningful_name: "malware.exe"
          }
        }
      }
    )

    session
    |> visit("/osint/international/virustotal")
    |> fill_in(text_field("File Hash"), with: "44d88612fea8a8f36de82e1278abb02f")
    |> click(button("Analyze Hash"))
    |> wait_for_text("malware.exe", timeout: 5000)

    # Verify malware detection
    session
    |> assert_has(css(".file-name", text: "malware.exe"))
    |> assert_has(css(".detection-ratio", text: "45/65"))
    |> assert_has(css(".status.malicious", text: "Malicious"))
    |> assert_has(css(".alert-danger", text: "Malware detected"))
  end

  @tag :authenticated
  test "performs domain intelligence gathering", %{session: session} do
    # Configure multiple services for domain intelligence
    OSINTMocks.configure_shodan(
      scenario: :success,
      response_data: %{
        domain: "example.com",
        dns: %{
          A: ["93.184.216.34"],
          MX: ["mail.example.com"],
          NS: ["ns1.example.com", "ns2.example.com"]
        }
      }
    )

    OSINTMocks.configure_censys(
      scenario: :success,
      response_data: %{subdomains: ["www.example.com", "api.example.com"]}
    )

    session
    |> visit("/osint/international/domain-intelligence")
    |> fill_in(text_field("Domain"), with: "example.com")
    |> click(button("Gather Intelligence"))
    |> wait_for_text("Intelligence gathering complete", timeout: 10_000)

    # Verify DNS records
    session
    |> assert_has(css(".dns-record.a", text: "93.184.216.34"))
    |> assert_has(css(".dns-record.mx", text: "mail.example.com"))
    |> assert_has(css(".dns-record.ns", text: "ns1.example.com"))

    # Verify subdomain enumeration
    session
    |> assert_has(css(".subdomain", text: "www.example.com"))
    |> assert_has(css(".subdomain", text: "api.example.com"))
  end

  @tag :authenticated
  test "checks email in breach databases", %{session: session} do
    OSINTMocks.configure_haveibeenpwned(
      scenario: :breaches_found,
      latency_ms: 200,
      response_data: [
        %{
          Name: "LinkedIn",
          BreachDate: "2021-06-22",
          PwnCount: 700_000_000,
          DataClasses: ["Email addresses", "Passwords"]
        },
        %{
          Name: "Adobe",
          BreachDate: "2013-10-04",
          PwnCount: 153_000_000,
          DataClasses: ["Email addresses", "Passwords", "Password hints"]
        }
      ]
    )

    session
    |> visit("/osint/international/breach-check")
    |> fill_in(text_field("Email"), with: "test@example.com")
    |> click(button("Check Breaches"))
    |> wait_for_text("LinkedIn", timeout: 5000)

    # Verify breach results
    session
    |> assert_has(css(".breach-count", text: "2 breaches found"))
    |> assert_has(css(".breach.linkedin"))
    |> assert_has(css(".breach.adobe"))
    |> assert_has(css(".breach-date", text: "2021-06-22"))
    |> assert_has(css(".compromised-data", text: "Email addresses, Passwords"))
  end

  @tag :authenticated
  test "searches social media profiles", %{session: session} do
    OSINTMocks.configure_social_lookup(
      scenario: :success,
      latency_ms: 300,
      response_data: %{
        profiles: [
          %{platform: "Twitter", username: "testuser", url: "https://twitter.com/testuser"},
          %{platform: "LinkedIn", username: "testuser", url: "https://linkedin.com/in/testuser"},
          %{platform: "GitHub", username: "testuser", url: "https://github.com/testuser"}
        ]
      }
    )

    session
    |> visit("/osint/international/social-lookup")
    |> fill_in(text_field("Username or Email"), with: "testuser")
    |> click(button("Find Profiles"))
    |> wait_for_text("3 profiles found", timeout: 5000)

    # Verify social profiles
    session
    |> assert_has(css(".profile.twitter"))
    |> assert_has(css(".profile.linkedin"))
    |> assert_has(css(".profile.github"))
    |> assert_has(link("View on Twitter"))
  end

  @tag :authenticated
  test "aggregates multi-platform intelligence", %{session: session} do
    # Configure all international sources
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 200)

    session
    |> visit("/osint/international/comprehensive")
    |> fill_in(text_field("Target"), with: "example.com")
    |> select_dropdown("#target-type", "Domain")
    |> click(button("Run Comprehensive Intelligence"))
    |> wait_for_text("Gathering intelligence from 6 sources...", timeout: 3000)

    # Wait for all sources to complete
    session
    |> wait_for_text("Intelligence gathering complete", timeout: 20_000)

    # Verify all source results
    session
    |> assert_has(css(".source-result.shodan.complete"))
    |> assert_has(css(".source-result.censys.complete"))
    |> assert_has(css(".source-result.virustotal.complete"))

    # Verify intelligence summary
    session
    |> assert_has(css(".intelligence-summary"))
    |> assert_has(css(".total-findings"))
    |> assert_has(css(".risk-score"))
  end

  @tag :authenticated
  test "handles rate limiting from Shodan", %{session: session} do
    OSINTMocks.configure_shodan(scenario: :rate_limited)

    session
    |> visit("/osint/international/shodan")
    |> fill_in(text_field("IP Address"), with: "8.8.8.8")
    |> click(button("Search Shodan"))
    |> wait_for_text("Rate limit exceeded", timeout: 5000)
    |> assert_has(css(".alert-warning", text: "API rate limit exceeded"))
    |> assert_has(css(".retry-after", text: ~r/\d+ seconds/))
  end

  @tag :authenticated
  test "exports international OSINT report", %{session: session} do
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 200)

    session
    |> visit("/osint/international/comprehensive")
    |> fill_in(text_field("Target"), with: "example.com")
    |> select_dropdown("#target-type", "Domain")
    |> click(button("Run Comprehensive Intelligence"))
    |> wait_for_text("Intelligence gathering complete", timeout: 20_000)
    |> click(button("Export Report"))
    |> assert_has(css(".export-modal"))

    # Configure export
    session
    |> select_dropdown("#format", "JSON")
    |> check(css("#include-raw-data"))
    |> click(button("Download"))
    |> wait_for_text("Export started", timeout: 3000)
  end

  @tag :authenticated
  test "monitors target over time", %{session: session} do
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 200)

    session
    |> visit("/osint/international/comprehensive")
    |> fill_in(text_field("Target"), with: "8.8.8.8")
    |> select_dropdown("#target-type", "IP Address")
    |> click(button("Run Comprehensive Intelligence"))
    |> wait_for_text("Intelligence gathering complete", timeout: 20_000)
    |> click(button("Monitor Target"))
    |> assert_has(css(".monitoring-modal"))

    # Configure monitoring
    session
    |> fill_in(text_field("Monitor Name"), with: "Google DNS Monitoring")
    |> select_dropdown("#check-frequency", "Daily")
    |> check(css("#alert-on-new-vulns"))
    |> check(css("#alert-on-port-changes"))
    |> click(button("Start Monitoring"))
    |> assert_has(css(".alert-success", text: "Monitoring started"))
  end
end
