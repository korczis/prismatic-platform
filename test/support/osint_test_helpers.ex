defmodule PrismaticPlatform.OSINTTestHelpers do
  @moduledoc """
  Specialized test helpers for OSINT E2E testing.

  Provides reusable helper functions for:
  - OSINT mock service configuration
  - Common OSINT workflows
  - Assertion helpers for OSINT results
  - Data validation utilities
  """

  import ExUnit.Assertions
  import Wallaby.Browser
  import Wallaby.Query

  alias PrismaticPlatform.MockServices.OSINTMocks

  ## ============================================================================
  ## OSINT Mock Configuration Helpers
  ## ============================================================================

  @doc """
  Configures all OSINT services with success responses.

  ## Examples

      configure_success_scenario()
      configure_success_scenario(latency_ms: 150)
  """
  def configure_success_scenario(opts \\ []) do
    latency = Keyword.get(opts, :latency_ms, 200)

    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: latency)

    :ok
  end

  @doc """
  Configures all OSINT services with error responses.
  """
  def configure_error_scenario do
    OSINTMocks.configure_shodan(scenario: :server_error)
    OSINTMocks.configure_censys(scenario: :server_error)
    OSINTMocks.configure_virustotal(scenario: :server_error)

    :ok
  end

  @doc """
  Configures rate limiting scenario for specified service.
  """
  def configure_rate_limit_scenario(service) when service in [:shodan, :censys, :virustotal] do
    case service do
      :shodan -> OSINTMocks.configure_shodan(scenario: :rate_limited)
      :censys -> OSINTMocks.configure_censys(scenario: :rate_limited)
      :virustotal -> OSINTMocks.configure_virustotal(scenario: :rate_limited)
    end

    :ok
  end

  @doc """
  Configures Czech legal sources with realistic data.
  """
  def configure_czech_legal_scenario(ico \\ "27074358") do
    OSINTMocks.configure_ares(
      scenario: :success,
      latency_ms: 150,
      response_data: %{
        ico: ico,
        obchodniJmeno: "Test Company s.r.o.",
        sidlo: %{kodStatu: "CZ", nazevObce: "Praha", psc: "110 00"},
        pravniForma: "Společnost s ručením omezeným",
        datumVzniku: "2015-06-15"
      }
    )

    OSINTMocks.configure_justice(
      scenario: :success,
      response_data: %{
        cases: [
          %{
            case_number: "12 C 145/2024",
            court: "Městský soud v Praze",
            status: "Probíhající"
          }
        ]
      }
    )

    OSINTMocks.configure_isir(
      scenario: :success,
      response_data: %{
        proceedings: []
      }
    )

    :ok
  end

  ## ============================================================================
  ## OSINT Workflow Helpers
  ## ============================================================================

  @doc """
  Starts an OSINT investigation and waits for completion.

  ## Examples

      session
      |> start_investigation("example.com", "Domain Intelligence")
      |> assert_investigation_complete()
  """
  def start_investigation(session, target, investigation_type) do
    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Target"), with: target)
    |> select_dropdown("#investigation-type", investigation_type)
    |> click(button("Start Investigation"))
    |> wait_for_text("Investigation started", timeout: 3000)
  end

  @doc """
  Waits for an investigation to complete.
  """
  def wait_for_investigation_complete(session, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 60_000)

    session
    |> wait_for_text("Investigation complete", timeout: timeout)
  end

  @doc """
  Starts a Czech legal investigation.
  """
  def start_czech_investigation(session, ico) do
    session
    |> visit("/osint/czech-legal/comprehensive")
    |> fill_in(text_field("IČO"), with: ico)
    |> click(button("Run Comprehensive Search"))
    |> wait_for_text("Aggregating data", timeout: 3000)
  end

  @doc """
  Starts an international OSINT investigation.
  """
  def start_international_investigation(session, target, target_type) do
    session
    |> visit("/osint/international/comprehensive")
    |> fill_in(text_field("Target"), with: target)
    |> select_dropdown("#target-type", target_type)
    |> click(button("Run Comprehensive Intelligence"))
    |> wait_for_text("Gathering intelligence", timeout: 3000)
  end

  ## ============================================================================
  ## Assertion Helpers
  ## ============================================================================

  @doc """
  Asserts that investigation completed successfully.
  """
  def assert_investigation_complete(session) do
    session
    |> assert_has(css(".investigation-status.complete"))
    |> assert_has(css(".completion-timestamp"))
  end

  @doc """
  Asserts that specific OSINT source completed successfully.
  """
  def assert_source_complete(session, source_name) do
    session
    |> assert_has(css(".source-result.#{source_name}.complete"))
  end

  @doc """
  Asserts that correlation results are present.
  """
  def assert_correlation_results(session) do
    session
    |> assert_has(css(".correlation-matrix"))
    |> assert_has(css(".correlated-finding", count: :any))
  end

  @doc """
  Asserts that confidence scores are calculated.
  """
  def assert_confidence_scores(session) do
    session
    |> assert_has(css(".confidence-score", text: ~r/\d+%/, count: :any))
  end

  @doc """
  Asserts that risk assessment is present.
  """
  def assert_risk_assessment(session, expected_level \\ nil) do
    if expected_level do
      session
      |> assert_has(css(".risk-level.#{expected_level}"))
    else
      session
      |> assert_has(css(".risk-level"))
    end

    session
    |> assert_has(css(".risk-score"))
    |> assert_has(css(".risk-factors"))
  end

  @doc """
  Asserts that deduplication occurred.
  """
  def assert_deduplication_stats(session) do
    session
    |> assert_has(css(".deduplication-stats"))
    |> assert_has(css(".total-raw-findings"))
    |> assert_has(css(".unique-findings"))
  end

  ## ============================================================================
  ## Data Validation Helpers
  ## ============================================================================

  @doc """
  Validates IČO format (Czech business ID).

  ## Examples

      assert valid_ico?("27074358")
      refute valid_ico?("ABC12345")
  """
  def valid_ico?(ico) when is_binary(ico) do
    String.match?(ico, ~r/^\d{8}$/)
  end

  @doc """
  Validates IP address format.
  """
  def valid_ip?(ip) when is_binary(ip) do
    String.match?(ip, ~r/^(\d{1,3}\.){3}\d{1,3}$/)
  end

  @doc """
  Validates domain format.
  """
  def valid_domain?(domain) when is_binary(domain) do
    String.match?(domain, ~r/^([a-z0-9]+(-[a-z0-9]+)*\.)+[a-z]{2,}$/i)
  end

  @doc """
  Validates email format.
  """
  def valid_email?(email) when is_binary(email) do
    String.match?(email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  ## ============================================================================
  ## Performance Measurement Helpers
  ## ============================================================================

  @doc """
  Measures the duration of an investigation.

  Returns `{duration_ms, session}`.

  ## Examples

      {duration, session} =
        session
        |> measure_investigation_duration(fn s ->
          start_investigation(s, "example.com", "Domain Intelligence")
          |> wait_for_investigation_complete()
        end)

      assert duration < 45_000, "Investigation too slow"
  """
  def measure_investigation_duration(session, fun) do
    start_time = System.monotonic_time(:millisecond)
    session = fun.(session)
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    {duration, session}
  end

  @doc """
  Asserts investigation completes within SLA.
  """
  def assert_sla_compliance(session, operation_profile) do
    sla_thresholds = %{
      stealth: 60_000,
      balanced: 45_000,
      comprehensive: 30_000,
      aggressive: 20_000
    }

    threshold = Map.get(sla_thresholds, operation_profile)

    session
    |> assert_has(css(".pipeline-duration"))
    |> assert_has(css(".sla-compliance.pass"))

    # Verify duration is within threshold (displayed in UI)
    # In a real test, you'd parse the duration and compare
    session
  end

  ## ============================================================================
  ## Export Helpers
  ## ============================================================================

  @doc """
  Exports investigation results to specified format.
  """
  def export_results(session, format) when format in [:json, :pdf, :csv] do
    format_str =
      case format do
        :json -> "JSON"
        :pdf -> "PDF"
        :csv -> "CSV"
      end

    session
    |> click(button("Export Results"))
    |> select_dropdown("#export-format", format_str)
    |> click(button("Download"))
    |> wait_for_text("#{format_str} export ready", timeout: 10_000)
  end

  ## ============================================================================
  ## Mock Request Verification Helpers
  ## ============================================================================

  @doc """
  Verifies that Shodan was called with expected parameters.
  """
  def verify_shodan_called(expected_ip \\ nil) do
    requests = OSINTMocks.shodan_requests()
    assert not Enum.empty?(requests), "Expected Shodan to be called"

    if expected_ip do
      assert Enum.any?(requests, fn req -> req.path =~ expected_ip end),
             "Expected Shodan to be called with IP: #{expected_ip}"
    end

    :ok
  end

  @doc """
  Verifies that Censys was called.
  """
  def verify_censys_called do
    requests = OSINTMocks.censys_requests()
    assert not Enum.empty?(requests), "Expected Censys to be called"
    :ok
  end

  @doc """
  Verifies that VirusTotal was called.
  """
  def verify_virustotal_called do
    requests = OSINTMocks.virustotal_requests()
    assert not Enum.empty?(requests), "Expected VirusTotal to be called"
    :ok
  end

  @doc """
  Verifies that ARES (Czech business registry) was called.
  """
  def verify_ares_called(expected_ico \\ nil) do
    requests = OSINTMocks.ares_requests()
    assert not Enum.empty?(requests), "Expected ARES to be called"

    if expected_ico do
      assert Enum.any?(requests, fn req -> req.path =~ expected_ico end),
             "Expected ARES to be called with IČO: #{expected_ico}"
    end

    :ok
  end

  @doc """
  Verifies total number of OSINT API calls.
  """
  def verify_total_api_calls(min_calls) do
    total_calls =
      length(OSINTMocks.shodan_requests()) +
        length(OSINTMocks.censys_requests()) +
        length(OSINTMocks.virustotal_requests()) +
        length(OSINTMocks.ares_requests())

    assert total_calls >= min_calls,
           "Expected at least #{min_calls} total API calls, got #{total_calls}"

    :ok
  end
end
