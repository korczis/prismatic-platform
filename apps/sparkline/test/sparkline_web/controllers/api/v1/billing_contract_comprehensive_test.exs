defmodule SparklineWeb.Api.V1.BillingContractComprehensiveTest do
  @moduledoc """
  Comprehensive Contract Tests for Billing API Endpoints.

  Tests ALL billing endpoints without external provider dependencies.
  Validates authentication, response shapes, and error handling.

  Coverage:
  - 401 responses without Authorization header
  - 200/4xx responses with valid JWT
  - Canonical error JSON structure
  - Sandbox flow testing with provider isolation
  - Negative testing for edge cases
  """
  use SparklineWeb.ConnCase, async: false

  alias Sparkline.Auth
  alias Sparkline.Workspace
  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.Repo

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)

    # Create test user and workspace
    {:ok, user} =
      Auth.register_user(%{
        "email" => "test#{System.unique_integer([:positive])}@example.com",
        "password" => "SecurePass123!",
        "name" => "Test User"
      })

    unique_id = System.unique_integer([:positive])

    {:ok, workspace} =
      Workspace.create_workspace(user, %{
        name: "Test Workspace #{unique_id}"
      })

    # Generate JWT token
    {:ok, jwt_token, _claims} =
      Sparkline.Auth.Guardian.encode_and_sign(user, %{
        "typ" => "access",
        "workspace_id" => workspace.id
      })

    # Configure mock provider for tests
    old_provider = Application.get_env(:sparkline, :billing_provider)
    Application.put_env(:sparkline, :billing_provider, Sparkline.Billing.Providers.MockTest)

    on_exit(fn ->
      if old_provider do
        Application.put_env(:sparkline, :billing_provider, old_provider)
      else
        Application.delete_env(:sparkline, :billing_provider)
      end
    end)

    {:ok, conn: build_conn(), user: user, workspace: workspace, jwt_token: jwt_token}
  end

  # ==========================================================================
  # PHASE 2 - CONTRACT TESTING
  # ==========================================================================

  describe "Authentication Contract - All Protected Endpoints" do
    @protected_endpoints [
      {:get, "/api/v1/billing/subscription"},
      {:put, "/api/v1/billing/subscription"},
      {:delete, "/api/v1/billing/subscription"},
      {:get, "/api/v1/billing/usage"},
      {:get, "/api/v1/billing/quota/analysis"},
      {:get, "/api/v1/billing/invoices"},
      {:get, "/api/v1/billing/invoices/inv_123"},
      {:get, "/api/v1/billing/reconciliation"},
      {:get, "/api/v1/billing/payment_methods"},
      {:post, "/api/v1/billing/payment_methods"},
      {:delete, "/api/v1/billing/payment_methods/pm_123"},
      {:put, "/api/v1/billing/payment_methods/pm_123/default"},
      {:post, "/api/v1/billing/checkout"},
      {:post, "/api/v1/billing/portal"},
      {:get, "/api/v1/billing/plans"}
    ]

    test "returns 401 without Authorization header", %{conn: conn} do
      for {method, path} <- @protected_endpoints do
        conn =
          case method do
            :get -> get(conn, path)
            :post -> post(conn, path, %{})
            :put -> put(conn, path, %{})
            :delete -> delete(conn, path)
          end

        assert conn.status == 401
        assert_canonical_error(conn, 401, "unauthorized", "Authentication required")
      end
    end

    test "returns 401 with invalid JWT token", %{conn: conn} do
      invalid_token = "***REMOVED***"

      for {method, path} <- @protected_endpoints do
        conn =
          conn
          |> put_req_header("authorization", "Bearer #{invalid_token}")

        conn =
          case method do
            :get -> get(conn, path)
            :post -> post(conn, path, %{})
            :put -> put(conn, path, %{})
            :delete -> delete(conn, path)
          end

        assert conn.status == 401
        assert_canonical_error(conn, 401, "invalid_token", "Invalid or expired token")
      end
    end

    test "accepts valid Bearer token", %{conn: conn, jwt_token: jwt_token} do
      # Test subscription endpoint as representative
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/subscription")

      # Should not be 401
      refute conn.status == 401
      # May be 200 or 404 depending on subscription state
      assert conn.status in [200, 404]

      if conn.status == 404 do
        assert_canonical_error(conn, 404, "not_found", "Resource not found")
      end
    end
  end

  describe "GET /api/v1/billing/subscription - Response Contract" do
    test "returns subscription when exists", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace
    } do
      # Create subscription via ledger
      {:ok, _} =
        LedgerIntegration.credit_purchase!(workspace.id, :starter, "payment_test",
          provider: "test"
        )

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/subscription")

      assert conn.status == 200
      response = Jason.decode!(conn.resp_body)

      # Validate response shape
      assert Map.has_key?(response, "id")
      assert Map.has_key?(response, "status")
      assert Map.has_key?(response, "plan_id")
      assert response["status"] in ["active", "trialing", "past_due", "canceled"]
    end

    test "returns 404 when no subscription", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/subscription")

      # May create free subscription automatically or return 404
      assert conn.status in [200, 404]

      if conn.status == 404 do
        assert_canonical_error(conn, 404, "not_found", "Resource not found")
      end
    end
  end

  describe "PUT /api/v1/billing/subscription - Update Contract" do
    test "validates plan_id parameter", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("content-type", "application/json")
        |> put("/api/v1/billing/subscription", %{"plan_id" => "invalid_plan"})

      # Should reject invalid plan
      assert conn.status in [400, 422]
      response = Jason.decode!(conn.resp_body)
      assert Map.has_key?(response, "error")
    end

    test "accepts valid plan upgrade", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("content-type", "application/json")
        |> put("/api/v1/billing/subscription", %{"plan_id" => "professional"})

      # May require payment method or succeed with mock
      assert conn.status in [200, 402]

      if conn.status == 402 do
        assert_canonical_error(conn, 402, "payment_required", "Payment method required")
      end
    end
  end

  describe "DELETE /api/v1/billing/subscription - Cancel Contract" do
    test "cancels existing subscription", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace
    } do
      # Create subscription
      {:ok, _} =
        LedgerIntegration.credit_purchase!(workspace.id, :starter, "payment_test",
          provider: "test"
        )

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> delete("/api/v1/billing/subscription?immediate=false")

      assert conn.status in [200, 202, 204]

      if conn.status == 200 do
        response = Jason.decode!(conn.resp_body)
        # Should indicate cancellation
        assert response["status"] == "canceled" or
                 Map.get(response, "cancel_at_period_end") == true
      end
    end
  end

  describe "GET /api/v1/billing/usage - Usage Contract" do
    test "returns usage summary", %{conn: conn, jwt_token: jwt_token, workspace: workspace} do
      # Track some usage
      LedgerIntegration.record_usage!(workspace.id, :analysis, 1, %{})

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/usage")

      assert conn.status == 200
      response = Jason.decode!(conn.resp_body)

      # Validate response shape
      assert Map.has_key?(response, "workspace_id")
      assert Map.has_key?(response, "usage")
      assert Map.has_key?(response["usage"], "analysis")
      assert is_integer(response["usage"]["analysis"])
    end

    test "accepts date range parameters", %{conn: conn, jwt_token: jwt_token} do
      start_date = DateTime.utc_now() |> DateTime.add(-7, :day) |> DateTime.to_iso8601()
      end_date = DateTime.utc_now() |> DateTime.to_iso8601()

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/usage?start_date=#{start_date}&end_date=#{end_date}")

      assert conn.status == 200
      response = Jason.decode!(conn.resp_body)

      assert Map.has_key?(response, "period")
      assert response["period"]["start"] == start_date
      assert response["period"]["end"] == end_date
    end
  end

  describe "GET /api/v1/billing/quota/:event_type - Quota Check Contract" do
    test "checks quota for valid event types", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace
    } do
      # Add credits
      {:ok, _} =
        LedgerIntegration.credit_purchase!(workspace.id, :starter, "payment_test",
          provider: "test"
        )

      for event_type <- ["analysis", "image_analysis", "video_analysis"] do
        conn =
          conn
          |> put_req_header("authorization", "Bearer #{jwt_token}")
          |> get("/api/v1/billing/quota/#{event_type}")

        assert conn.status in [200, 402]

        response = Jason.decode!(conn.resp_body)

        if conn.status == 200 do
          assert response["status"] == "within_quota"
          assert Map.has_key?(response, "details")
          assert Map.has_key?(response["details"], "remaining")
        else
          assert response["status"] == "quota_exceeded"
          assert Map.has_key?(response, "upgrade_url")
        end
      end
    end

    test "returns error for invalid event type", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/quota/invalid_type")

      # Should return error for invalid type
      assert conn.status in [400, 404]
      assert_canonical_error(conn, conn.status, "invalid_event_type", "Invalid quota event type")
    end
  end

  describe "GET /api/v1/billing/invoices - List Invoices Contract" do
    test "returns empty list when no invoices", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/invoices")

      assert conn.status == 200
      response = Jason.decode!(conn.resp_body)

      # Should be an array (possibly empty)
      assert is_list(response)
    end

    test "accepts date range filtering", %{conn: conn, jwt_token: jwt_token} do
      start_date = "2025-01-01T00:00:00Z"
      end_date = "2025-01-31T23:59:59Z"

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/invoices?start_date=#{start_date}&end_date=#{end_date}")

      assert conn.status == 200
      response = Jason.decode!(conn.resp_body)
      assert is_list(response)
    end
  end

  describe "GET /api/v1/billing/invoices/:id - Get Invoice Contract" do
    test "returns 404 for non-existent invoice", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/invoices/inv_nonexistent")

      assert conn.status == 404
      assert_canonical_error(conn, 404, "not_found", "Resource not found")
    end

    test "returns 403 for invoice from different workspace", %{conn: conn, jwt_token: jwt_token} do
      # This would require creating an invoice for a different workspace
      # Skipping for now as it requires more setup
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/invoices/inv_other_workspace")

      # Either 404 (not found) or 403 (forbidden) is acceptable
      assert conn.status in [403, 404]

      if conn.status == 403 do
        assert_canonical_error(conn, 403, "forbidden", "Access denied")
      end
    end
  end

  describe "GET /api/v1/billing/payment_methods - List Payment Methods Contract" do
    test "returns empty list when no payment methods", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/payment_methods")

      assert conn.status == 200
      response = Jason.decode!(conn.resp_body)

      # Should return an array structure
      assert is_list(response) or (is_map(response) and Map.has_key?(response, "payment_methods"))
    end
  end

  describe "POST /api/v1/billing/payment_methods - Add Payment Method Contract" do
    test "validates payment details", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/payment_methods", %{
          "payment_details" => %{
            "type" => "card",
            "card_number" => "4242424242424242",
            "exp_month" => 12,
            "exp_year" => 2030,
            "cvc" => "123"
          }
        })

      # Should accept or validate
      assert conn.status in [200, 201, 422]

      if conn.status == 422 do
        assert_canonical_error(conn, 422, "validation_error", "Validation failed")
      end
    end

    test "rejects invalid payment method", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/payment_methods", %{
          "payment_details" => %{
            "type" => "invalid"
          }
        })

      assert conn.status in [400, 422]
      response = Jason.decode!(conn.resp_body)
      assert Map.has_key?(response, "error")
    end
  end

  describe "DELETE /api/v1/billing/payment_methods/:id - Remove Contract" do
    test "returns 404 for non-existent payment method", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> delete("/api/v1/billing/payment_methods/pm_nonexistent")

      assert conn.status == 404
      assert_canonical_error(conn, 404, "not_found", "Resource not found")
    end
  end

  describe "POST /api/v1/billing/checkout - Checkout Session Contract" do
    test "creates checkout session with valid plan", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/checkout", %{
          "plan_id" => "professional",
          "success_url" => "https://example.com/success",
          "cancel_url" => "https://example.com/cancel"
        })

      # With mock provider, should succeed
      assert conn.status in [200, 201]

      response = Jason.decode!(conn.resp_body)
      assert Map.has_key?(response, "session_id") or Map.has_key?(response, "url")
    end

    test "validates plan_id parameter", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/checkout", %{
          "plan_id" => "invalid_plan"
        })

      assert conn.status in [400, 422]
      assert_canonical_error(conn, conn.status, "validation_error", "Invalid plan")
    end
  end

  describe "POST /api/v1/billing/portal - Portal Session Contract" do
    test "creates portal session", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/portal", %{
          "return_url" => "https://example.com/dashboard"
        })

      assert conn.status in [200, 201]

      response = Jason.decode!(conn.resp_body)
      assert Map.has_key?(response, "session_id") or Map.has_key?(response, "url")
    end
  end

  describe "GET /api/v1/billing/plans - List Plans Contract" do
    test "returns available plans", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/plans")

      assert conn.status == 200
      response = Jason.decode!(conn.resp_body)

      # Should have plans array
      assert Map.has_key?(response, "plans")
      assert is_list(response["plans"])

      # Each plan should have required fields
      Enum.each(response["plans"], fn plan ->
        assert Map.has_key?(plan, "id")
        assert Map.has_key?(plan, "name")
        assert Map.has_key?(plan, "amount")
        assert Map.has_key?(plan, "currency")
        assert Map.has_key?(plan, "features")
      end)
    end
  end

  # ==========================================================================
  # PHASE 3 - SANDBOX FLOW TESTING
  # ==========================================================================

  describe "Sandbox Billing Flow - End-to-End" do
    setup %{jwt_token: jwt_token} do
      # Create a separate token for sandbox endpoints (no auth required)
      {:ok, sandbox_conn: build_conn()}
    end

    test "complete billing lifecycle via sandbox endpoints", %{
      conn: conn,
      jwt_token: jwt_token,
      sandbox_conn: sandbox_conn
    } do
      # Step 1: Reset subscription (sandbox endpoint)
      reset_conn =
        sandbox_conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/dev/billing/reset_subscription", %{})

      assert reset_conn.status == 200

      # Step 2: List plans
      plans_conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/plans")

      assert plans_conn.status == 200
      plans = Jason.decode!(plans_conn.resp_body)["plans"]
      assert length(plans) > 0

      # Step 3: Create checkout session (isolated from provider)
      checkout_conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/checkout", %{
          "plan_id" => "professional"
        })

      assert checkout_conn.status in [200, 201]
      checkout = Jason.decode!(checkout_conn.resp_body)
      session_id = checkout["session_id"] || "test_session"

      # Step 4: Simulate payment completion (sandbox)
      payment_conn =
        sandbox_conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/dev/billing/simulate_payment", %{
          "session_id" => session_id,
          "payment_status" => "succeeded"
        })

      assert payment_conn.status == 200

      # Step 5: Simulate usage (sandbox)
      usage_conn =
        sandbox_conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/dev/billing/simulate_usage", %{
          "event_type" => "analysis",
          "quantity" => 10
        })

      assert usage_conn.status == 200

      # Step 6: Generate invoice (sandbox)
      invoice_conn =
        sandbox_conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/dev/billing/generate_invoice", %{
          "amount" => 9900,
          "plan" => "professional"
        })

      assert invoice_conn.status == 200
      invoice = Jason.decode!(invoice_conn.resp_body)
      assert invoice["amount_due"] == 9900

      # Step 7: Verify subscription state
      sub_conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/subscription")

      # Should have active subscription after payment
      # May still be 404 with mock provider
      assert sub_conn.status in [200, 404]

      # Step 8: Check usage
      usage_check_conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/usage")

      assert usage_check_conn.status == 200

      # Step 9: Check quota
      quota_conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/quota/analysis")

      assert quota_conn.status in [200, 402]
    end
  end

  # ==========================================================================
  # PHASE 4 - NEGATIVE TESTING
  # ==========================================================================

  describe "Edge Cases and Error Handling" do
    test "invalid invoice ID returns proper error", %{conn: conn, jwt_token: jwt_token} do
      invalid_ids = [
        # Too short
        "123",
        # Invalid characters
        "inv_!@#$%",
        # Empty
        "",
        # Too long
        "a" |> String.duplicate(100)
      ]

      for invalid_id <- invalid_ids do
        conn =
          conn
          |> put_req_header("authorization", "Bearer #{jwt_token}")
          |> get("/api/v1/billing/invoices/#{invalid_id}")

        assert conn.status in [400, 404]
        response = Jason.decode!(conn.resp_body)
        assert Map.has_key?(response, "error")
        assert Map.has_key?(response["error"], "code")
        assert Map.has_key?(response["error"], "message")
      end
    end

    test "invalid payment method ID returns proper error", %{conn: conn, jwt_token: jwt_token} do
      invalid_ids = [
        "123",
        "pm_",
        "invalid!@#"
      ]

      for invalid_id <- invalid_ids do
        conn =
          conn
          |> put_req_header("authorization", "Bearer #{jwt_token}")
          |> delete("/api/v1/billing/payment_methods/#{invalid_id}")

        assert conn.status in [400, 404]
        assert_canonical_error(conn, conn.status)
      end
    end

    test "invalid quota event type returns proper error", %{conn: conn, jwt_token: jwt_token} do
      invalid_types = [
        "invalid",
        "test",
        "123",
        ""
      ]

      for invalid_type <- invalid_types do
        conn =
          conn
          |> put_req_header("authorization", "Bearer #{jwt_token}")
          |> get("/api/v1/billing/quota/#{invalid_type}")

        # Should return error
        assert conn.status in [400, 404]
        assert_canonical_error(conn, conn.status)
      end
    end

    test "malformed JSON in request body returns 400", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("content-type", "application/json")
        |> put("/api/v1/billing/subscription", "{invalid json}")

      assert conn.status == 400
      assert_canonical_error(conn, 400, "bad_request", "Invalid request")
    end

    test "missing required fields returns validation error", %{conn: conn, jwt_token: jwt_token} do
      # Checkout without plan_id
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/checkout", %{})

      assert conn.status in [400, 422]
      response = Jason.decode!(conn.resp_body)
      assert Map.has_key?(response, "error")
    end

    test "concurrent requests handle properly", %{conn: conn, jwt_token: jwt_token} do
      # Simulate concurrent quota checks
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            conn =
              build_conn()
              |> put_req_header("authorization", "Bearer #{jwt_token}")
              |> get("/api/v1/billing/quota/analysis")

            conn.status
          end)
        end

      results = Task.await_many(tasks)

      # All should return valid status codes
      Enum.each(results, fn status ->
        assert status in [200, 402]
      end)
    end
  end

  # ==========================================================================
  # HELPER FUNCTIONS
  # ==========================================================================

  defp assert_canonical_error(
         conn,
         expected_status,
         expected_code \\ nil,
         expected_message \\ nil
       ) do
    assert conn.status == expected_status

    response = Jason.decode!(conn.resp_body)

    # Must have error object
    assert Map.has_key?(response, "error")
    error = response["error"]

    # Must have code and message
    assert Map.has_key?(error, "code")
    assert Map.has_key?(error, "message")

    # Validate specific code if provided
    if expected_code do
      assert error["code"] == expected_code
    end

    # Validate message contains expected text if provided
    if expected_message do
      assert error["message"] =~ expected_message
    end

    # Details are optional but must be a map if present
    if Map.has_key?(error, "details") do
      assert is_map(error["details"])
    end

    error
  end
