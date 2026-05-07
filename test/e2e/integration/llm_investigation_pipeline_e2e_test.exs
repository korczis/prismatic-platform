defmodule PrismaticPlatform.E2E.Integration.LLMInvestigationPipelineTest do
  @moduledoc """
  Cross-Domain Integration E2E Tests: LLM + Investigation Pipeline

  Tests the integration between LLM services and Investigation pipeline,
  validating intelligent analysis, synthesis, and report generation.

  ## Test Coverage (5 tests)

  1. LLM-powered OSINT data analysis in investigation
  2. Multi-model LLM coordination for synthesis
  3. LLM failure fallback during investigation
  4. Streaming LLM responses in investigation UI
  5. LLM cost tracking during investigation workflow

  ## Integration Points Tested

  - Investigation.EpistemicRun -> LLM.AnalysisEngine integration
  - LLM.ResponseStream -> Investigation.LiveView updates
  - LLM.CostTracker -> Investigation.Billing integration
  - LLM.FallbackChain -> Investigation.ErrorHandling coordination
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.{LLMMocks, MCPMocks, OSINTMocks}
  alias PrismaticPlatform.{FixtureLoader, MockServices}

  @moduletag :e2e
  @moduletag :integration
  @moduletag :llm_investigation
  @moduletag timeout: 180_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    # Configure OSINT for realistic data
    OSINTMocks.configure_all_osint(
      scenario: :success,
      latency_ms: 200,
      response_data: %{
        findings: [
          %{source: "shodan", type: "ip_info", data: %{ip: "192.168.1.1", org: "Test Corp"}},
          %{source: "censys", type: "domain_info", data: %{domain: "test.com", registrar: "Test Reg"}},
          %{source: "virustotal", type: "threat_intel", data: %{malicious: 0, reputation: 0}}
        ]
      }
    )

    # Configure primary LLM (Claude)
    LLMMocks.configure_claude(
      scenario: :success,
      latency_ms: 800,
      response_content: """
      ## OSINT Analysis Report

      ### Executive Summary
      Analysis of the target indicates a legitimate business presence with no significant risk indicators.

      ### Key Findings
      1. **Network Infrastructure**: Standard enterprise configuration
      2. **Domain History**: 5+ years active, consistent ownership
      3. **Threat Assessment**: No malicious indicators detected

      ### Risk Level: LOW (Confidence: 94%)

      ### Recommendations
      - Standard monitoring protocol
      - Quarterly review recommended
      """
    )

    # Configure fallback LLM (OpenAI)
    LLMMocks.configure_openai(
      scenario: :success,
      latency_ms: 600,
      response_content: "Fallback analysis complete. Risk assessment: LOW."
    )

    MCPMocks.configure_all_mcp(scenario: :success, latency_ms: 50)

    on_exit(fn ->
      MockServices.stop(mock_server)
      MockServices.clear_requests(:all)
    end)

    {:ok, mock_server: mock_server}
  end

  # ===========================================================================
  # LLM + Investigation Integration Tests
  # ===========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :smoke
  test "LLM-powered OSINT data analysis in investigation", %{session: session} do
    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "llm-analysis@example.com",
      identifier_type: "email",
      priority: "high"
    })
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Running"))

    # Wait for OSINT collection
    session
    |> wait_for(css(".phase.collection.complete"), timeout: 30_000)

    # Verify LLM analysis phase starts
    session
    |> wait_for(css(".phase.analysis.active"), timeout: 10_000)
    |> assert_has(css(".llm-analysis-indicator"))
    |> assert_has(css(".model-in-use", text: "claude"))

    # Monitor LLM analysis progress
    session
    |> wait_for(css(".llm-processing"), timeout: 5000)
    |> assert_has(css(".analysis-progress"))

    # Wait for LLM analysis completion
    session
    |> wait_for(css(".phase.analysis.complete"), timeout: 60_000)

    # Verify LLM-generated insights integrated
    session
    |> click(css(".view-analysis"))
    |> assert_has(css(".llm-insights"))
    |> assert_has(css(".executive-summary"))
    |> assert_has(css(".key-findings"))
    |> assert_has(css(".risk-assessment", text: "LOW"))
    |> assert_has(css(".confidence-score", text: "94%"))

    # Verify run completes with LLM integration
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 30_000)

    # Verify LLM usage logged
    session
    |> click(link("LLM Usage"))
    |> assert_has(css(".llm-call.claude"))
    |> assert_has(css(".tokens-used"))
    |> assert_has(css(".call-latency"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "multi-model LLM coordination for synthesis", %{session: session} do
    # Configure multi-model workflow
    LLMMocks.configure_claude(
      scenario: :success,
      latency_ms: 500,
      response_content: "Primary synthesis: Risk is LOW based on comprehensive analysis."
    )

    LLMMocks.configure_openai(
      scenario: :success,
      latency_ms: 400,
      response_content: "Secondary verification: Confirming LOW risk assessment."
    )

    # Create investigation with multi-model synthesis
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "multi-model@example.com",
      identifier_type: "email"
    })
    |> select_dropdown("#synthesis-mode", "Multi-Model Verification")
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")

    # Wait for synthesis phase
    session
    |> wait_for(css(".phase.synthesis.active"), timeout: 60_000)

    # Verify multiple models engaged
    session
    |> assert_has(css(".model-active.claude"))
    |> assert_has(css(".model-active.openai"))
    |> assert_has(css(".multi-model-indicator"))

    # Wait for synthesis completion
    session
    |> wait_for(css(".phase.synthesis.complete"), timeout: 60_000)

    # Verify cross-model validation
    session
    |> click(css(".view-synthesis"))
    |> assert_has(css(".primary-synthesis"))
    |> assert_has(css(".secondary-verification"))
    |> assert_has(css(".model-agreement-indicator"))
    |> assert_has(css(".consensus-score"))

    # Verify final report includes both model outputs
    session
    |> click_button("Generate Report")
    |> wait_for(css(".report-status", text: "Completed"), timeout: 45_000)
    |> assert_has(css(".synthesis-sources"))
    |> assert_has(css(".model-attribution.claude"))
    |> assert_has(css(".model-attribution.openai"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  test "LLM failure fallback during investigation", %{session: session} do
    # Configure primary LLM to fail
    LLMMocks.configure_claude(scenario: :server_error)
    LLMMocks.configure_openai(
      scenario: :success,
      latency_ms: 500,
      response_content: "Fallback analysis complete. Risk: LOW."
    )

    # Create and execute investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "fallback-test@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")

    # Wait for analysis phase
    session
    |> wait_for(css(".phase.analysis.active"), timeout: 60_000)

    # Verify primary model failure detected
    session
    |> wait_for(css(".model-error.claude"), timeout: 15_000)
    |> assert_has(css(".error-badge", text: "Claude Error"))

    # Verify fallback initiated
    session
    |> wait_for(css(".fallback-initiated"), timeout: 5000)
    |> assert_has(css(".fallback-model", text: "openai"))

    # Verify fallback succeeds
    session
    |> wait_for(css(".model-success.openai"), timeout: 30_000)
    |> assert_has(css(".fallback-completed"))

    # Verify investigation continues with fallback results
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 60_000)
    |> assert_has(css(".fallback-used-notice"))

    # Verify audit trail shows fallback
    session
    |> click(link("Execution Log"))
    |> assert_has(css(".event.llm-failed", text: "claude"))
    |> assert_has(css(".event.fallback-triggered"))
    |> assert_has(css(".event.fallback-succeeded", text: "openai"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :liveview
  test "streaming LLM responses in investigation UI", %{session: session} do
    # Configure streaming LLM response
    LLMMocks.configure_claude(
      scenario: :streaming,
      latency_ms: 100,
      chunks: [
        "## Analysis ",
        "Report\n\n",
        "### Findings\n",
        "1. Target is legitimate\n",
        "2. No threats detected\n",
        "\n### Risk: LOW"
      ]
    )

    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "streaming@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")
    |> click_button("Start Epistemic Run")

    # Wait for analysis phase with streaming
    session
    |> wait_for(css(".phase.analysis.active"), timeout: 60_000)
    |> wait_for(css(".llm-streaming"), timeout: 10_000)

    # Verify streaming indicator
    session
    |> assert_has(css(".streaming-indicator.active"))
    |> assert_has(css(".stream-preview"))

    # Verify content appears progressively (LiveView updates)
    session
    |> wait_for(css(".stream-content", text: "Analysis"), timeout: 5000)
    |> wait_for(css(".stream-content", text: "Findings"), timeout: 5000)
    |> wait_for(css(".stream-content", text: "Risk: LOW"), timeout: 10_000)

    # Verify streaming completes
    session
    |> wait_for(css(".streaming-indicator.complete"), timeout: 15_000)
    |> assert_has(css(".stream-duration"))
    |> assert_has(css(".tokens-streamed"))

    # Verify final content rendered
    session
    |> wait_for(css(".run-status", text: "Completed"), timeout: 60_000)
    |> click(css(".view-analysis"))
    |> assert_has(css(".analysis-content", text: "Target is legitimate"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  test "LLM cost tracking during investigation workflow", %{session: session} do
    # Create investigation
    session
    |> visit("/investigations/new")
    |> fill_form("#case-form", %{
      identifier: "cost-tracking@example.com",
      identifier_type: "email"
    })
    |> click_button("Create Investigation")

    investigation_path = Wallaby.Browser.current_path(session)

    # Execute epistemic run
    session
    |> click_button("Start Epistemic Run")
    |> wait_for(css(".run-status", text: "Completed"), timeout: 120_000)

    # View cost breakdown
    session
    |> click(link("Costs"))
    |> assert_has(css(".cost-breakdown"))
    |> assert_has(css(".cost-llm"))
    |> assert_has(css(".cost-model.claude"))

    # Verify token counts
    session
    |> assert_has(css(".input-tokens"))
    |> assert_has(css(".output-tokens"))
    |> assert_has(css(".total-tokens"))

    # Verify cost calculation
    session
    |> assert_has(css(".estimated-cost"))
    |> assert_has(css(".cost-currency", text: "$"))

    # Check organization-level cost dashboard
    session
    |> visit("/admin/costs")
    |> assert_has(css(".investigation-costs"))
    |> fill_in(css("#cost-filter"), with: investigation_path |> String.split("/") |> List.last())
    |> click_button("Filter")
    |> assert_has(css(".cost-entry"))
    |> assert_has(css(".llm-cost-breakdown"))

    # Verify cost trends
    session
    |> click(link("Cost Trends"))
    |> assert_has(css(".cost-chart"))
    |> assert_has(css(".daily-costs"))
    |> assert_has(css(".model-cost-distribution"))
  end
end
