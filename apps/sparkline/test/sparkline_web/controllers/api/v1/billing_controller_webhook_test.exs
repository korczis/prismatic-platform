defmodule SparklineWeb.Api.V1.BillingControllerWebhookTest do
  use SparklineWeb.ConnCase, async: false

  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.Billing.Providers.Dodo.ProductMapping
  alias Sparkline.{AuthFixtures, WorkspaceFixtures}

  @webhook_secret "test_webhook_secret"
  @webhook_endpoint "/api/v1/billing/webhooks/dodo"

  setup do
    # Configure test webhook secret
    Application.put_env(:sparkline, :dodo, webhook_secret: @webhook_secret)

    {:ok, []}
  end

  defp create_test_workspace do
    user = AuthFixtures.user_fixture()
    WorkspaceFixtures.workspace_fixture(user)
  end

  describe "process_dodo_webhook/2" do
    test "successfully processes payment.succeeded webhook with valid signature" do
      workspace = create_test_workspace()
      payment_id = "pay_#{Ecto.UUID.generate()}"
      product_id = "pdt_0NVgfw3xekACXtEBDfnWf"

      webhook_payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => payment_id,
        "product_id" => product_id,
        "customer_id" => workspace.id,
        "amount_cents" => 1000,
        "metadata" => %{
          "workspace_id" => workspace.id,
          "package_id" => "starter"
        }
      }

      raw_body = Jason.encode!(webhook_payload)
      {webhook_id, timestamp, signature} = generate_webhook_signature(raw_body)

      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", webhook_id)
        |> put_req_header("webhook-timestamp", timestamp)
        |> put_req_header("webhook-signature", signature)
        |> post(@webhook_endpoint, raw_body)

      assert json_response(conn, 200) == %{
               "status" => "success",
               "credits_added" => 6,
               "new_balance" => 6,
               "message" => "Credits successfully added to account"
             }

      # Verify credits were actually added
      {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(6))
    end

    test "rejects webhook with invalid signature" do
      workspace = create_test_workspace()

      webhook_payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => "pay_123",
        "product_id" => "pdt_0NVgfw3xekACXtEBDfnWf",
        "customer_id" => workspace.id
      }

      raw_body = Jason.encode!(webhook_payload)
      webhook_id = "msg_#{Ecto.UUID.generate()}"
      timestamp = "#{System.system_time(:second)}"
      invalid_signature = "v1=invalid_signature_12345"

      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", webhook_id)
        |> put_req_header("webhook-timestamp", timestamp)
        |> put_req_header("webhook-signature", invalid_signature)
        |> post(@webhook_endpoint, raw_body)

      response = json_response(conn, 401)
      assert response["error"]["code"] == "invalid_signature"

      assert String.starts_with?(
               response["error"]["message"],
               "Webhook signature verification failed"
             )
    end

    test "handles missing signature headers" do
      workspace = create_test_workspace()

      webhook_payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => "pay_123",
        "product_id" => "pdt_0NVgfw3xekACXtEBDfnWf",
        "customer_id" => workspace.id
      }

      raw_body = Jason.encode!(webhook_payload)

      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> post(@webhook_endpoint, raw_body)

      # Missing webhook headers returns 422 (unprocessable entity) not 401
      response = json_response(conn, 422)
      assert response["error"]["code"] == "invalid_webhook"
      assert String.contains?(response["error"]["message"], "missing_header_webhook-id")
    end

    test "handles duplicate payment (idempotency)" do
      workspace = create_test_workspace()
      payment_id = "pay_duplicate_#{Ecto.UUID.generate()}"
      product_id = "pdt_0NVgfw3xekACXtEBDfnWf"

      webhook_payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => payment_id,
        "product_id" => product_id,
        "customer_id" => workspace.id,
        "metadata" => %{
          "workspace_id" => workspace.id,
          "package_id" => "starter"
        }
      }

      raw_body = Jason.encode!(webhook_payload)
      {webhook_id, timestamp, signature} = generate_webhook_signature(raw_body)

      # First request - should succeed
      conn1 =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", webhook_id)
        |> put_req_header("webhook-timestamp", timestamp)
        |> put_req_header("webhook-signature", signature)
        |> post(@webhook_endpoint, raw_body)

      assert json_response(conn1, 200)["status"] == "success"

      # Second request with same payment_id - should be ignored
      # Generate new webhook_id and timestamp but same payload
      {webhook_id2, timestamp2, signature2} = generate_webhook_signature(raw_body)

      conn2 =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", webhook_id2)
        |> put_req_header("webhook-timestamp", timestamp2)
        |> put_req_header("webhook-signature", signature2)
        |> post(@webhook_endpoint, raw_body)

      assert json_response(conn2, 200) == %{
               "status" => "already_processed",
               "message" => "Payment already credited"
             }

      # Verify credits were only added once
      {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(6))
    end

    test "maps product_id to correct credits" do
      workspace = create_test_workspace()
      # Test starter package (6 credits)
      starter_payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => "pay_starter_#{Ecto.UUID.generate()}",
        "product_id" => "pdt_0NVgfw3xekACXtEBDfnWf",
        "customer_id" => workspace.id,
        "metadata" => %{"workspace_id" => workspace.id}
      }

      conn_starter = send_valid_webhook(starter_payload)
      assert json_response(conn_starter, 200)["credits_added"] == 6

      # Test pro package (25 credits)
      pro_payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => "pay_pro_#{Ecto.UUID.generate()}",
        "product_id" => "pdt_0NW0UkePdYk623AZeRwpZ",
        "customer_id" => workspace.id,
        "metadata" => %{"workspace_id" => workspace.id}
      }

      conn_pro = send_valid_webhook(pro_payload)
      assert json_response(conn_pro, 200)["credits_added"] == 25

      # Verify total balance
      {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      # 6 + 25
      assert Decimal.equal?(balance, Decimal.new(31))
    end

    test "handles payment.failed webhook" do
      workspace = create_test_workspace()

      webhook_payload = %{
        "event_type" => "payment.failed",
        "payment_id" => "pay_failed_123",
        "workspace_id" => workspace.id,
        "failure_reason" => "Card declined"
      }

      conn = send_valid_webhook(webhook_payload)

      assert json_response(conn, 200) == %{
               "status" => "acknowledged",
               "message" => "Payment failure recorded"
             }
    end

    test "handles payment.refunded webhook" do
      workspace = create_test_workspace()
      # First, add credits through a successful payment
      payment_id = "pay_to_refund_#{Ecto.UUID.generate()}"

      {:ok, _} =
        LedgerIntegration.credit_purchase!(workspace.id, "starter", payment_id, provider: "dodo")

      # Now process refund
      refund_payload = %{
        "event_type" => "payment.refunded",
        "payment_id" => "refund_123",
        "original_payment_id" => payment_id,
        "workspace_id" => workspace.id,
        "amount_cents" => 1000,
        "metadata" => %{"reason" => "Customer request"}
      }

      conn = send_valid_webhook(refund_payload)

      response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["credits_refunded"] == 6

      # Verify balance is back to 0
      {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(0))
    end

    test "handles unknown event types gracefully" do
      webhook_payload = %{
        "event_type" => "subscription.created",
        "payment_id" => "sub_123"
      }

      conn = send_valid_webhook(webhook_payload)

      assert json_response(conn, 200) == %{
               "status" => "acknowledged",
               "message" => "Event type not handled: subscription.created"
             }
    end

    test "rejects webhook with missing required fields" do
      webhook_payload = %{
        "event_type" => "payment.succeeded"
        # Missing payment_id
      }

      raw_body = Jason.encode!(webhook_payload)
      {webhook_id, timestamp, signature} = generate_webhook_signature(raw_body)

      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", webhook_id)
        |> put_req_header("webhook-timestamp", timestamp)
        |> put_req_header("webhook-signature", signature)
        |> post(@webhook_endpoint, raw_body)

      assert json_response(conn, 422) == %{
               "error" => %{
                 "code" => "invalid_webhook",
                 "message" => "Invalid webhook payload: missing required field: data.payment_id"
               }
             }
    end
  end

  # Helper functions

  defp generate_webhook_signature(raw_body, webhook_id \\ nil, timestamp \\ nil) do
    # Generate proper Dodo format signature
    webhook_id = webhook_id || "msg_#{Ecto.UUID.generate()}"
    timestamp = timestamp || "#{System.system_time(:second)}"

    signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
    signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

    {webhook_id, timestamp, "v1=#{signature}"}
  end

  defp send_valid_webhook(payload) do
    raw_body = Jason.encode!(payload)
    {webhook_id, timestamp, signature} = generate_webhook_signature(raw_body)

    # We need to send the raw body directly and let the plug capture it
    # Phoenix ConnTest doesn't preserve raw_body when using post/3 with a map
    build_conn()
    |> put_req_header("content-type", "application/json")
    |> put_req_header("webhook-id", webhook_id)
    |> put_req_header("webhook-timestamp", timestamp)
    |> put_req_header("webhook-signature", signature)
    |> post(@webhook_endpoint, raw_body)
  end
end
