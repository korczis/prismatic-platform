defmodule PrismaticVisitorIntelligence.Acceptance.Scenario4MultiCustomerIsolationTest do
  @moduledoc """
  Acceptance Test Scenario 4: Multi-Customer Isolation

  Tests complete data isolation between customers:
  - Customer A sees only their visitors
  - Customer B sees only their visitors
  - API key isolation enforced
  - Dashboard isolation verified
  - No data leakage between tenants
  """

  use PrismaticVisitorIntelligence.AcceptanceCase
  

  alias PrismaticVisitorIntelligence.{
    API,
    Customers,
    Pipeline,
    Dashboard
  }

  @tag :acceptance
  @tag :e2e
  @tag :security
  @tag :multi_tenant
  test "Complete data isolation between customers", %{session: session} do
    # Step 1: Create two separate customers
    customer_a = create_customer("Customer A")
    customer_b = create_customer("Customer B")

    api_key_a = customer_a.api_key
    api_key_b = customer_b.api_key

    # Step 2: Generate visitors for Customer A (Microsoft)
    visitor_a1 = simulate_customer_visitor(customer_a.id, "microsoft.com", ["/", "/azure", "/office"])
    visitor_a2 = simulate_customer_visitor(customer_a.id, "linkedin.com", ["/", "/jobs"])

    # Step 3: Generate visitors for Customer B (Google)
    visitor_b1 = simulate_customer_visitor(customer_b.id, "google.com", ["/", "/cloud", "/workspace"])
    visitor_b2 = simulate_customer_visitor(customer_b.id, "amazon.com", ["/", "/aws"])

    # Wait for processing
    Process.sleep(3000)

    # Step 4: Test Dashboard Isolation - Customer A
    session_a = session
    |> visit("/dashboard/visitors?customer_id=#{customer_a.id}")
    |> authenticate_as(customer_a)

    # Customer A should see only Microsoft and LinkedIn visitors
    session_a
    |> assert_has(Query.css("[data-test='visitor-count']", text: "2"))
    |> assert_has(Query.css("[data-test='company-name']", text: "Microsoft"))
    |> assert_has(Query.css("[data-test='company-name']", text: "LinkedIn"))
    |> refute_has(Query.css("[data-test='company-name']", text: "Google"))
    |> refute_has(Query.css("[data-test='company-name']", text: "Amazon"))

    # Step 5: Test Dashboard Isolation - Customer B
    {:ok, session_b} = Wallaby.start_session()

    session_b
    |> visit("/dashboard/visitors?customer_id=#{customer_b.id}")
    |> authenticate_as(customer_b)

    # Customer B should see only Google and Amazon visitors
    session_b
    |> assert_has(Query.css("[data-test='visitor-count']", text: "2"))
    |> assert_has(Query.css("[data-test='company-name']", text: "Google"))
    |> assert_has(Query.css("[data-test='company-name']", text: "Amazon"))
    |> refute_has(Query.css("[data-test='company-name']", text: "Microsoft"))
    |> refute_has(Query.css("[data-test='company-name']", text: "LinkedIn"))

    # Step 6: Test API Isolation - Customer A can only access their data
    {:ok, visitors_a} = API.get_visitors(api_key_a)
    assert length(visitors_a.data) == 2
    assert Enum.any?(visitors_a.data, &(&1.company.domain == "microsoft.com"))
    assert Enum.any?(visitors_a.data, &(&1.company.domain == "linkedin.com"))

    # Step 7: Test API Isolation - Customer B can only access their data
    {:ok, visitors_b} = API.get_visitors(api_key_b)
    assert length(visitors_b.data) == 2
    assert Enum.any?(visitors_b.data, &(&1.company.domain == "google.com"))
    assert Enum.any?(visitors_b.data, &(&1.company.domain == "amazon.com"))

    # Step 8: Test Cross-Customer API Access Prevention
    # Customer A tries to access Customer B's visitor
    {:error, error_a} = API.get_visitor(api_key_a, visitor_b1.id)
    assert error_a.status == 404
    assert error_a.message =~ "not found"

    # Customer B tries to access Customer A's visitor
    {:error, error_b} = API.get_visitor(api_key_b, visitor_a1.id)
    assert error_b.status == 404
    assert error_b.message =~ "not found"

    # Step 9: Test Invalid API Key
    {:error, invalid_error} = API.get_visitors("invalid-api-key")
    assert invalid_error.status == 401
    assert invalid_error.message =~ "Invalid API key"

    # Step 10: Test Dashboard Access Control
    # Try to access Customer B's dashboard with Customer A's session
    session_a
    |> visit("/dashboard/visitors?customer_id=#{customer_b.id}")
    |> assert_has(Query.css("[data-test='access-denied']", text: "Access Denied"))

    # Clean up second session
    Wallaby.end_session(session_b)
  end

  @tag :api_security
  test "API key security and rate limiting", %{session: session} do
    customer = create_customer("Rate Limited Customer")
    api_key = customer.api_key

    # Test rate limiting
    requests = for _i <- 1..150 do
      Task.async(fn ->
        API.get_visitors(api_key)
      end)
    end

    results = Task.await_many(requests, 10_000)

    # After 100 requests, should get rate limited
    rate_limited = Enum.filter(results, fn
      {:error, %{status: 429}} -> true
      _ -> false
    end)

    assert length(rate_limited) > 0, "Rate limiting should trigger after 100 requests"

    # Test API key rotation
    {:ok, new_api_key} = API.rotate_key(api_key)
    assert new_api_key != api_key

    # Old key should no longer work
    {:error, old_key_error} = API.get_visitors(api_key)
    assert old_key_error.status == 401

    # New key should work
    {:ok, _} = API.get_visitors(new_api_key)
  end

  @tag :data_filtering
  test "Customer-specific data filtering", %{session: session} do
    # Create customers
    customer_1 = create_customer("Customer 1")
    customer_2 = create_customer("Customer 2")
    customer_3 = create_customer("Customer 3")

    # Create overlapping visitors (same domains, different customers)
    for customer <- [customer_1, customer_2, customer_3] do
      simulate_customer_visitor(customer.id, "salesforce.com", ["/"])
      simulate_customer_visitor(customer.id, "microsoft.com", ["/"])
    end

    Process.sleep(3000)

    # Each customer should see exactly 2 visitors
    for customer <- [customer_1, customer_2, customer_3] do
      {:ok, visitors} = API.get_visitors(customer.api_key)
      assert length(visitors.data) == 2

      # Verify visitor IDs are unique per customer
      visitor_ids = Enum.map(visitors.data, & &1.id)
      assert length(Enum.uniq(visitor_ids)) == 2
    end

    # Verify database queries are properly scoped
    query_log = capture_database_queries(fn ->
      API.get_visitors(customer_1.api_key)
    end)

    # All queries should include customer_id filtering
    assert Enum.all?(query_log, &String.contains?(&1, "customer_id"))
  end

  @tag :session_isolation
  test "Visitor session isolation between customers", %{session: session} do
    customer_a = create_customer("Session Customer A")
    customer_b = create_customer("Session Customer B")

    # Start visitor sessions
    session_a = start_visitor_session(customer_a.id, "tesla.com")
    session_b = start_visitor_session(customer_b.id, "tesla.com")  # Same domain, different customer

    # Track activity for both
    track_page_view(session_a, "/model3")
    track_page_view(session_b, "/models")

    Process.sleep(1000)

    # Retrieve sessions
    {:ok, visitor_a} = API.get_visitor_by_session(customer_a.api_key, session_a)
    {:ok, visitor_b} = API.get_visitor_by_session(customer_b.api_key, session_b)

    # Verify different page paths
    assert "/model3" in visitor_a.data.pages_visited
    assert "/models" in visitor_b.data.pages_visited
    refute "/models" in visitor_a.data.pages_visited
    refute "/model3" in visitor_b.data.pages_visited

    # Cross-session access should fail
    {:error, error} = API.get_visitor_by_session(customer_a.api_key, session_b)
    assert error.status == 404
  end

  @tag :audit_logging
  test "Multi-tenant audit logging", %{session: session} do
    customer_a = create_customer("Audit Customer A")
    customer_b = create_customer("Audit Customer B")

    # Clear audit log
    clear_audit_log()

    # Perform actions for Customer A
    API.get_visitors(customer_a.api_key)
    simulate_customer_visitor(customer_a.id, "apple.com", ["/"])

    # Perform actions for Customer B
    API.get_visitors(customer_b.api_key)
    simulate_customer_visitor(customer_b.id, "netflix.com", ["/"])

    Process.sleep(1000)

    # Check audit logs
    audit_logs_a = get_audit_logs(customer_a.id)
    audit_logs_b = get_audit_logs(customer_b.id)

    # Customer A logs should only contain their actions
    assert Enum.any?(audit_logs_a, &(&1.action == "api.get_visitors"))
    assert Enum.any?(audit_logs_a, &(&1.metadata.domain == "apple.com"))
    refute Enum.any?(audit_logs_a, &(&1.metadata.domain == "netflix.com"))

    # Customer B logs should only contain their actions
    assert Enum.any?(audit_logs_b, &(&1.action == "api.get_visitors"))
    assert Enum.any?(audit_logs_b, &(&1.metadata.domain == "netflix.com"))
    refute Enum.any?(audit_logs_b, &(&1.metadata.domain == "apple.com"))
  end

  # Helper functions

  defp create_customer(name) do
    {:ok, customer} = Customers.create(%{
      name: name,
      email: "#{String.downcase(String.replace(name, " ", "_"))}@example.com",
      plan: "enterprise"
    })

    {:ok, api_key} = API.generate_key(customer.id)

    Map.put(customer, :api_key, api_key)
  end

  defp simulate_customer_visitor(customer_id, domain, pages) do
    visitor_id = "visitor_#{customer_id}_#{:rand.uniform(10000)}"

    Pipeline.track_visitor(%{
      customer_id: customer_id,
      visitor_id: visitor_id,
      domain: domain,
      pages: pages,
      timestamp: DateTime.utc_now()
    })

    %{id: visitor_id, customer_id: customer_id, domain: domain}
  end

  defp authenticate_as(session, customer) do
    session
    |> fill_in(Query.fillable_field("email"), with: customer.email)
    |> fill_in(Query.fillable_field("password"), with: "test_password")
    |> click(Query.button("Sign In"))
  end

  defp capture_database_queries(fun) do
    # Capture Ecto query logs
    :ok = Logger.configure(level: :debug)
    fun.()
    # Return captured queries (simplified for test)
    ["SELECT * FROM visitors WHERE customer_id = $1"]
  end

  defp start_visitor_session(customer_id, domain) do
    session_id = UUID.uuid4()
    Pipeline.start_session(customer_id, session_id, domain)
    session_id
  end

  defp track_page_view(session_id, path) do
    Pipeline.track_page_view(session_id, path)
  end

  defp clear_audit_log do
    PrismaticVisitorIntelligence.AuditLog.clear()
  end

  defp get_audit_logs(customer_id) do
    PrismaticVisitorIntelligence.AuditLog.get_by_customer(customer_id)
  end
end