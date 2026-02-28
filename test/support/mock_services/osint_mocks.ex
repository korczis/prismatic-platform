defmodule PrismaticPlatform.MockServices.OSINTMocks do
  @moduledoc """
  OSINT API mock services for E2E testing.

  Provides realistic mock responses for:
  - Shodan API (IP intelligence, host search, vulnerabilities)
  - Censys API (certificate search, host enumeration)
  - VirusTotal API (file/URL analysis, reputation)
  - Czech APIs (ARES business registry, Justice court cases, ISIR insolvency)

  ## Features

  - **Realistic data** - Matches actual API response formats
  - **Configurable scenarios** - Success, errors, rate limiting
  - **Request verification** - Assert API calls were made correctly
  - **Performance simulation** - Latency injection

  ## Usage

  ```elixir
  # Configure Shodan mock
  OSINTMocks.configure_shodan(
    scenario: :success,
    latency_ms: 100,
    ip: "8.8.8.8",
    data: %{org: "Google LLC", ports: [443, 80]}
  )

  # Make request (would normally go through HTTP client)
  {:ok, response} = OSINTMocks.shodan_host_lookup("8.8.8.8")

  # Verify request was made
  assert OSINTMocks.shodan_requests() |> length() == 1
  ```
  """

  alias PrismaticPlatform.MockServices

  ## Shodan API Mocks

  @doc """
  Configures Shodan API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:ip` - IP address for host lookup
  - `:data` - Custom response data
  """
  def configure_shodan(opts \\ []) do
    MockServices.configure(:shodan, opts)
  end

  @doc "Simulates Shodan host lookup"
  def shodan_host_lookup(ip, opts \\ []) do
    MockServices.request(:shodan, "/shodan/host/#{ip}", %{}, opts)
  end

  @doc "Simulates Shodan host search"
  def shodan_host_search(query, opts \\ []) do
    MockServices.request(:shodan, "/shodan/host/search", %{query: query}, opts)
  end

  @doc "Gets all Shodan requests"
  def shodan_requests do
    MockServices.get_requests(:shodan)
  end

  ## Censys API Mocks

  @doc """
  Configures Censys API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:data` - Custom response data
  """
  def configure_censys(opts \\ []) do
    MockServices.configure(:censys, opts)
  end

  @doc "Simulates Censys view API"
  def censys_view(resource_type, resource_id, opts \\ []) do
    MockServices.request(:censys, "/api/v2/#{resource_type}/#{resource_id}", %{}, opts)
  end

  @doc "Simulates Censys search API"
  def censys_search(resource_type, query, opts \\ []) do
    MockServices.request(:censys, "/api/v2/#{resource_type}/search", %{q: query}, opts)
  end

  @doc "Gets all Censys requests"
  def censys_requests do
    MockServices.get_requests(:censys)
  end

  ## VirusTotal API Mocks

  @doc """
  Configures VirusTotal API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:reputation` - Reputation score (0-100)
  - `:malicious_count` - Number of engines detecting malware
  """
  def configure_virustotal(opts \\ []) do
    MockServices.configure(:virustotal, opts)
  end

  @doc "Simulates VirusTotal file report"
  def virustotal_file_report(file_hash, opts \\ []) do
    MockServices.request(:virustotal, "/api/v3/files/#{file_hash}", %{}, opts)
  end

  @doc "Simulates VirusTotal URL report"
  def virustotal_url_report(url_id, opts \\ []) do
    MockServices.request(:virustotal, "/api/v3/urls/#{url_id}", %{}, opts)
  end

  @doc "Simulates VirusTotal domain report"
  def virustotal_domain_report(domain, opts \\ []) do
    MockServices.request(:virustotal, "/api/v3/domains/#{domain}", %{}, opts)
  end

  @doc "Gets all VirusTotal requests"
  def virustotal_requests do
    MockServices.get_requests(:virustotal)
  end

  ## Czech ARES (Business Registry) Mocks

  @doc """
  Configures ARES API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:ico` - Czech business ID
  - `:company_data` - Custom company data
  """
  def configure_ares(opts \\ []) do
    MockServices.configure(:ares, opts)
  end

  @doc "Simulates ARES ekonomické subjekty lookup"
  def ares_economic_subject(ico, opts \\ []) do
    MockServices.request(:ares, "/ekonomicke-subjekty/#{ico}", %{}, opts)
  end

  @doc "Simulates ARES vyhledání lookup"
  def ares_search(query, opts \\ []) do
    MockServices.request(:ares, "/vyhledani", %{dotaz: query}, opts)
  end

  @doc "Gets all ARES requests"
  def ares_requests do
    MockServices.get_requests(:ares)
  end

  ## Czech Justice (Court Cases) Mocks

  @doc """
  Configures Justice API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:case_number` - Court case number
  - `:case_data` - Custom case data
  """
  def configure_justice(opts \\ []) do
    MockServices.configure(:justice, opts)
  end

  @doc "Simulates Justice API case lookup"
  def justice_case_lookup(case_number, opts \\ []) do
    MockServices.request(:justice, "/api/v1/case/#{case_number}", %{}, opts)
  end

  @doc "Simulates Justice API search"
  def justice_search(params, opts \\ []) do
    MockServices.request(:justice, "/api/v1/search", params, opts)
  end

  @doc "Gets all Justice requests"
  def justice_requests do
    MockServices.get_requests(:justice)
  end

  ## Czech ISIR (Insolvency Register) Mocks

  @doc """
  Configures ISIR API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:bc` - Bankruptcy case number
  - `:case_data` - Custom insolvency data
  """
  def configure_isir(opts \\ []) do
    MockServices.configure(:isir, opts)
  end

  @doc "Simulates ISIR API case lookup"
  def isir_case_lookup(bc, opts \\ []) do
    MockServices.request(:isir, "/api/v1/case/#{bc}", %{}, opts)
  end

  @doc "Simulates ISIR API debtor search"
  def isir_debtor_search(params, opts \\ []) do
    MockServices.request(:isir, "/api/v1/debtor/search", params, opts)
  end

  @doc "Gets all ISIR requests"
  def isir_requests do
    MockServices.get_requests(:isir)
  end

  ## Bulk Configuration

  @doc """
  Configures all OSINT mocks with the same scenario.

  Useful for setting up test environment quickly.

  ## Examples

      OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 100)
  """
  def configure_all_osint(opts \\ []) do
    configure_shodan(opts)
    configure_censys(opts)
    configure_virustotal(opts)
    configure_ares(opts)
    configure_justice(opts)
    configure_isir(opts)
  end

  @doc """
  Clears all OSINT request logs.
  """
  def clear_all_osint_requests do
    MockServices.clear_requests(:shodan)
    MockServices.clear_requests(:censys)
    MockServices.clear_requests(:virustotal)
    MockServices.clear_requests(:ares)
    MockServices.clear_requests(:justice)
    MockServices.clear_requests(:isir)
  end
end
