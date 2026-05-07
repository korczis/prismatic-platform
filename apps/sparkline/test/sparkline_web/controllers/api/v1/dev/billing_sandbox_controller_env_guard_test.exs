defmodule SparklineWeb.Api.V1.Dev.BillingSandboxControllerEnvGuardTest do
  @moduledoc """
  Tests that DEV billing sandbox endpoints are properly protected by environment guards.

  This ensures that these endpoints:
  - Work correctly in development (when dev_routes is enabled)
  - Return 404 in production (when dev_routes is disabled)
  """
  use SparklineWeb.ConnCase

  describe "DEV environment protection" do
    test "test_cards endpoint availability depends on dev_routes", %{conn: conn} do
      response =
        conn
        |> get("/api/v1/dev/billing/test_cards")
        |> json_response(:ok)

      # In test environment with dev_routes enabled, this should return test cards
      assert Map.has_key?(response, "cards")
      assert is_list(response["cards"])
      assert not Enum.empty?(response["cards"])

      # Verify it contains expected test card data
      first_card = hd(response["cards"])
      assert Map.has_key?(first_card, "number")
      assert Map.has_key?(first_card, "brand")
      assert Map.has_key?(first_card, "description")
    end

    test "simulate_payment endpoint is available in dev", %{conn: conn} do
      # This should work in dev/test environment
      response =
        conn
        |> post("/api/v1/dev/billing/simulate_payment", %{
          "session_id" => "cs_test_123",
          "payment_status" => "succeeded"
        })
        |> json_response(:ok)

      assert response["message"] == "Payment simulation successful"
      assert Map.has_key?(response, "subscription")
    end

    test "generate_invoice endpoint is available in dev", %{conn: conn} do
      response =
        conn
        |> post("/api/v1/dev/billing/generate_invoice", %{
          "amount" => 9900,
          "plan" => "professional"
        })
        |> json_response(:ok)

      assert Map.has_key?(response, "id")
      assert Map.has_key?(response, "number")
      assert response["amount_due"] == 9900
    end

    test "simulate_usage endpoint is available in dev", %{conn: conn} do
      response =
        conn
        |> post("/api/v1/dev/billing/simulate_usage", %{
          "event_type" => "analysis",
          "quantity" => 25
        })
        |> json_response(:ok)

      assert response["message"] == "Usage simulated successfully"
      assert response["usage"]["event_type"] == "analysis"
      assert response["usage"]["quantity"] == 25
    end

    test "reset_subscription endpoint is available in dev", %{conn: conn} do
      response =
        conn
        |> post("/api/v1/dev/billing/reset_subscription", %{})
        |> json_response(:ok)

      assert response["message"] == "Subscription reset to free plan"
      assert response["subscription"]["plan_id"] == "free"
    end
  end

  describe "compile-time verification" do
    test "BillingSandboxController uses compile-time guards" do
      # Read the source file to verify compile-time guards are in place
      source_path =
        Path.join([
          File.cwd!(),
          "lib",
          "sparkline_web",
          "controllers",
          "api",
          "v1",
          "dev",
          "billing_sandbox_controller.ex"
        ])

      assert File.exists?(source_path)

      content = File.read!(source_path)

      # Verify the compile-time guard is present
      assert content =~ "if Application.compile_env(:sparkline, :dev_routes)"

      # Verify the else clause for production is present
      assert content =~ ~r/else\s+#\s+Production build/

      # Verify all endpoints have production 404 handlers
      assert content =~ "def test_cards(conn, _params) do"
      assert content =~ "def simulate_payment(conn, _params) do"
      assert content =~ "def generate_invoice(conn, _params) do"
      assert content =~ "def simulate_usage(conn, _params) do"
      assert content =~ "def reset_subscription(conn, _params) do"

      # Count occurrences - should have 2 of each (one in if block, one in else block)
      test_cards_count = length(Regex.scan(~r/def test_cards/, content))
      assert test_cards_count == 2, "Expected 2 test_cards definitions, got #{test_cards_count}"
    end

    test "DevController pattern is followed" do
      # Compare with DevController to ensure pattern consistency
      dev_controller_path =
        Path.join([
          File.cwd!(),
          "lib",
          "sparkline_web",
          "controllers",
          "api",
          "v1",
          "dev_controller.ex"
        ])

      billing_controller_path =
        Path.join([
          File.cwd!(),
          "lib",
          "sparkline_web",
          "controllers",
          "api",
          "v1",
          "dev",
          "billing_sandbox_controller.ex"
        ])

      dev_content = File.read!(dev_controller_path)
      billing_content = File.read!(billing_controller_path)

      # Both should use the same compile-time guard pattern
      assert dev_content =~ "if Application.compile_env(:sparkline, :dev_routes)"
      assert billing_content =~ "if Application.compile_env(:sparkline, :dev_routes)"

      # Both should have else clauses for production
      assert dev_content =~ ~r/else\s+#\s+Production/
      assert billing_content =~ ~r/else\s+#\s+Production/

      # Both should return 404 with "not_found" error code in production
      assert dev_content =~ ~r/put_status\(:not_found\)/
      assert billing_content =~ ~r/put_status\(:not_found\)/
      assert dev_content =~ ~r/error.*not_found/
      assert billing_content =~ ~r/error.*not_found/
    end
  end
end
