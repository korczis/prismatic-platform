defmodule PrismaticWeb.E2E.InvestigationsWithMocksTest do
  @moduledoc """
  E2E tests for investigations using mock services.

  Demonstrates complete isolation from external APIs using the mock services infrastructure.
  Tests the full investigation workflow from case creation to report generation.
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices
  alias PrismaticPlatform.MockServices.{OSINTMocks, LLMMocks, MCPMocks}

  @moduletag :e2e
  @moduletag :slow
  @moduletag timeout: 60_000

  setup do
    # Start mock services
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    # Configure all OSINT APIs with success scenario
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 100)

    # Configure LLM providers for report synthesis
    LLMMocks.configure_all_llm(
      scenario: :success,
      latency_ms: 200,
      response_content: "Based on the OSINT data, this entity appears legitimate with no concerning indicators."
    )

    # Configure MCP servers for agent coordination
    MCPMocks.configure_all_mcp(scenario: :success, latency_ms: 50)

    on_exit(fn ->
      MockServices.stop(mock_server)
    end)

    {:ok, mock_server: mock_server}
  end

  @tag :smoke
  feature "creates email investigation with mocked OSINT APIs", %{session: session, user: _user} do
    session
    |> visit("/investigations")
    |> assert_has(css("h1", text: "Investigations"))
    |> click(link("New Investigation"))
    |> fill_in(text_field("Identifier"), with: "test@example.com")
    |> select(select("Type"), option: "Email")
    |> select(select("Priority"), option: "High")
    |> click(button("Create Investigation"))
    |> assert_has(css(".alert-success", text: "Investigation created successfully"))
    |> wait_for_text("OSINT Collection", timeout: 5000)

    # Verify OSINT API calls were made
    shodan_requests = OSINTMocks.shodan_requests()
    censys_requests = OSINTMocks.censys_requests()
    vt_requests = OSINTMocks.virustotal_requests()

    # At least one OSINT service should have been called
    total_osint_calls = length(shodan_requests) + length(censys_requests) + length(vt_requests)
    assert total_osint_calls > 0, "Expected OSINT APIs to be called"

    # Wait for investigation to complete
    session
    |> wait_for_text("Investigation Completed", timeout: 15_000)
    |> assert_has(css(".investigation-status", text: "Completed"))

    # Verify LLM was called for synthesis
    openai_requests = LLMMocks.openai_requests()
    assert not Enum.empty?(openai_requests), "Expected LLM to be called for report synthesis"

    # Verify report is visible
    session
    |> assert_has(css(".investigation-report"))
    |> assert_has(css(".risk-assessment"))
  end

  @tag :authenticated
  test "handles OSINT API rate limiting gracefully", %{session: session} do
    # Configure Shodan to return rate limit error
    OSINTMocks.configure_shodan(scenario: :rate_limited)

    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Identifier"), with: "8.8.8.8")
    |> select(select("Type"), option: "IP Address")
    |> click(button("Create Investigation"))
    |> wait_for_text("Rate limit exceeded", timeout: 5000)
    |> assert_has(css(".alert-warning", text: "Retrying in"))

    # Verify rate limit was detected
    shodan_requests = OSINTMocks.shodan_requests()
    assert not Enum.empty?(shodan_requests)

    [request] = shodan_requests
    assert request.path =~ "8.8.8.8"
  end

  @tag :authenticated
  test "continues investigation when one OSINT API fails", %{session: session} do
    # Configure Shodan to fail, but Censys and VT to succeed
    OSINTMocks.configure_shodan(scenario: :server_error)
    OSINTMocks.configure_censys(scenario: :success, latency_ms: 100)
    OSINTMocks.configure_virustotal(scenario: :success, latency_ms: 100)

    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Identifier"), with: "8.8.8.8")
    |> select(select("Type"), option: "IP Address")
    |> click(button("Create Investigation"))
    |> wait_for_text("Investigation Completed", timeout: 15_000)

    # Investigation should complete with partial data
    session
    |> assert_has(css(".investigation-status", text: "Completed"))
    |> assert_has(css(".osint-source-shodan.failed"))
    |> assert_has(css(".osint-source-censys.success"))
    |> assert_has(css(".osint-source-virustotal.success"))

    # Verify all APIs were attempted
    assert length(OSINTMocks.shodan_requests()) > 0
    assert length(OSINTMocks.censys_requests()) > 0
    assert length(OSINTMocks.virustotal_requests()) > 0
  end

  @tag :authenticated
  test "Czech business investigation uses ARES mock", %{session: session} do
    # Configure ARES mock with custom company data
    OSINTMocks.configure_ares(
      scenario: :success,
      latency_ms: 150,
      response_data: %{
        ico: "12345678",
        obchodniJmeno: "Test Company s.r.o.",
        sidlo: %{
          kodStatu: "CZ",
          nazevObce: "Praha",
          psc: "110 00"
        },
        pravniForma: "Společnost s ručením omezeným",
        datumVzniku: "2020-01-15"
      }
    )

    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Identifier"), with: "12345678")
    |> select(select("Type"), option: "Czech Business ID (IČO)")
    |> click(button("Create Investigation"))
    |> wait_for_text("Test Company s.r.o.", timeout: 10_000)
    |> assert_has(css(".company-name", text: "Test Company s.r.o."))
    |> assert_has(css(".legal-form", text: "Společnost s ručením omezeným"))
    |> assert_has(css(".established-date", text: "2020-01-15"))

    # Verify ARES API was called
    ares_requests = OSINTMocks.ares_requests()
    assert length(ares_requests) == 1

    [ares_request] = ares_requests
    assert ares_request.path =~ "12345678"
  end

  @tag :authenticated
  test "LLM synthesis with custom response", %{session: session} do
    # Configure LLM with specific response content
    LLMMocks.configure_openai(
      scenario: :success,
      model: "gpt-4",
      response_content: """
      RISK ASSESSMENT: HIGH

      The investigated email address shows multiple concerning indicators:
      1. Found in 3 major data breaches
      2. Associated with suspicious domain registrations
      3. Recent increase in spam activity

      RECOMMENDATION: Enhanced monitoring recommended.
      """,
      latency_ms: 300
    )

    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Identifier"), with: "suspicious@example.com")
    |> select(select("Type"), option: "Email")
    |> click(button("Create Investigation"))
    |> wait_for_text("Investigation Completed", timeout: 15_000)
    |> assert_has(css(".risk-level.high", text: "HIGH"))
    |> assert_has(css(".recommendation", text: "Enhanced monitoring recommended"))

    # Verify LLM was called
    openai_requests = LLMMocks.openai_requests()
    assert not Enum.empty?(openai_requests)

    # Verify request contained OSINT data
    [llm_request] = openai_requests
    assert llm_request.params.messages
  end

  @tag :authenticated
  test "MCP coordination tracks investigation progress", %{session: session} do
    # Configure Prismatic MCP for coordination
    MCPMocks.configure_prismatic_mcp(
      scenario: :success,
      tools: [
        "blackboard.put",
        "blackboard.get",
        "blackboard.query",
        "blackboard.stats"
      ],
      latency_ms: 30
    )

    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Identifier"), with: "test@example.com")
    |> select(select("Type"), option: "Email")
    |> click(button("Create Investigation"))
    |> wait_for_text("Investigation Completed", timeout: 15_000)

    # Verify MCP blackboard operations were used
    mcp_requests = MCPMocks.prismatic_mcp_requests()
    assert not Enum.empty?(mcp_requests)

    # Check for coordination operations
    blackboard_puts =
      Enum.filter(mcp_requests, fn req ->
        req.params[:name] == "blackboard.put"
      end)

    assert not Enum.empty?(blackboard_puts), "Expected Blackboard put operations for progress tracking"
  end

  @tag :authenticated
  test "performance with realistic latencies", %{session: session} do
    # Configure realistic API latencies
    OSINTMocks.configure_shodan(scenario: :success, latency_ms: 250)
    OSINTMocks.configure_censys(scenario: :success, latency_ms: 300)
    OSINTMocks.configure_virustotal(scenario: :success, latency_ms: 400)
    LLMMocks.configure_openai(scenario: :success, latency_ms: 1000)

    start_time = System.monotonic_time(:millisecond)

    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Identifier"), with: "8.8.8.8")
    |> select(select("Type"), option: "IP Address")
    |> click(button("Create Investigation"))
    |> wait_for_text("Investigation Completed", timeout: 30_000)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Investigation should complete within reasonable time
    # OSINT: ~250-400ms (parallel) + LLM: ~1000ms = ~1500ms total
    # Add buffer for processing: ~3000ms max
    assert duration < 5000, "Investigation took too long: #{duration}ms"

    # Verify all services were called
    assert length(OSINTMocks.shodan_requests()) > 0
    assert length(OSINTMocks.censys_requests()) > 0
    assert length(OSINTMocks.virustotal_requests()) > 0
    assert length(LLMMocks.openai_requests()) > 0
  end

  @tag :authenticated
  test "clears mock state between tests properly", %{session: session} do
    # This test verifies isolation between tests

    # Verify no previous requests
    assert length(OSINTMocks.shodan_requests()) == 0
    assert length(LLMMocks.openai_requests()) == 0

    session
    |> visit("/investigations/new")
    |> fill_in(text_field("Identifier"), with: "clean-state@example.com")
    |> select(select("Type"), option: "Email")
    |> click(button("Create Investigation"))
    |> wait_for_text("Investigation Completed", timeout: 15_000)

    # Verify requests were recorded
    total_requests =
      length(OSINTMocks.shodan_requests()) +
        length(OSINTMocks.censys_requests()) +
        length(LLMMocks.openai_requests())

    assert total_requests > 0

    # Clean up for next test
    MockServices.clear_requests(:all)

    # Verify cleared
    assert length(OSINTMocks.shodan_requests()) == 0
    assert length(LLMMocks.openai_requests()) == 0
  end
end
