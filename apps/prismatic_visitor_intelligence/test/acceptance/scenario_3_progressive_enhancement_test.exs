defmodule PrismaticVisitorIntelligence.Acceptance.Scenario3ProgressiveEnhancementTest do
  @moduledoc """
  Acceptance Test Scenario 3: Progressive Enhancement

  Tests real-time progressive data enrichment:
  - Visitor starts with basic tracking
  - Company identified after page 2 (yellow state)
  - Candidates enriched after 30 seconds (yellow → green)
  - Role inference completes (green + confidence badge)
  - Dashboard updates progressively via PubSub
  - No page reloads, smooth transitions
  """

  use PrismaticVisitorIntelligence.AcceptanceCase
  

  alias PrismaticVisitorIntelligence.{
    Pipeline,
    Analytics,
    Dashboard,
    PubSub
  }

  @tag :acceptance
  @tag :e2e
  @tag :progressive
  test "Visitor data progressively enhances in real-time", %{
    session: session,
    customer_id: customer_id,
    api_key: api_key
  } do
    # Step 1: Navigate to dashboard FIRST to watch updates
    dashboard_session = session
    |> visit("/dashboard/visitors?customer_id=#{customer_id}")

    # Verify dashboard is initially empty
    dashboard_session
    |> assert_has(Query.css("[data-test='no-visitors']", text: "No visitors yet"))

    # Step 2: Start simulating visitor in separate process
    visitor_task = Task.async(fn ->
      # Initial page view - basic tracking only
      execute_visitor_action(session, %{
        domain: "microsoft.com",
        page: "/",
        action: :page_view
      })

      # Return visitor ID for tracking
      "visitor_#{:rand.uniform(10000)}"
    end)

    visitor_id = Task.await(visitor_task)

    # Step 3: Verify visitor appears immediately with minimal data (gray state)
    Process.sleep(500)  # Allow PubSub to propagate

    dashboard_session
    |> refute_has(Query.css("[data-test='no-visitors']"))
    |> assert_has(Query.css("[data-test='visitor-id']", text: visitor_id))
    |> assert_visitor_badge(:gray)
    |> assert_has(Query.css("[data-test='company-status']", text: "Identifying..."))
    |> assert_has(Query.css("[data-test='page-views']", text: "1"))

    # Step 4: Second page view triggers company identification
    Task.async(fn ->
      execute_visitor_action(session, %{
        domain: "microsoft.com",
        page: "/products",
        action: :page_view
      })
    end) |> Task.await()

    # Wait for company enrichment
    Process.sleep(2000)

    # Verify transition to yellow state (company identified, no candidates yet)
    dashboard_session
    |> assert_visitor_badge(:yellow)
    |> assert_has(Query.css("[data-test='company-name']", text: "Microsoft"))
    |> assert_has(Query.css("[data-test='company-status']", text: "Enriching..."))
    |> assert_has(Query.css("[data-test='candidate-count']", text: "0"))
    |> assert_has(Query.css("[data-test='page-views']", text: "2"))

    # Verify smooth transition animation
    dashboard_session
    |> assert_has(Query.css("[data-transition='fade-in']"))

    # Step 5: Continue activity for 30 seconds to trigger people enrichment
    Task.async(fn ->
      # Simulate browsing activity
      pages = ["/solutions", "/pricing", "/about"]
      Enum.each(pages, fn page ->
        Process.sleep(10_000)  # 10 seconds between pages
        execute_visitor_action(session, %{
          domain: "microsoft.com",
          page: page,
          action: :page_view
        })
      end)
    end) |> Task.await(35_000)

    # Verify transition to green state (candidates enriched)
    dashboard_session
    |> assert_visitor_badge(:green)
    |> assert_has(Query.css("[data-test='candidate-count']", text: "1"))
    |> assert_has(Query.css("[data-test='candidate-name']", text: "Alice Cooper"))
    |> assert_has(Query.css("[data-test='candidate-title']", text: "Engineering Manager"))
    |> assert_has(Query.css("[data-test='page-views']", text: "5"))

    # Step 6: Wait for role inference to complete
    Process.sleep(3000)

    # Verify role inference added
    dashboard_session
    |> assert_has(Query.css("[data-test='inferred-role']", text: "Engineering Manager"))
    |> assert_confidence_score(0.78)
    |> assert_has(Query.css("[data-test='confidence-badge'].bg-green-500"))

    # Step 7: Verify all transitions happened without page reload
    dashboard_session
    |> refute_has(Query.css("[data-test='loading-spinner']"))
    |> execute_script("return window.performance.navigation.type")
    |> (fn result -> assert result == 0 end).()  # 0 = no page reload

    # Step 8: Test real-time update for new activity
    execute_visitor_action(session, %{
      domain: "microsoft.com",
      page: "/contact",
      action: :form_submit,
      data: %{form: "demo_request"}
    })

    Process.sleep(1000)

    # Verify instant update
    dashboard_session
    |> assert_has(Query.css("[data-test='page-views']", text: "6"))
    |> assert_has(Query.css("[data-test='high-intent-indicator']"))
    |> assert_has(Query.css("[data-test='form-submission']", text: "demo_request"))

    # Step 9: Verify data consistency in storage
    stored_visitor = Pipeline.get_visitor(customer_id, visitor_id)

    assert stored_visitor.company.name == "Microsoft"
    assert stored_visitor.company.enrichment_level == :full
    assert length(stored_visitor.candidates) == 1
    assert stored_visitor.role_inference.confidence == 0.78
    assert stored_visitor.activity.page_views == 6
    assert stored_visitor.activity.has_form_submit == true
  end

  @tag :pubsub
  @tag :real_time
  test "PubSub delivers updates without message loss", %{
    session: session,
    customer_id: customer_id,
    api_key: api_key
  } do
    # Subscribe to visitor updates
    PubSub.subscribe("visitor:updates:#{customer_id}")

    # Track received messages
    message_collector = start_message_collector()

    # Simulate rapid visitor activity
    visitor_id = "visitor_rapid_#{:rand.uniform(10000)}"

    events = for i <- 1..20 do
      %{
        page: "/page_#{i}",
        timestamp: DateTime.utc_now() |> DateTime.add(i, :second)
      }
    end

    # Send events rapidly
    Task.async_stream(events, fn event ->
      execute_visitor_action(session, %{
        domain: "google.com",
        page: event.page,
        action: :page_view,
        visitor_id: visitor_id
      })
    end, max_concurrency: 5, timeout: 5000)
    |> Enum.to_list()

    # Wait for all messages to arrive
    Process.sleep(2000)

    # Verify all updates were received
    messages = get_collected_messages(message_collector)

    # Should have received updates for each event
    assert length(messages) >= 20
    assert Enum.all?(messages, &match?(%{type: :visitor_update}, &1))

    # Verify dashboard shows final state correctly
    session
    |> visit("/dashboard/visitors?customer_id=#{customer_id}")
    |> assert_has(Query.css("[data-test='page-views']", text: "20"))

    # Verify no duplicate or lost messages
    page_updates = messages
    |> Enum.filter(&(&1.data.type == :page_view))
    |> Enum.map(&(&1.data.page))
    |> Enum.uniq()

    assert length(page_updates) == 20
  end

  @tag :state_transitions
  test "Smooth visual state transitions", %{
    session: session,
    customer_id: customer_id,
    api_key: api_key
  } do
    # Navigate to dashboard
    dashboard = session
    |> visit("/dashboard/visitors?customer_id=#{customer_id}")

    # Start visitor
    visitor_id = start_tracked_visitor("apple.com")

    # Verify initial gray state with pulse animation
    dashboard
    |> assert_has(Query.css("[data-test='visitor-#{visitor_id}'].animate-pulse"))
    |> assert_has(Query.css(".bg-gray-500"))

    # Trigger company enrichment
    enrich_company(visitor_id, "apple.com")

    # Verify smooth transition to yellow
    Process.sleep(500)
    dashboard
    |> assert_has(Query.css("[data-test='visitor-#{visitor_id}'].transition-colors"))
    |> assert_has(Query.css(".bg-yellow-500"))
    |> refute_has(Query.css(".animate-pulse"))

    # Trigger candidate enrichment
    enrich_candidates(visitor_id, 2)

    # Verify smooth transition to green
    Process.sleep(500)
    dashboard
    |> assert_has(Query.css("[data-test='visitor-#{visitor_id}'].transition-all"))
    |> assert_has(Query.css(".bg-green-500"))

    # Verify confidence badge appears with fade-in
    dashboard
    |> assert_has(Query.css("[data-test='confidence-badge'].opacity-100"))
    |> assert_has(Query.css("[data-test='confidence-badge'].transition-opacity"))
  end

  # Helper functions
  defp execute_visitor_action(session, params) do
    # Simulate visitor action through tracking API
    PrismaticVisitorIntelligence.Tracker.track(params)
  end

  defp start_message_collector do
    {:ok, pid} = Agent.start_link(fn -> [] end)
    pid
  end

  defp get_collected_messages(collector) do
    Agent.get(collector, & &1)
  end

  defp start_tracked_visitor(domain) do
    visitor_id = "visitor_#{:rand.uniform(10000)}"
    PrismaticVisitorIntelligence.Tracker.start_session(visitor_id, domain)
    visitor_id
  end

  defp enrich_company(visitor_id, domain) do
    PrismaticVisitorIntelligence.Pipeline.enrich_company(visitor_id, domain)
  end

  defp enrich_candidates(visitor_id, count) do
    candidates = for i <- 1..count do
      %{
        name: "Candidate #{i}",
        title: "Title #{i}",
        email: "candidate#{i}@example.com"
      }
    end
    PrismaticVisitorIntelligence.Pipeline.add_candidates(visitor_id, candidates)
  end
end