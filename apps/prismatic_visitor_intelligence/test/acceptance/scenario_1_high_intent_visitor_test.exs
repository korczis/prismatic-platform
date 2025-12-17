defmodule PrismaticVisitorIntelligence.Acceptance.Scenario1HighIntentVisitorTest do
  @moduledoc """
  Acceptance Test Scenario 1: High-Intent Visitor Journey

  Tests the complete flow for a high-value visitor from Salesforce:
  - Visitor identification and tracking
  - Company enrichment (Fortune 500)
  - People enrichment (3 candidates)
  - Role inference with high confidence
  - Dashboard display with green badge
  - API response with full data
  """

  use PrismaticVisitorIntelligence.AcceptanceCase

  alias PrismaticVisitorIntelligence.{
    Pipeline,
    Analytics,
    API,
    Dashboard
  }

  @tag :acceptance
  @tag :e2e
  test "High-intent visitor from Salesforce shows complete enrichment", %{
    session: session,
    customer_id: customer_id,
    api_key: api_key
  } do
    # Step 1: Simulate visitor from salesforce.com
    session
    |> simulate_visitor(
      domain: "salesforce.com",
      pages: ["/", "/pricing", "/features", "/contact"],
      duration_ms: 3 * 60 * 1000  # 3 minutes
    )

    # Step 2: Wait for company enrichment to complete
    session
    |> wait_for_enrichment(timeout_ms: 5000)

    # Step 3: Navigate to dashboard
    session
    |> visit("/dashboard/visitors?customer_id=#{customer_id}")

    # Step 4: Verify visitor appears with green badge (high confidence)
    session
    |> assert_visitor_badge(:green)
    |> assert_has(Query.css("[data-test='company-name']", text: "Salesforce"))
    |> assert_has(Query.css("[data-test='fortune-rank']", text: "136"))
    |> assert_has(Query.css("[data-test='company-size']", text: "10000+"))

    # Step 5: Verify people enrichment shows 3 candidates
    session
    |> assert_has(Query.css("[data-test='candidate-count']", text: "3"))
    |> assert_has(Query.css("[data-test='candidate-name']", text: "John Smith"))
    |> assert_has(Query.css("[data-test='candidate-title']", text: "Enterprise Sales Director"))

    # Step 6: Verify role inference completed with high confidence
    session
    |> wait_for_role_inference(timeout_ms: 5000)
    |> assert_confidence_score(0.89)
    |> assert_has(Query.css("[data-test='inferred-role']", text: "Enterprise Sales Director"))

    # Step 7: Verify intent score is high
    session
    |> assert_has(Query.css("[data-test='intent-score']", text: "High"))
    |> assert_has(Query.css("[data-test='page-views']", text: "4"))
    |> assert_has(Query.css("[data-test='time-on-site']", text: "3:"))

    # Step 8: Test API response
    {response_time, response} = measure_performance(fn ->
      API.get_visitor(api_key, customer_id, "latest")
    end)

    # Verify API performance
    assert_api_response_time(response_time, 500)

    # Verify API response contains full SafeCandidate data
    assert response.status == 200
    assert response.data.company.name == "Salesforce"
    assert response.data.company.fortune_rank == 136
    assert length(response.data.candidates) == 3

    # Verify first candidate details
    first_candidate = List.first(response.data.candidates)
    assert first_candidate.name == "John Smith"
    assert first_candidate.title == "Enterprise Sales Director"
    assert first_candidate.email == "j.smith@salesforce.com"
    assert first_candidate.confidence > 0.85

    # Verify epistemic metadata
    assert response.data.epistemic.confidence == 0.89
    assert response.data.epistemic.uncertainty < 0.15
    assert response.data.epistemic.data_quality == "high"
    assert response.data.epistemic.sources_count >= 3

    # Step 9: Verify real-time dashboard updates via PubSub
    # Simulate another page view
    session
    |> execute_script("""
      window.visitorIntelligence.trackPageView('/demo-request');
    """)

    # Wait for dashboard update (no page reload)
    Process.sleep(500)

    session
    |> assert_has(Query.css("[data-test='page-views']", text: "5"))
    |> refute_has(Query.css("[data-test='loading-indicator']"))

    # Step 10: Verify data persistence
    stored_visitor = Pipeline.get_visitor(customer_id, "latest")
    assert stored_visitor.company.domain == "salesforce.com"
    assert length(stored_visitor.candidates) == 3
    assert stored_visitor.role_inference.role == "Enterprise Sales Director"
    assert stored_visitor.role_inference.confidence == 0.89

    # Step 11: Verify analytics tracking
    analytics = Analytics.get_session_analytics(customer_id, "latest")
    assert analytics.page_count == 5
    assert analytics.duration_seconds >= 180
    assert analytics.intent_score > 0.8
    assert analytics.has_pricing_visit == true
    assert analytics.has_contact_visit == true
  end

  @tag :performance
  test "High-intent visitor performance under load", %{
    session: session,
    customer_id: customer_id,
    api_key: api_key
  } do
    # Simulate multiple concurrent visitors
    visitors = for i <- 1..10 do
      Task.async(fn ->
        simulate_visitor(session,
          domain: "salesforce.com",
          pages: ["/pricing"],
          duration_ms: 1000
        )
      end)
    end

    # Wait for all visitors to complete
    results = Task.await_many(visitors, 10_000)

    # Measure dashboard response time under load
    {dashboard_time, _} = measure_performance(fn ->
      session
      |> visit("/dashboard/visitors?customer_id=#{customer_id}")
      |> assert_has(Query.css("[data-test='visitor-count']", text: "10"))
    end)

    # Dashboard should still be responsive
    assert dashboard_time < 2000, "Dashboard load time #{dashboard_time}ms exceeds 2000ms under load"

    # API should maintain performance
    api_responses = for _i <- 1..10 do
      Task.async(fn ->
        measure_performance(fn ->
          API.get_visitors(api_key, customer_id)
        end)
      end)
    end

    response_times = Task.await_many(api_responses, 5000)
    |> Enum.map(fn {time, _result} -> time end)

    avg_response_time = Enum.sum(response_times) / length(response_times)
    max_response_time = Enum.max(response_times)

    assert avg_response_time < 300, "Average API response time #{avg_response_time}ms exceeds 300ms"
    assert max_response_time < 500, "Max API response time #{max_response_time}ms exceeds 500ms"
  end
end