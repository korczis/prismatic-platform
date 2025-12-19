defmodule PrismaticVisitorIntelligence.HawkeyeTestE2EExampleTest do
  @moduledoc """
  End-to-End testing example for HAWKEYE visitor identification.

  Demonstrates complete workflow:
  1. Generate test scenario (company + person + journey + IP)
  2. Send visitor data to HAWKEYE
  3. Wait for async enrichment
  4. Validate identification results
  5. Compare expected vs actual outcomes

  ## Running Tests

      # Run single E2E test
      mix test test/hawkeye_test_e2e_example_test.exs:15

      # Run all E2E tests
      mix test test/hawkeye_test_e2e_example_test.exs

      # Run with detailed output
      mix test test/hawkeye_test_e2e_example_test.exs --trace
  """

  use ExUnit.Case, async: false

  alias HawkeyeTest.ScenarioBuilder
  alias HawkeyeTest.Generators.IPSimulator
  alias PrismaticVisitorIntelligence.Context

  @moduletag :e2e
  @moduletag :hawkeye

  # ============================================================================
  # SETUP
  # ============================================================================

  setup do
    # Ensure test database is clean
    # Context.delete_all()

    :ok
  end

  # ============================================================================
  # E2E TESTS - Pre-defined Scenarios
  # ============================================================================

  @tag :critical
  test "Avast CTO from corporate network - HIGH CONFIDENCE identification" do
    # STEP 1: Generate scenario
    scenario = ScenarioBuilder.avast_cto_high_intent()

    # STEP 2: Mock IP enrichment (simulates IPInfo API)
    setup_ip_enrichment_mock(scenario.journey.ip_address, scenario.company)

    # STEP 3: Send visitor to HAWKEYE
    session_id = send_visitor_to_hawkeye(scenario)

    # STEP 4: Wait for async enrichment (Feature Extractor → Role Inference)
    Process.sleep(5_000)

    # STEP 5: Get HAWKEYE identification result
    result = get_hawkeye_result(session_id)

    # STEP 6: Validate results
    assert result.status == :green, "Expected green status for CTO from corporate network"
    assert result.company.name == "Avast Software", "Should identify Avast"
    assert result.person.title =~ "CTO", "Should identify as CTO"
    assert result.confidence >= 0.85, "CTO + corporate IP + high intent = high confidence"
    assert result.decision_maker? == true, "CTO is decision maker"

    # STEP 7: Compare expected vs actual
    confidence_diff = abs(result.confidence - scenario.expected_confidence)
    assert confidence_diff < 0.10, "Confidence should be within 10% of expected"
  end

  @tag :high
  test "Productboard PM from home office - MEDIUM CONFIDENCE identification" do
    scenario = ScenarioBuilder.productboard_pm_home_office()

    setup_ip_enrichment_mock(scenario.journey.ip_address, scenario.company, location_type: :home_office)

    session_id = send_visitor_to_hawkeye(scenario)
    Process.sleep(5_000)

    result = get_hawkeye_result(session_id)

    # Home office = lower confidence than corporate
    assert result.status in [:yellow, :green], "Home office should be yellow or green"
    assert result.company.name == "Productboard"
    assert result.confidence >= 0.60 and result.confidence < 0.85, "Medium confidence range"
  end

  @tag :medium
  test "Junior dev via VPN - LOW CONFIDENCE identification" do
    scenario = ScenarioBuilder.junior_dev_vpn()

    setup_ip_enrichment_mock(scenario.journey.ip_address, scenario.company, location_type: :vpn)

    session_id = send_visitor_to_hawkeye(scenario)
    Process.sleep(5_000)

    result = get_hawkeye_result(session_id)

    # VPN = significant confidence reduction
    assert result.status in [:gray, :yellow], "VPN should trigger lower confidence"
    assert result.confidence < 0.60, "VPN should reduce confidence below 60%"
    assert result.privacy_flags.vpn == true, "Should detect VPN"
  end

  # ============================================================================
  # E2E TESTS - Dynamic Scenario Generation
  # ============================================================================

  test "Random Czech SaaS companies - batch identification" do
    # Generate 5 random scenarios from Czech SaaS companies
    scenarios = ScenarioBuilder.build_scenarios(
      region_code: "CZ",
      count: 5,
      company_filter: [industry: "SaaS"],
      journey_types: [:high_intent, :evaluation]
    )

    results = for scenario <- scenarios do
      setup_ip_enrichment_mock(scenario.journey.ip_address, scenario.company)
      session_id = send_visitor_to_hawkeye(scenario)
      Process.sleep(2_000)

      result = get_hawkeye_result(session_id)

      %{
        scenario: scenario,
        result: result,
        confidence_match: abs(result.confidence - scenario.expected_confidence) < 0.15
      }
    end

    # At least 80% should have confidence within expected range
    success_rate = Enum.count(results, & &1.confidence_match) / length(results)
    assert success_rate >= 0.80, "At least 80% should match expected confidence"
  end

  # ============================================================================
  # HELPER FUNCTIONS - Test Infrastructure
  # ============================================================================

  defp send_visitor_to_hawkeye(scenario) do
    journey = scenario.journey

    # Simulate HTTP request from visitor's browser
    # In real implementation, this would be a LiveView mount or HTTP POST

    session_data = %{
      session_id: journey.session_id,
      ip_address: journey.ip_address,
      user_agent: journey.user_agent,
      accept_language: journey.accept_language,
      referrer: journey.referrer,
      entry_url: journey.entry_url,
      started_at: journey.started_at
    }

    # Create session in database
    {:ok, session} = Context.create_session(session_data)

    # Simulate page views
    for {path, duration} <- journey.page_views do
      Context.track_page_view(session.id, %{
        path: path,
        duration_seconds: duration,
        scroll_depth: journey.scroll_depth,
        clicks: div(journey.clicks, length(journey.page_views))
      })

      # Small delay to simulate real browsing
      Process.sleep(100)
    end

    # Return session ID for result lookup
    session.id
  end

  defp setup_ip_enrichment_mock(ip_address, company, opts \\ []) do
    location_type = Keyword.get(opts, :location_type, :corporate_office)

    # Generate mock IP enrichment data
    enrichment_data = IPSimulator.mock_enrichment(ip_address, company, location_type: location_type)

    # Store in test mocks (this would be mocking IPInfo/MaxMind API in real implementation)
    # For now, we assume HAWKEYE can read from a test fixture
    store_ip_enrichment_fixture(ip_address, enrichment_data)
  end

  defp store_ip_enrichment_fixture(ip_address, data) do
    # In real implementation, this would mock the HTTPoison calls
    # For now, write to ETS table that HAWKEYE reads in test mode
    :ets.insert(:ip_enrichment_test_fixtures, {ip_address, data})
  end

  defp get_hawkeye_result(session_id) do
    # Query HAWKEYE identification result from database
    session = Context.get_session!(session_id, preload: [:inferred_roles, :match_candidates])

    # Get best match candidate
    best_candidate = Enum.max_by(session.match_candidates || [], & &1.confidence_score, fn -> nil end)

    # Get role inference
    role = List.first(session.inferred_roles || [])

    # Determine status based on confidence
    status = cond do
      best_candidate && best_candidate.confidence_score >= 0.70 -> :green
      best_candidate && best_candidate.confidence_score >= 0.50 -> :yellow
      true -> :gray
    end

    %{
      session_id: session_id,
      status: status,
      confidence: best_candidate && best_candidate.confidence_score || 0.0,
      company: %{
        name: best_candidate && best_candidate.company_name,
        domain: best_candidate && best_candidate.company_domain
      },
      person: %{
        name: best_candidate && best_candidate.full_name,
        email: best_candidate && best_candidate.email,
        title: best_candidate && best_candidate.title
      },
      role: role && role.role_category,
      decision_maker?: role && role.decision_maker?,
      privacy_flags: %{
        vpn: session.privacy_vpn || false,
        proxy: session.privacy_proxy || false
      }
    }
  end

  # ============================================================================
  # PERFORMANCE TESTS
  # ============================================================================

  @tag :performance
  test "Concurrent visitor identification - 10 simultaneous visitors" do
    scenarios = ScenarioBuilder.build_scenarios(
      region_code: "CZ",
      count: 10,
      journey_types: [:high_intent]
    )

    # Send all visitors concurrently
    tasks = for scenario <- scenarios do
      Task.async(fn ->
        setup_ip_enrichment_mock(scenario.journey.ip_address, scenario.company)
        session_id = send_visitor_to_hawkeye(scenario)
        {session_id, scenario}
      end)
    end

    session_scenarios = Task.await_many(tasks, 30_000)

    # Wait for all enrichments
    Process.sleep(10_000)

    # Validate all results
    for {session_id, scenario} <- session_scenarios do
      result = get_hawkeye_result(session_id)
      assert result.confidence > 0.0, "Should have some confidence for session #{session_id}"
      assert result.company.name, "Should identify a company"
    end
  end

  @tag :performance
  test "Response time - feature extraction should complete within 2 seconds" do
    scenario = ScenarioBuilder.avast_cto_high_intent()
    setup_ip_enrichment_mock(scenario.journey.ip_address, scenario.company)

    # Measure time to extract features
    {time_microseconds, session_id} = :timer.tc(fn ->
      send_visitor_to_hawkeye(scenario)
    end)

    time_ms = div(time_microseconds, 1000)

    assert time_ms < 2000, "Feature extraction should complete within 2 seconds, took #{time_ms}ms"
  end
end
