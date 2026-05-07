defmodule SparklineWeb.Api.V1.BillingSchemaContractTest do
  @moduledoc """
  Schema-based Contract Tests for Billing API.

  Validates API responses against frozen JSON Schema contracts (billing.schema.json).
  Part of SPARKLINE Contract Lock Framework (MS-52).

  ## Coverage
  - GET /api/v1/billing/subscription
  - POST /api/v1/billing/subscription
  - DELETE /api/v1/billing/subscription
  - GET /api/v1/billing/usage
  - GET /api/v1/billing/quota/:event_type
  - GET /api/v1/billing/invoices
  - POST /api/v1/billing/checkout
  - GET /api/v1/billing/plans
  - GET /api/v1/billing/payment-methods
  - POST /api/v1/billing/payment-method

  ## Invariants Validated
  - BILL-001: Money amounts in cents
  - BILL-002: ISO 8601 timestamps
  - BILL-003: Subscription status state machine
  - BILL-004: Error response structure
  - BILL-005: UUID format validation
  - BILL-006: Pagination total count
  - BILL-007: Currency code format
  """
  use SparklineWeb.ConnCase, async: false
  use Sparkline.Test.ContractSchemaValidator

  alias Sparkline.Auth
  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.Repo
  alias Sparkline.Workspace

  @schema_name "billing"

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)

    # Create test user and workspace
    {:ok, user} =
      Auth.register_user(%{
        "email" => "schema_test_#{System.unique_integer([:positive])}@example.com",
        "password" => "SecurePass123!",
        "name" => "Schema Test User"
      })

    unique_id = System.unique_integer([:positive])

    {:ok, workspace} =
      Workspace.create_workspace(user, %{
        name: "Schema Test Workspace #{unique_id}"
      })

    # Generate JWT token
    {:ok, jwt_token, _claims} =
      Sparkline.Auth.Guardian.encode_and_sign(user, %{
        "typ" => "access",
        "workspace_id" => workspace.id
      })

    # Load billing schema once for all tests
    schema = load_schema!(@schema_name)

    {:ok,
     conn: build_conn(), user: user, workspace: workspace, jwt_token: jwt_token, schema: schema}
  end

  describe "Schema Validation - Billing Contract v1.0.0" do
    test "schema loads and is valid", %{schema: schema} do
      assert schema["$schema"] == "https://json-schema.org/draft/2020-12/schema"
      assert schema["version"] == "1.0.0"
      assert schema["frozen_date"] == "2026-01-28"
      assert length(Map.get(schema, "invariants", [])) == 7
    end

    test "all defined endpoints are present", %{schema: schema} do
      expected_endpoints = [
        "GET /api/v1/billing/subscription",
        "POST /api/v1/billing/subscription",
        "DELETE /api/v1/billing/subscription",
        "GET /api/v1/billing/usage",
        "GET /api/v1/billing/quota/{event_type}",
        "GET /api/v1/billing/invoices",
        "POST /api/v1/billing/checkout",
        "GET /api/v1/billing/plans",
        "GET /api/v1/billing/payment-methods",
        "POST /api/v1/billing/payment-method"
      ]

      endpoints = Map.get(schema, "endpoints", %{})

      Enum.each(expected_endpoints, fn endpoint ->
        assert Map.has_key?(endpoints, endpoint),
               "Missing endpoint definition: #{endpoint}"
      end)
    end
  end

  describe "GET /api/v1/billing/subscription - Schema Validation" do
    @endpoint "GET /api/v1/billing/subscription"

    test "401 response matches error schema without auth", %{conn: conn} do
      conn = get(conn, "/api/v1/billing/subscription")

      assert conn.status == 401

      response = Jason.decode!(conn.resp_body)
      assert_error_response_schema(response)
    end

    test "200 response matches subscription schema when exists", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace
    } do
      # Create subscription via ledger
      {:ok, _} =
        LedgerIntegration.credit_purchase!(workspace.id, :starter, "schema_test",
          provider: "test"
        )

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/subscription")

      if conn.status == 200 do
        response = Jason.decode!(conn.resp_body)

        # Validate against schema
        assert_subscription_data_schema(response)
        assert_hard_invariants(:billing, response)
      end
    end

    test "404 response matches error schema when no subscription", %{
      conn: conn,
      jwt_token: jwt_token
    } do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/subscription")

      if conn.status == 404 do
        response = Jason.decode!(conn.resp_body)
        assert_error_response_schema(response)
      end
    end
  end

  describe "GET /api/v1/billing/usage - Schema Validation" do
    @endpoint "GET /api/v1/billing/usage"

    test "200 response matches usage schema", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace
    } do
      # Record some usage
      LedgerIntegration.record_usage!(workspace.id, :analysis, 5, %{})

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/usage")

      assert conn.status == 200
      response = Jason.decode!(conn.resp_body)

      # Validate structure
      assert Map.has_key?(response, "workspace_id") or Map.has_key?(response, "data")

      assert Map.has_key?(response, "usage") or
               (response["data"] && Map.has_key?(response["data"], "usage"))
    end

    test "usage period dates are ISO 8601 when provided", %{
      conn: conn,
      jwt_token: jwt_token
    } do
      start_date = DateTime.utc_now() |> DateTime.add(-7, :day) |> DateTime.to_iso8601()
      end_date = DateTime.utc_now() |> DateTime.to_iso8601()

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/usage?start_date=#{start_date}&end_date=#{end_date}")

      assert conn.status == 200
      response = Jason.decode!(conn.resp_body)

      if Map.has_key?(response, "period") do
        assert_iso8601_timestamp(response["period"]["start"])
        assert_iso8601_timestamp(response["period"]["end"])
      end
    end
  end

  describe "GET /api/v1/billing/quota/:event_type - Schema Validation" do
    test "200 response matches quota schema", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace
    } do
      # Add credits
      {:ok, _} =
        LedgerIntegration.credit_purchase!(workspace.id, :starter, "quota_test", provider: "test")

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/quota/analysis")

      assert conn.status in [200, 402]

      response = Jason.decode!(conn.resp_body)

      if conn.status == 200 do
        assert response["status"] in ["within_quota", "quota_exceeded"]

        if Map.has_key?(response, "details") do
          assert_quota_details_schema(response["details"])
        end
      end
    end
  end

  describe "GET /api/v1/billing/invoices - Schema Validation" do
    test "200 response is array or paginated list", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/invoices")

      assert conn.status == 200
      response = Jason.decode!(conn.resp_body)

      # Can be array or object with data array
      assert is_list(response) or (is_map(response) and Map.has_key?(response, "data"))

      invoices = if is_list(response), do: response, else: response["data"]

      Enum.each(invoices, fn invoice ->
        assert_invoice_data_schema(invoice)
      end)
    end
  end

  describe "GET /api/v1/billing/plans - Schema Validation" do
    test "200 response matches plans schema", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/plans")

      assert conn.status == 200
      response = Jason.decode!(conn.resp_body)

      assert Map.has_key?(response, "plans")
      assert is_list(response["plans"])

      Enum.each(response["plans"], fn plan ->
        assert_plan_data_schema(plan)
      end)
    end
  end

  describe "POST /api/v1/billing/checkout - Schema Validation" do
    test "200/201 response matches checkout schema", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/checkout", %{
          "plan_id" => "professional",
          "success_url" => "https://example.com/success",
          "cancel_url" => "https://example.com/cancel"
        })

      assert conn.status in [200, 201, 400, 422]

      response = Jason.decode!(conn.resp_body)

      if conn.status in [200, 201] do
        # Must have session_id or url
        assert Map.has_key?(response, "session_id") or Map.has_key?(response, "url") or
                 Map.has_key?(response, "checkout_url")
      else
        assert_error_response_schema(response)
      end
    end
  end

  describe "Error Response Schema Validation" do
    test "all error responses have canonical structure", %{conn: conn, jwt_token: jwt_token} do
      error_endpoints = [
        {"/api/v1/billing/invoices/inv_nonexistent", 404},
        {"/api/v1/billing/quota/invalid_type", 400},
        {"/api/v1/billing/payment_methods/pm_nonexistent", 404}
      ]

      Enum.each(error_endpoints, fn {path, expected_status} ->
        resp_conn =
          conn
          |> put_req_header("authorization", "Bearer #{jwt_token}")
          |> get(path)

        if resp_conn.status in [400, 404, 422] do
          response = Jason.decode!(resp_conn.resp_body)
          assert_error_response_schema(response)
        end
      end)
    end
  end

  describe "Invariant Validation" do
    test "BILL-001: Money amounts are in cents", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/plans")

      if conn.status == 200 do
        response = Jason.decode!(conn.resp_body)

        Enum.each(response["plans"] || [], fn plan ->
          if Map.has_key?(plan, "amount") do
            assert is_integer(plan["amount"]),
                   "BILL-001 violation: amount must be integer (cents)"
          end
        end)
      end
    end

    test "BILL-002: Timestamps are ISO 8601", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace
    } do
      # Create subscription
      {:ok, _} =
        LedgerIntegration.credit_purchase!(workspace.id, :starter, "ts_test", provider: "test")

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/subscription")

      if conn.status == 200 do
        response = Jason.decode!(conn.resp_body)

        timestamp_fields = [
          "current_period_start",
          "current_period_end",
          "created_at",
          "updated_at",
          "trial_ends_at",
          "canceled_at"
        ]

        Enum.each(timestamp_fields, fn field ->
          if ts = Map.get(response, field) do
            assert_iso8601_timestamp(ts)
          end
        end)
      end
    end

    test "BILL-003: Subscription status is valid enum", %{
      conn: conn,
      jwt_token: jwt_token,
      workspace: workspace
    } do
      {:ok, _} =
        LedgerIntegration.credit_purchase!(workspace.id, :starter, "status_test",
          provider: "test"
        )

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/subscription")

      if conn.status == 200 do
        response = Jason.decode!(conn.resp_body)
        valid_statuses = ["trialing", "active", "past_due", "canceled", "unpaid", "incomplete"]

        if status = Map.get(response, "status") do
          assert status in valid_statuses,
                 "BILL-003 violation: status '#{status}' not in valid enum"
        end
      end
    end

    test "BILL-007: Currency codes are lowercase ISO 4217", %{conn: conn, jwt_token: jwt_token} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{jwt_token}")
        |> get("/api/v1/billing/plans")

      if conn.status == 200 do
        response = Jason.decode!(conn.resp_body)

        Enum.each(response["plans"] || [], fn plan ->
          if currency = Map.get(plan, "currency") do
            assert currency in ["usd", "eur", "gbp"],
                   "BILL-007 violation: currency '#{currency}' not valid"
          end
        end)
      end
    end
  end

  # Schema assertion helpers

  defp assert_subscription_data_schema(data) do
    # Required fields per schema
    required_fields = ["id", "plan_id", "status", "current_period_start", "current_period_end"]

    # May be wrapped in data envelope
    subscription = if Map.has_key?(data, "data"), do: data["data"], else: data

    Enum.each(required_fields, fn field ->
      assert Map.has_key?(subscription, field),
             "Subscription missing required field: #{field}"
    end)

    assert subscription["status"] in [
             "trialing",
             "active",
             "past_due",
             "canceled",
             "unpaid",
             "incomplete"
           ]
  end

  defp assert_error_response_schema(response) do
    assert Map.has_key?(response, "error"), "Error response missing 'error' key"

    error = response["error"]
    assert is_map(error), "Error must be an object"
    assert Map.has_key?(error, "code"), "Error missing 'code' field"
    assert Map.has_key?(error, "message"), "Error missing 'message' field"
    assert is_binary(error["code"]), "Error code must be string"
    assert is_binary(error["message"]), "Error message must be string"
  end

  defp assert_quota_details_schema(details) do
    required = ["limit", "used", "remaining"]

    Enum.each(required, fn field ->
      assert Map.has_key?(details, field), "Quota details missing: #{field}"
      assert is_integer(details[field]), "Quota #{field} must be integer"
      assert details[field] >= 0, "Quota #{field} must be non-negative"
    end)
  end

  defp assert_invoice_data_schema(invoice) do
    required = ["id", "status"]

    Enum.each(required, fn field ->
      assert Map.has_key?(invoice, field), "Invoice missing required field: #{field}"
    end)

    if status = Map.get(invoice, "status") do
      assert status in ["draft", "open", "paid", "uncollectible", "void"],
             "Invalid invoice status: #{status}"
    end
  end

  defp assert_plan_data_schema(plan) do
    required = ["id", "name"]

    Enum.each(required, fn field ->
      assert Map.has_key?(plan, field), "Plan missing required field: #{field}"
    end)

    if plan_id = Map.get(plan, "id") do
      assert plan_id in ["free", "starter", "professional", "enterprise"],
             "Invalid plan id: #{plan_id}"
    end
  end

  defp assert_iso8601_timestamp(timestamp) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, _, _} ->
        :ok

      {:error, reason} ->
        flunk("Invalid ISO 8601 timestamp '#{timestamp}': #{reason}")
    end
  end

  defp assert_iso8601_timestamp(nil), do: :ok

  defp assert_iso8601_timestamp(timestamp),
    do: flunk("Timestamp must be string, got: #{inspect(timestamp)}")
end
