defmodule PrismaticVisitorIntelligence.Acceptance.Scenario2LowConfidenceAbstentionTest do
  @moduledoc """
  Acceptance Test Scenario 2: Low-Confidence Abstention

  Tests the system's epistemic behavior when data is insufficient:
  - Unknown company with no enrichment data
  - Only basic session tracking available
  - Role inference abstains due to low confidence
  - EpistemicGuard triggers abstention
  - Dashboard shows gray "Analyzing..." state
  - API returns redacted data with reasoning
  """

  use PrismaticVisitorIntelligence.AcceptanceCase
  

  alias PrismaticVisitorIntelligence.{
    Pipeline,
    Analytics,
    API,
    EpistemicGuard
  }

  @tag :acceptance
  @tag :e2e
  test "Unknown visitor triggers epistemic abstention", %{
    session: session,
    customer_id: customer_id,
    api_key: api_key
  } do
    # Step 1: Simulate visitor from unknown startup
    session
    |> simulate_visitor(
      domain: "unknown-startup.com",
      pages: ["/"],
      duration_ms: 500  # Short visit
    )

    # Step 2: Wait briefly for enrichment attempt
    Process.sleep(2000)

    # Step 3: Navigate to dashboard
    session
    |> visit("/dashboard/visitors?customer_id=#{customer_id}")

    # Step 4: Verify visitor appears with gray badge (analyzing/uncertain)
    session
    |> assert_visitor_badge(:gray)
    |> assert_has(Query.css("[data-test='visitor-status']", text: "Analyzing..."))
    |> assert_has(Query.css("[data-test='company-name']", text: "Unknown"))

    # Step 5: Verify no candidates shown
    session
    |> assert_has(Query.css("[data-test='candidate-count']", text: "0"))
    |> assert_has(Query.css("[data-test='no-candidates-message']", text: "Insufficient data"))

    # Step 6: Verify role inference abstained
    session
    |> assert_has(Query.css("[data-test='role-inference-status']", text: "Abstained"))
    |> assert_confidence_score(0.31)
    |> assert_has(Query.css("[data-test='abstention-reason']", text: "INSUFFICIENT_DATA"))

    # Step 7: Test API response with abstention
    {response_time, response} = measure_performance(fn ->
      API.get_visitor(api_key, customer_id, "latest")
    end)

    # API should still be fast
    assert_api_response_time(response_time, 500)

    # Verify API response contains redacted/abstained data
    assert response.status == 200
    assert response.data.abstained == true
    assert response.data.abstention_reason == "INSUFFICIENT_DATA"

    # Company data should be minimal
    assert response.data.company.name == nil
    assert response.data.company.domain == "unknown-startup.com"
    assert response.data.company.enriched == false

    # No candidates should be returned
    assert response.data.candidates == []

    # Epistemic metadata should reflect uncertainty
    assert response.data.epistemic.confidence == 0.31
    assert response.data.epistemic.uncertainty > 0.65
    assert response.data.epistemic.data_quality == "poor"
    assert response.data.epistemic.sources_count == 0
    assert response.data.epistemic.abstained == true

    # Step 8: Verify EpistemicGuard behavior
    guard_decision = EpistemicGuard.evaluate_visitor(customer_id, "latest")
    assert guard_decision.action == :abstain
    assert guard_decision.reason == :insufficient_data
    assert guard_decision.confidence < 0.35
    assert guard_decision.recommendation == "Collect more data before inference"

    # Step 9: Test progressive enhancement if more data arrives
    # Simulate return visit with more activity
    session
    |> simulate_visitor(
      domain: "unknown-startup.com",
      pages: ["/", "/about", "/team", "/contact"],
      duration_ms: 2 * 60 * 1000  # 2 minutes
    )

    # Wait for potential re-evaluation
    Process.sleep(3000)

    # Check if status changes to yellow (partially enriched)
    session
    |> visit("/dashboard/visitors?customer_id=#{customer_id}")

    # Status might improve slightly but still uncertain
    session
    |> assert_visitor_badge(:yellow)
    |> assert_has(Query.css("[data-test='visitor-status']", text: "Partial Data"))
    |> assert_confidence_score(0.45)

    # API should reflect improved but still limited confidence
    {_, updated_response} = API.get_visitor(api_key, customer_id, "latest")
    assert updated_response.data.epistemic.confidence == 0.45
    assert updated_response.data.epistemic.data_quality == "moderate"
  end

  @tag :epistemic
  test "Multiple abstention scenarios", %{
    session: session,
    customer_id: customer_id,
    api_key: api_key
  } do
    # Test various low-confidence scenarios
    test_cases = [
      %{
        domain: "personal-blog.net",
        expected_reason: "NON_BUSINESS_DOMAIN",
        expected_confidence: 0.15
      },
      %{
        domain: "gmail.com",
        expected_reason: "PERSONAL_EMAIL_DOMAIN",
        expected_confidence: 0.10
      },
      %{
        domain: "localhost",
        expected_reason: "INVALID_DOMAIN",
        expected_confidence: 0.0
      },
      %{
        domain: "192.168.1.1",
        expected_reason: "IP_ADDRESS_VISITOR",
        expected_confidence: 0.05
      }
    ]

    Enum.each(test_cases, fn test_case ->
      # Clear previous data
      cleanup_visitor_data()

      # Simulate visitor
      session
      |> simulate_visitor(
        domain: test_case.domain,
        pages: ["/"],
        duration_ms: 1000
      )

      # Wait for processing
      Process.sleep(2000)

      # Check API response
      {_, response} = API.get_visitor(api_key, customer_id, "latest")

      assert response.data.abstained == true
      assert response.data.abstention_reason == test_case.expected_reason
      assert_in_delta response.data.epistemic.confidence, test_case.expected_confidence, 0.05

      # Verify dashboard shows appropriate status
      session
      |> visit("/dashboard/visitors?customer_id=#{customer_id}")
      |> assert_visitor_badge(:gray)
      |> assert_has(Query.css("[data-test='abstention-reason']", text: test_case.expected_reason))
    end)
  end

  @tag :threshold_testing
  test "Epistemic threshold configuration", %{
    session: session,
    customer_id: customer_id,
    api_key: api_key
  } do
    # Test configurable confidence thresholds

    # Set strict threshold (0.8)
    Application.put_env(:prismatic_visitor_intelligence, :confidence_threshold, 0.8)

    # Even a known company might abstain with strict threshold
    session
    |> simulate_visitor(
      domain: "small-business.com",
      pages: ["/pricing"],
      duration_ms: 30_000  # 30 seconds
    )

    Process.sleep(3000)

    {_, response} = API.get_visitor(api_key, customer_id, "latest")

    # Should abstain due to strict threshold even with some data
    if response.data.epistemic.confidence < 0.8 do
      assert response.data.abstained == true
      assert response.data.abstention_reason == "BELOW_CONFIDENCE_THRESHOLD"
    end

    # Reset to normal threshold (0.35)
    Application.put_env(:prismatic_visitor_intelligence, :confidence_threshold, 0.35)
  end
end