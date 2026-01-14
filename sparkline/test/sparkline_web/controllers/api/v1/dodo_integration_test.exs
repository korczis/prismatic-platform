defmodule SparklineWeb.Api.V1.DodoIntegrationTest do
  @moduledoc """
  Integration test validating the core user requirements for Dodo Payments.

  This test verifies the exact flow requested:
  POST checkout (package_id) → open Dodo checkout → test payment → webhook received → credits added → analyze consumes credits
  """

  use SparklineWeb.ConnCase, async: false
  import SparklineWeb.SparklineApiTestHelpers

  alias Sparkline.Billing.Providers.Dodo.ProductMapping
  alias Sparkline.Billing.LedgerIntegration

  @endpoint_path "/api/sparkline/v1/analyze"

  setup %{conn: conn} do
    # Set up authenticated connection with API key and credits
    conn = setup_authenticated_conn(conn, credits: 100)
    {:ok, conn: conn}
  end

  describe "Dodo Payments Integration - Core User Requirements" do
    test "verifies user requirement: mapping from package_id to Dodo product_id", %{conn: conn} do
      # USER REQUIREMENT 1: Clear mapping in backend config
      # "starter" → "pdt_0NVgfw3xekACXtEBDfnWf"
      assert "pdt_0NVgfw3xekACXtEBDfnWf" = ProductMapping.get_product_id("starter")
      assert 6 = ProductMapping.get_credits("starter")

      # "pro" → "pdt_0NW0UkePdYk623AZeRwpZ"
      assert "pdt_0NW0UkePdYk623AZeRwpZ" = ProductMapping.get_product_id("pro")
      assert 25 = ProductMapping.get_credits("pro")
    end

    test "verifies user requirement: checkout creation with package_id returns valid URLs", %{conn: conn} do
      # USER REQUIREMENT 2: API accepts package_id, resolves product_id, returns valid checkout URL

      # Test starter package
      starter_params = %{"package_id" => "starter"}
      conn = conn
             |> put_req_header("content-type", "application/json")
             |> post("/api/v1/credits/purchase", Jason.encode!(starter_params))

      response = json_response(conn, 200)

      # Should return correct product_id
      assert response["product_id"] == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert response["package_id"] == "starter"
      assert response["credits"] == 6

      # Should return valid checkout URL (NOT checkout.dodo.com)
      checkout_url = response["checkout_url"]
      refute String.contains?(checkout_url, "checkout.dodo.com")
      assert String.contains?(checkout_url, "test.checkout.dodopayments.com")
      assert String.contains?(checkout_url, "/buy/pdt_0NVgfw3xekACXtEBDfnWf")
      assert String.contains?(checkout_url, "session=sess_")

      # Test pro package
      pro_params = %{"package_id" => "pro"}
      conn = build_conn()
             |> setup_authenticated_conn(credits: 100)
             |> put_req_header("content-type", "application/json")
             |> post("/api/v1/credits/purchase", Jason.encode!(pro_params))

      response = json_response(conn, 200)

      assert response["product_id"] == "pdt_0NW0UkePdYk623AZeRwpZ"
      assert response["package_id"] == "pro"
      assert response["credits"] == 25

      checkout_url = response["checkout_url"]
      refute String.contains?(checkout_url, "checkout.dodo.com")
      assert String.contains?(checkout_url, "test.checkout.dodopayments.com")
      assert String.contains?(checkout_url, "/buy/pdt_0NW0UkePdYk623AZeRwpZ")
      assert String.contains?(checkout_url, "session=sess_")
    end

    test "verifies user requirement: webhook maps product_id back to package_id and credits correctly" do
      # USER REQUIREMENT 3: Webhook handler maps product_id → package_id → credits

      # Create test workspace
      user = Sparkline.AuthFixtures.user_fixture()
      workspace = Sparkline.WorkspaceFixtures.workspace_fixture(user)

      # Get initial balance
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      # Configure webhook secret for test
      Application.put_env(:sparkline, :dodo, webhook_secret: "test_secret")

      # Test starter package webhook processing
      starter_webhook_payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => "pay_test_#{Ecto.UUID.generate()}",
        "product_id" => "pdt_0NVgfw3xekACXtEBDfnWf",  # Starter product_id
        "customer_id" => workspace.id,
        "amount_cents" => 1000,
        "metadata" => %{
          "workspace_id" => workspace.id
        }
      }

      # Generate valid signature per Dodo spec: {webhook_id}.{webhook_timestamp}.{raw_body}
      raw_body = Jason.encode!(starter_webhook_payload)
      webhook_id = "msg_#{Ecto.UUID.generate()}"
      webhook_timestamp = "#{System.system_time(:second)}"
      signed_payload = "#{webhook_id}.#{webhook_timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, "test_secret", signed_payload) |> Base.encode64()

      # Process webhook with proper Dodo headers
      conn = build_conn()
             |> put_req_header("content-type", "application/json")
             |> put_req_header("webhook-id", webhook_id)
             |> put_req_header("webhook-timestamp", webhook_timestamp)
             |> put_req_header("webhook-signature", "v1=#{signature}")
             |> post("/api/v1/billing/webhooks/dodo", raw_body)

      assert json_response(conn, 200)

      # Verify credits were added correctly
      {:ok, new_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(new_balance, Decimal.add(initial_balance, 6))

      # Test pro package webhook processing
      pro_webhook_payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => "pay_test_pro_#{Ecto.UUID.generate()}",
        "product_id" => "pdt_0NW0UkePdYk623AZeRwpZ",  # Pro product_id
        "customer_id" => workspace.id,
        "amount_cents" => 3000,
        "metadata" => %{
          "workspace_id" => workspace.id
        }
      }

      raw_body = Jason.encode!(pro_webhook_payload)
      webhook_id = "msg_#{Ecto.UUID.generate()}"
      webhook_timestamp = "#{System.system_time(:second)}"
      signed_payload = "#{webhook_id}.#{webhook_timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, "test_secret", signed_payload) |> Base.encode64()

      conn = build_conn()
             |> put_req_header("content-type", "application/json")
             |> put_req_header("webhook-id", webhook_id)
             |> put_req_header("webhook-timestamp", webhook_timestamp)
             |> put_req_header("webhook-signature", "v1=#{signature}")
             |> post("/api/v1/billing/webhooks/dodo", raw_body)

      assert json_response(conn, 200)

      # Verify pro package credits were added (should be initial + 6 + 25)
      {:ok, final_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(final_balance, Decimal.add(initial_balance, 31))
    end

    test "verifies user requirement: webhook uses idempotency and keeps signature verification" do
      # USER REQUIREMENT 3: Uses idempotency (do not double-credit on retries)
      # and keeps signature verification unchanged

      user = Sparkline.AuthFixtures.user_fixture()
      workspace = Sparkline.WorkspaceFixtures.workspace_fixture(user)
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)

      Application.put_env(:sparkline, :dodo, webhook_secret: "test_secret")

      payment_id = "pay_idempotency_test_#{Ecto.UUID.generate()}"

      webhook_payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => payment_id,
        "product_id" => "pdt_0NVgfw3xekACXtEBDfnWf",
        "customer_id" => workspace.id,
        "amount_cents" => 1000,
        "metadata" => %{
          "workspace_id" => workspace.id
        }
      }

      # Generate valid signature per Dodo spec
      raw_body = Jason.encode!(webhook_payload)
      webhook_id = "msg_#{Ecto.UUID.generate()}"
      webhook_timestamp = "#{System.system_time(:second)}"
      signed_payload = "#{webhook_id}.#{webhook_timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, "test_secret", signed_payload) |> Base.encode64()

      # First webhook call - should add credits
      conn = build_conn()
             |> put_req_header("content-type", "application/json")
             |> put_req_header("webhook-id", webhook_id)
             |> put_req_header("webhook-timestamp", webhook_timestamp)
             |> put_req_header("webhook-signature", "v1=#{signature}")
             |> post("/api/v1/billing/webhooks/dodo", raw_body)

      assert json_response(conn, 200)

      {:ok, balance_after_first} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance_after_first, Decimal.add(initial_balance, 6))

      # Second webhook call with same payment_id - should not double-credit
      # Generate new webhook_id and timestamp but same payload with same payment_id
      webhook_id2 = "msg_#{Ecto.UUID.generate()}"
      webhook_timestamp2 = "#{System.system_time(:second)}"
      signed_payload2 = "#{webhook_id2}.#{webhook_timestamp2}.#{raw_body}"
      signature2 = :crypto.mac(:hmac, :sha256, "test_secret", signed_payload2) |> Base.encode64()

      conn = build_conn()
             |> put_req_header("content-type", "application/json")
             |> put_req_header("webhook-id", webhook_id2)
             |> put_req_header("webhook-timestamp", webhook_timestamp2)
             |> put_req_header("webhook-signature", "v1=#{signature2}")
             |> post("/api/v1/billing/webhooks/dodo", raw_body)

      assert json_response(conn, 200)

      # Balance should remain the same (idempotency)
      {:ok, balance_after_second} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance_after_second, balance_after_first)

      # Test that signature verification is still enforced
      conn = build_conn()
             |> put_req_header("content-type", "application/json")
             |> put_req_header("webhook-id", "msg_invalid")
             |> put_req_header("webhook-timestamp", "#{System.system_time(:second)}")
             |> put_req_header("webhook-signature", "v1=invalid_signature")
             |> post("/api/v1/billing/webhooks/dodo", raw_body)

      assert json_response(conn, 401)
    end

    test "verifies user requirement: analyze endpoint consumes credits after payment flow" do
      # USER REQUIREMENT 4: Complete flow test
      # POST checkout → payment → webhook → credits added → analyze consumes credits

      user = Sparkline.AuthFixtures.user_fixture()
      workspace = Sparkline.WorkspaceFixtures.workspace_fixture(user)

      # Setup authenticated API connection
      api_key = Sparkline.AuthFixtures.api_key_fixture(workspace)  # Start with 0 credits by default

      conn_with_auth = build_conn()
                      |> put_req_header("authorization", "Bearer #{api_key.key}")
                      |> put_req_header("content-type", "application/json")

      # Verify initial state - no credits
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(initial_balance, 0)

      # Step 1: Create checkout for starter package
      checkout_params = %{"package_id" => "starter"}
      conn = post(conn_with_auth, "/api/v1/credits/purchase", Jason.encode!(checkout_params))
      response = json_response(conn, 200)

      assert response["product_id"] == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert response["credits"] == 6

      # Step 2: Simulate successful payment webhook
      Application.put_env(:sparkline, :dodo, webhook_secret: "flow_test_secret")

      webhook_payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => "pay_flow_test_#{Ecto.UUID.generate()}",
        "product_id" => "pdt_0NVgfw3xekACXtEBDfnWf",
        "customer_id" => workspace.id,
        "amount_cents" => 1000,
        "metadata" => %{
          "workspace_id" => workspace.id
        }
      }

      # Generate valid signature per Dodo spec
      raw_body = Jason.encode!(webhook_payload)
      webhook_id = "msg_#{Ecto.UUID.generate()}"
      webhook_timestamp = "#{System.system_time(:second)}"
      signed_payload = "#{webhook_id}.#{webhook_timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, "flow_test_secret", signed_payload) |> Base.encode64()

      conn = build_conn()
             |> put_req_header("content-type", "application/json")
             |> put_req_header("webhook-id", webhook_id)
             |> put_req_header("webhook-timestamp", webhook_timestamp)
             |> put_req_header("webhook-signature", "v1=#{signature}")
             |> post("/api/v1/billing/webhooks/dodo", raw_body)

      assert json_response(conn, 200)

      # Step 3: Verify credits were added
      {:ok, balance_after_payment} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance_after_payment, 6)

      # Step 4: Use analyze endpoint to consume credits
      analysis_params = %{
        "content" => "Test content for analysis after Dodo payment",
        "platform" => "x"
      }

      conn = post(conn_with_auth, @endpoint_path, Jason.encode!(analysis_params))
      response = json_response(conn, 200)

      # Verify analysis worked
      assert Map.has_key?(response, "analysis")
      assert Map.has_key?(response, "interpretation")
      assert Map.has_key?(response, "platform_intelligence")

      # Step 5: Verify credits were consumed
      {:ok, final_balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(final_balance, 5)  # 6 - 1 for analysis
    end
  end
end