defmodule SparklineWeb.Api.V1.BillingPaymentIntentTest do
  @moduledoc """
  Integration tests for payment intent-based billing flow.
  Validates deterministic workspace crediting and idempotency.
  """

  use SparklineWeb.ConnCase
  import SparklineWeb.BillingTestHelpers
  import SparklineWeb.AuthTestHelpers
  alias Sparkline.Billing.PaymentIntent
  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.Billing.Providers.Dodo.ProductMapping

  describe "end-to-end payment flow with idempotency" do
    setup do
      workspace = create_test_workspace()
      user = create_test_user(workspace)
      token = generate_jwt_token(user, workspace)

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("content-type", "application/json")

      {:ok, %{conn: conn, workspace: workspace, user: user}}
    end

    test "checkout session creates intent without payment_id initially", %{
      conn: conn,
      workspace: workspace
    } do
      # This test verifies the fix for the MatchError when payment_id is nil
      # Previously failed with: no match of right hand side value: %PaymentIntent{...}

      checkout_params = %{"package_id" => "starter"}

      # Mock Dodo response with nil payment_id (common scenario)
      mock_dodo_response = %{
        "id" => "sess_test_#{System.unique_integer([:positive])}",
        "checkout_url" => "https://checkout.dodopayments.com/session/test",
        "payment_id" => nil  # CRITICAL: This was causing MatchError
      }

      expect_dodo_create_checkout(mock_dodo_response)

      # Should return 200 (not 500 with MatchError)
      response = post(conn, "/api/v1/billing/checkout", checkout_params)
      assert response.status == 200

      body = Jason.decode!(response.resp_body)
      assert body["checkout_url"] == mock_dodo_response["checkout_url"]

      # Verify intent was created with nil payment_id
      intent = PaymentIntent.get_pending_by_workspace(workspace.id)
      assert intent != nil
      assert intent.checkout_session_id == mock_dodo_response["id"]
      assert intent.payment_id == nil  # Initially nil is valid
      assert intent.status == "pending"
      assert intent.credits == 6
    end

    test "complete payment flow: checkout -> webhook -> credit -> retry", %{
      conn: conn,
      workspace: workspace
    } do
      # 1. Create checkout -> Intent persisted
      checkout_params = %{"package_id" => "starter"}

      # Mock Dodo API response
      mock_dodo_response = %{
        "id" => "dodo_session_#{System.unique_integer([:positive])}",
        "checkout_url" => "https://checkout.dodopayments.com/session/test_123",
        "payment_id" => nil  # Not available yet
      }

      # Mock the Dodo provider call
      expect_dodo_create_checkout(mock_dodo_response)

      response = post(conn, "/api/v1/billing/checkout", checkout_params)
      assert response.status == 200

      response_body = Jason.decode!(response.resp_body)
      assert response_body["checkout_url"] == mock_dodo_response["checkout_url"]
      assert response_body["package_id"] == "starter"
      assert response_body["credits"] == 6  # Starter package

      # Verify intent was created and is pending
      intent = PaymentIntent.get_pending_by_workspace(workspace.id)
      assert intent != nil
      assert intent.status == "pending"
      assert intent.workspace_id == workspace.id
      assert intent.credits == 6
      assert intent.checkout_session_id == mock_dodo_response["id"]

      # 2. Simulate webhook -> Credits added
      payment_id = "dodo_payment_#{System.unique_integer([:positive])}"

      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => payment_id,
          "checkout_session_id" => mock_dodo_response["id"],
          "product_cart" => [
            %{"product_id" => "p_starter_v1", "quantity" => 1}
          ],
          "amount_cents" => 1000,
          "currency" => "usd"
        }
      }

      # Sign the webhook (mock signature validation)
      webhook_conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> mock_webhook_signature()

      # Initial balance should be 0
      initial_balance = LedgerIntegration.get_balance(workspace.id)
      assert initial_balance == Decimal.new(0)

      # Process webhook
      webhook_response = post(webhook_conn, "/api/v1/billing/webhooks/dodo", webhook_payload)
      assert webhook_response.status == 200

      webhook_body = Jason.decode!(webhook_response.resp_body)
      assert webhook_body["status"] == "credited"
      assert webhook_body["credits_added"] == 6

      # Verify intent marked as credited
      updated_intent = PaymentIntent.reload(intent)
      assert updated_intent.status == "credited"
      assert updated_intent.payment_id == payment_id

      # Verify credits were added to workspace
      new_balance = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.eq?(new_balance, Decimal.new(6))

      # 3. Retry webhook -> Idempotent, no double credit
      retry_response = post(webhook_conn, "/api/v1/billing/webhooks/dodo", webhook_payload)
      assert retry_response.status == 200

      retry_body = Jason.decode!(retry_response.resp_body)
      assert retry_body["status"] == "already_credited"

      # Verify balance unchanged (no double credit)
      final_balance = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.eq?(final_balance, Decimal.new(6))  # Still 6, not 12

      # Verify intent still in credited state
      final_intent = PaymentIntent.reload(intent)
      assert final_intent.status == "credited"
    end

    test "webhook without prior checkout fails gracefully", %{workspace: workspace} do
      # Simulate webhook for payment that has no intent
      unknown_payment_id = "dodo_payment_unknown_#{System.unique_integer([:positive])}"

      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => unknown_payment_id,
          "product_cart" => [
            %{"product_id" => "p_starter_v1", "quantity" => 1}
          ]
        }
      }

      webhook_conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> mock_webhook_signature()

      response = post(webhook_conn, "/api/v1/billing/webhooks/dodo", webhook_payload)
      assert response.status == 422

      response_body = Jason.decode!(response.resp_body)
      assert response_body["error"] == "payment_intent_not_found"
      assert response_body["reason_code"] == "INTENT_NOT_FOUND"

      # Verify no credits were added
      balance = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.eq?(balance, Decimal.new(0))
    end

    test "product mismatch between checkout and webhook is rejected", %{
      conn: conn,
      workspace: workspace
    } do
      # Create checkout for starter package
      checkout_params = %{"package_id" => "starter"}

      mock_dodo_response = %{
        "id" => "dodo_session_#{System.unique_integer([:positive])}",
        "checkout_url" => "https://checkout.dodopayments.com/session/test_456"
      }

      expect_dodo_create_checkout(mock_dodo_response)

      post(conn, "/api/v1/billing/checkout", checkout_params)

      intent = PaymentIntent.get_pending_by_workspace(workspace.id)
      assert intent.product_id == "p_starter_v1"

      # Send webhook with DIFFERENT product
      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "dodo_payment_#{System.unique_integer([:positive])}",
          "checkout_session_id" => mock_dodo_response["id"],
          "product_cart" => [
            %{"product_id" => "p_pro_v1", "quantity" => 1}  # Wrong product!
          ]
        }
      }

      webhook_conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> mock_webhook_signature()

      response = post(webhook_conn, "/api/v1/billing/webhooks/dodo", webhook_payload)
      assert response.status == 422

      response_body = Jason.decode!(response.resp_body)
      assert response_body["error"] == "product_mismatch"
      assert response_body["reason_code"] == "PRODUCT_MISMATCH"

      # Verify no credits were added
      balance = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.eq?(balance, Decimal.new(0))

      # Intent should still be pending
      updated_intent = PaymentIntent.reload(intent)
      assert updated_intent.status == "pending"
    end

    test "payment failure webhook marks intent as failed", %{
      conn: conn,
      workspace: workspace
    } do
      # Create checkout
      checkout_params = %{"package_id" => "pro"}

      mock_dodo_response = %{
        "id" => "dodo_session_#{System.unique_integer([:positive])}",
        "checkout_url" => "https://checkout.dodopayments.com/session/test_789"
      }

      expect_dodo_create_checkout(mock_dodo_response)

      post(conn, "/api/v1/billing/checkout", checkout_params)

      intent = PaymentIntent.get_pending_by_workspace(workspace.id)

      # Send payment failure webhook
      webhook_payload = %{
        "type" => "payment.failed",
        "data" => %{
          "payment_id" => "dodo_payment_#{System.unique_integer([:positive])}",
          "checkout_session_id" => mock_dodo_response["id"],
          "failure_reason" => "Card declined"
        }
      }

      webhook_conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> mock_webhook_signature()

      response = post(webhook_conn, "/api/v1/billing/webhooks/dodo", webhook_payload)
      assert response.status == 200

      # Intent should be marked as failed
      updated_intent = PaymentIntent.reload(intent)
      assert updated_intent.status == "failed"
      assert updated_intent.metadata["failure_reason"] == "Card declined"

      # No credits should be added
      balance = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.eq?(balance, Decimal.new(0))
    end

    test "invalid webhook signature is rejected", %{workspace: _workspace} do
      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "dodo_payment_#{System.unique_integer([:positive])}"
        }
      }

      # Send without proper signature
      webhook_conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-dodo-signature", "invalid_signature")

      response = post(webhook_conn, "/api/v1/billing/webhooks/dodo", webhook_payload)
      assert response.status == 401

      response_body = Jason.decode!(response.resp_body)
      assert response_body["error"]["code"] == "invalid_signature"
    end
  end

  # Test helpers
  defp create_test_workspace do
    {:ok, workspace} = Sparkline.Workspace.create_workspace(%{
      name: "Test Workspace #{System.unique_integer([:positive])}",
      slug: "test-ws-#{System.unique_integer([:positive])}"
    })
    workspace
  end

  defp create_test_user(workspace) do
    {:ok, user} = Sparkline.Accounts.create_user(%{
      email: "test-#{System.unique_integer([:positive])}@example.com",
      password: "Test123!@#",
      workspace_id: workspace.id
    })
    user
  end

  defp generate_jwt_token(user, workspace) do
    # Mock JWT generation for tests
    "test_jwt_token_#{user.id}_#{workspace.id}"
  end

  defp expect_dodo_create_checkout(response) do
    # In a real test, you'd use Mox or similar to mock the Dodo API call
    # For now, we'll use a test-specific implementation
    Process.put(:mock_dodo_response, response)
  end

  defp mock_webhook_signature(conn) do
    # Mock valid webhook signature headers
    conn
    |> put_req_header("webhook-id", "test_webhook_id")
    |> put_req_header("webhook-timestamp", to_string(System.system_time(:second)))
    |> put_req_header("webhook-signature", "v1=mock_valid_signature")
  end
end