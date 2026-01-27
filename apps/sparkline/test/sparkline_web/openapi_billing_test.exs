defmodule SparklineWeb.OpenApiBillingTest do
  use SparklineWeb.ConnCase

  describe "OpenAPI Billing Schema Validation" do
    test "billing endpoints are exposed in OpenAPI spec", %{conn: conn} do
      conn = get(conn, "/api/openapi")
      spec = json_response(conn, 200)

      # Check that billing paths exist
      paths = Map.keys(spec["paths"])

      # Target endpoints
      assert "/api/v1/billing/checkout" in paths
      assert "/api/v1/billing/portal" in paths
      assert "/api/v1/billing/subscription" in paths
      assert "/api/v1/billing/usage" in paths
      assert "/api/v1/billing/quota/{event_type}" in paths
    end

    test "billing schemas are properly defined", %{conn: conn} do
      conn = get(conn, "/api/openapi")
      spec = json_response(conn, 200)

      schemas = Map.keys(spec["components"]["schemas"])

      # Check request schemas
      assert "CheckoutSessionRequest" in schemas
      assert "PortalSessionRequest" in schemas

      # Check response schemas
      assert "CheckoutSessionResponse" in schemas
      assert "PortalSessionResponse" in schemas
      assert "SubscriptionResponse" in schemas
      assert "UsageResponse" in schemas
      assert "QuotaResponse" in schemas
    end

    test "checkout endpoint has proper schema references", %{conn: conn} do
      conn = get(conn, "/api/openapi")
      spec = json_response(conn, 200)

      checkout_spec = spec["paths"]["/api/v1/billing/checkout"]["post"]

      # Check request body
      assert checkout_spec["requestBody"]["content"]["application/json"]["schema"]["$ref"] =~
               "CheckoutSessionRequest"

      # Check response
      assert checkout_spec["responses"]["200"]["content"]["application/json"]["schema"]["$ref"] =~
               "CheckoutSessionResponse"
    end

    test "portal endpoint has proper schema references", %{conn: conn} do
      conn = get(conn, "/api/openapi")
      spec = json_response(conn, 200)

      portal_spec = spec["paths"]["/api/v1/billing/portal"]["post"]

      # Check request body
      assert portal_spec["requestBody"]["content"]["application/json"]["schema"]["$ref"] =~
               "PortalSessionRequest"

      # Check response
      assert portal_spec["responses"]["200"]["content"]["application/json"]["schema"]["$ref"] =~
               "PortalSessionResponse"
    end

    test "quota endpoint has proper event_type enum", %{conn: conn} do
      conn = get(conn, "/api/openapi")
      spec = json_response(conn, 200)

      quota_spec = spec["paths"]["/api/v1/billing/quota/{event_type}"]["get"]

      # Check parameter definition
      event_type_param =
        Enum.find(quota_spec["parameters"], fn param ->
          param["name"] == "event_type"
        end)

      assert event_type_param["in"] == "path"
      assert event_type_param["required"] == true
    end
  end
end
