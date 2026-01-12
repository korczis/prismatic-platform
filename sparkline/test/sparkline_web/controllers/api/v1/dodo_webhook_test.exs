defmodule SparklineWeb.Api.V1.DodoWebhookTest do
  @moduledoc """
  Tests for Dodo webhook payload validation with real Dodo schema structure.
  """
  use SparklineWeb.ConnCase
  import Mock

  describe "process_dodo_webhook - payload validation" do
    setup do
      # Create a simple workspace for testing
      workspace = %{id: "test_workspace_#{System.unique_integer()}"}
      {:ok, workspace: workspace}
    end

    test "accepts real Dodo webhook structure with type and nested data", %{conn: conn} do
      # Real Dodo webhook payload structure
      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "pay_test123",
          "product_id" => "prod_starter",
          "customer_id" => "cust_456",
          "amount_cents" => 1000,
          "metadata" => %{
            "workspace_id" => "ws_789",
            "package_id" => "starter"
          }
        },
        "webhook_id" => "whsec_test",
        "timestamp" => System.system_time(:second)
      }

      # Generate valid signature for the payload
      raw_body = Jason.encode!(payload)
      secret = Application.get_env(:sparkline, :dodo_webhook_secret, "test_secret")

      # Create valid headers using the WebhookVerification module format
      timestamp = to_string(System.system_time(:second))
      webhook_id = "msg_test123"

      # Generate signature following Dodo's format
      signature_base = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, secret, signature_base) |> Base.encode64()

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", webhook_id)
        |> put_req_header("webhook-timestamp", timestamp)
        |> put_req_header("webhook-signature", "v1,#{signature}")
        |> assign(:raw_body, raw_body)

      # Mock the provider's verify_webhook_signature to succeed for testing
      with_mock Sparkline.Billing.Providers.Dodo,
        verify_webhook_signature: fn _, _ -> :ok end,
        get_package_by_product_id: fn _ -> "starter" end do
        response =
          conn
          |> post("/api/v1/billing/webhooks/dodo", payload)
          |> json_response(200)

        assert response["status"] in ["success", "acknowledged", "already_processed"]
      end
    end

    test "rejects webhook with missing type field", %{conn: conn} do
      # Missing "type" field (event_type)
      payload = %{
        "data" => %{
          "payment_id" => "pay_test123",
          "product_id" => "prod_starter"
        }
      }

      raw_body = Jason.encode!(payload)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> assign(:raw_body, raw_body)

      # Mock signature verification to pass, so we test payload validation
      with_mock Sparkline.Billing.Providers.Dodo,
        verify_webhook_signature: fn _, _ -> :ok end do
        response =
          conn
          |> post("/api/v1/billing/webhooks/dodo", payload)
          |> json_response(422)

        assert response["error"]["code"] == "invalid_webhook"
        assert response["error"]["message"] =~ "missing required field: type"
      end
    end

    test "rejects webhook with missing nested payment_id", %{conn: conn} do
      # Has type but missing payment_id in data
      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "product_id" => "prod_starter"
          # payment_id is missing
        }
      }

      raw_body = Jason.encode!(payload)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> assign(:raw_body, raw_body)

      # Mock signature verification to pass, so we test payload validation
      with_mock Sparkline.Billing.Providers.Dodo,
        verify_webhook_signature: fn _, _ -> :ok end do
        response =
          conn
          |> post("/api/v1/billing/webhooks/dodo", payload)
          |> json_response(422)

        assert response["error"]["code"] == "invalid_webhook"
        assert response["error"]["message"] =~ "missing required field: data.payment_id"
      end
    end

    test "handles backward compatibility with flat structure", %{conn: conn} do
      # Old flat structure for backward compatibility
      payload = %{
        "event_type" => "payment.succeeded",
        "payment_id" => "pay_test123",
        "product_id" => "prod_starter",
        "workspace_id" => "ws_789"
      }

      raw_body = Jason.encode!(payload)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> assign(:raw_body, raw_body)

      # Mock signature verification and product mapping to pass
      with_mock Sparkline.Billing.Providers.Dodo,
        verify_webhook_signature: fn _, _ -> :ok end do
        with_mock Sparkline.Billing.Providers.Dodo.ProductMapping,
          get_package_by_product_id: fn _ -> "starter" end,
          get_package_details: fn _ ->
            %{product_id: "prod_starter", credits: 6, price: Decimal.new("10.00")}
          end do
          response =
            conn
            |> post("/api/v1/billing/webhooks/dodo", payload)
            |> json_response(200)

          assert response["status"] in ["success", "acknowledged", "already_processed"]
        end
      end
    end

    test "properly extracts nested data fields for payment success", %{
      conn: conn,
      workspace: workspace
    } do
      # Real Dodo structure with all nested fields
      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "pay_unique_#{System.unique_integer()}",
          # Real Dodo product ID
          "product_id" => "dodo_sparkline_starter",
          "customer_id" => workspace.id,
          "amount_cents" => 1000,
          "currency" => "usd",
          "status" => "succeeded",
          "metadata" => %{
            "workspace_id" => workspace.id,
            "package_id" => "starter",
            "user_email" => "test@example.com"
          }
        },
        "webhook_id" => "msg_#{System.unique_integer()}",
        "timestamp" => System.system_time(:second)
      }

      raw_body = Jason.encode!(payload)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> assign(:raw_body, raw_body)

      # Mock signature verification and product mapping
      with_mocks [
        {Sparkline.Billing.Providers.Dodo, [],
         [
           verify_webhook_signature: fn _, _ -> :ok end
         ]},
        {Sparkline.Billing.Providers.Dodo.ProductMapping, [],
         [
           get_package_by_product_id: fn "dodo_sparkline_starter" -> "starter" end,
           get_package_details: fn "starter" ->
             %{product_id: "dodo_sparkline_starter", credits: 6, price: Decimal.new("10.00")}
           end
         ]},
        {Sparkline.Billing.LedgerIntegration, [],
         [
           credit_purchase!: fn _, _, _, _ ->
             {:ok, %{credits_added: Decimal.new(6), new_balance: Decimal.new(6)}}
           end
         ]}
      ] do
        response =
          conn
          |> post("/api/v1/billing/webhooks/dodo", payload)
          |> json_response(200)

        # Should process successfully or indicate already processed
        assert response["status"] in ["success", "already_processed"]

        if response["status"] == "success" do
          assert response["credits_added"] > 0
          assert response["message"] =~ "Credits successfully added"
        end
      end
    end

    test "handles payment failure with nested structure", %{conn: conn} do
      payload = %{
        "type" => "payment.failed",
        "data" => %{
          "payment_id" => "pay_failed_123",
          "customer_id" => "ws_456",
          "failure_reason" => "Insufficient funds",
          "amount_cents" => 1000
        }
      }

      raw_body = Jason.encode!(payload)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> assign(:raw_body, raw_body)

      with_mock Sparkline.Billing.Providers.Dodo,
        verify_webhook_signature: fn _, _ -> :ok end do
        response =
          conn
          |> post("/api/v1/billing/webhooks/dodo", payload)
          |> json_response(200)

        assert response["status"] == "acknowledged"
        assert response["message"] == "Payment failure recorded"
      end
    end

    test "handles refund with nested structure", %{conn: conn} do
      payload = %{
        "type" => "payment.refunded",
        "data" => %{
          "payment_id" => "ref_123",
          "original_payment_id" => "pay_original_123",
          "customer_id" => "ws_456",
          "refund_amount_cents" => 500,
          "metadata" => %{
            "reason" => "Customer request"
          }
        }
      }

      raw_body = Jason.encode!(payload)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> assign(:raw_body, raw_body)

      with_mock Sparkline.Billing.Providers.Dodo,
        verify_webhook_signature: fn _, _ -> :ok end do
        response =
          conn
          |> post("/api/v1/billing/webhooks/dodo", payload)
          |> json_response(200)

        # Should acknowledge even if can't find original payment
        assert response["status"] in ["success", "acknowledged"]
      end
    end

    test "handles unknown event types gracefully", %{conn: conn} do
      payload = %{
        # Unknown event type
        "type" => "customer.created",
        "data" => %{
          "payment_id" => "cust_123",
          "email" => "test@example.com"
        }
      }

      raw_body = Jason.encode!(payload)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> assign(:raw_body, raw_body)

      with_mock Sparkline.Billing.Providers.Dodo,
        verify_webhook_signature: fn _, _ -> :ok end do
        response =
          conn
          |> post("/api/v1/billing/webhooks/dodo", payload)
          |> json_response(200)

        assert response["status"] == "acknowledged"
        assert response["message"] =~ "Event type not handled"
      end
    end
  end

  describe "webhook signature validation" do
    test "rejects webhook with invalid signature", %{conn: conn} do
      payload = %{
        "type" => "payment.succeeded",
        "data" => %{"payment_id" => "pay_123"}
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-signature", "v1,invalid_signature")
        |> assign(:raw_body, Jason.encode!(payload))

      response =
        conn
        |> post("/api/v1/billing/webhooks/dodo", payload)
        |> json_response(401)

      assert response["error"]["code"] == "invalid_signature"
    end

    test "accepts webhook with valid signature", %{conn: conn} do
      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "pay_123",
          "product_id" => "prod_starter",
          "customer_id" => "ws_789"
        }
      }

      raw_body = Jason.encode!(payload)

      # Generate valid signature
      secret = Application.get_env(:sparkline, :dodo_webhook_secret, "test_secret")
      timestamp = to_string(System.system_time(:second))
      webhook_id = "msg_test"

      signature_base = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, secret, signature_base) |> Base.encode64()

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("webhook-id", webhook_id)
        |> put_req_header("webhook-timestamp", timestamp)
        |> put_req_header("webhook-signature", "v1,#{signature}")
        |> assign(:raw_body, raw_body)

      # Mock product mapping
      with_mocks [
        {Sparkline.Billing.Providers.Dodo.ProductMapping, [],
         [
           get_package_by_product_id: fn _ -> "starter" end,
           get_package_details: fn _ ->
             %{product_id: "prod_starter", credits: 6, price: Decimal.new("10.00")}
           end
         ]},
        {Sparkline.Billing.LedgerIntegration, [],
         [
           credit_purchase!: fn _, _, _, _ ->
             {:ok, %{credits_added: Decimal.new(6), new_balance: Decimal.new(6)}}
           end
         ]}
      ] do
        # The actual endpoint call - should not return 401 for valid signature
        response_code =
          conn
          |> post("/api/v1/billing/webhooks/dodo", payload)
          |> Map.get(:status)

        # Should NOT be 401 (unauthorized) if signature is valid
        assert response_code != 401
      end
    end
  end
end