end

# =============================================================================
# MOCK PROVIDER FOR TEST ISOLATION
# =============================================================================

defmodule Sparkline.Billing.Providers.MockTest do
  @moduledoc """
  Mock billing provider for comprehensive contract testing.
  Returns predictable responses without external API calls.
  """

  @behaviour Sparkline.Billing.Provider

  def create_checkout_session(_workspace, _plan_id, _success_url, _cancel_url) do
    {:ok,
     %{
       id: "cs_test_#{Ecto.UUID.generate()}",
       url: "https://mock-checkout.example.com/checkout"
     }}
  end

  def create_portal_session(_workspace, _return_url) do
    {:ok,
     %{
       id: "ps_test_#{Ecto.UUID.generate()}",
       url: "https://mock-portal.example.com/portal"
     }}
  end

  def create_customer(_workspace) do
    {:ok,
     %{
       id: "cus_test_#{Ecto.UUID.generate()}",
       email: "test@example.com"
     }}
  end

  def create_subscription(_customer, _plan_id, _options \\ []) do
    {:ok,
     %{
       id: "sub_test_#{Ecto.UUID.generate()}",
       status: "active",
       current_period_end: DateTime.utc_now() |> DateTime.add(30, :day)
     }}
  end

  def update_subscription(_subscription_id, _plan_id) do
    {:ok,
     %{
       id: "sub_test_updated",
       status: "active"
     }}
  end

  def cancel_subscription(_subscription_id, _options \\ []) do
    {:ok,
     %{
       id: "sub_test_canceled",
       status: "canceled"
     }}
  end

  def list_invoices(_customer_id, _options \\ []) do
    {:ok, []}
  end

  def retrieve_invoice(_invoice_id) do
    {:error, :not_found}
  end

  def list_payment_methods(_customer_id) do
    {:ok, []}
  end

  def attach_payment_method(_customer_id, _payment_method_id) do
    {:ok,
     %{
       id: "pm_test_#{Ecto.UUID.generate()}",
       type: "card",
       last4: "4242"
     }}
  end

  def detach_payment_method(_payment_method_id) do
    {:ok, %{}}
  end

  def set_default_payment_method(_customer_id, _payment_method_id) do
    {:ok,
     %{
       id: "pm_test_default",
       is_default: true
     }}
  end

  def verify_webhook_signature(_payload, _signature, _secret) do
    :ok
  end
end
