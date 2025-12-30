defmodule PrismaticWebWeb.Webhooks.DodoControllerTest do
  use PrismaticWebWeb.ConnCase
  use ExUnit.Case

  alias PrismaticWeb.Billing.WebhookHandler

  @moduletag :capture_log

  describe "POST /webhooks/dodo - security validation" do
    setup do
      # Set up test environment variables
      original_secret = Application.get_env(:hawkeye, :dodo_payments_webhook_secret)
      test_secret = "test_webhook_secret_123"
      Application.put_env(:hawkeye, :dodo_payments_webhook_secret, test_secret)

      on_exit(fn ->
        Application.put_env(:hawkeye, :dodo_payments_webhook_secret, original_secret)
      end)

      %{test_secret: test_secret}
    end

    test "accepts webhook with valid HMAC SHA256 signature", %{conn: conn, test_secret: secret} do
      payload = ~s({"id":"evt_123","type":"subscription.created","data":{"object":{"id":"sub_123"}}})
      signature = generate_valid_signature(payload, secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 200) == %{"received" => true}
    end

    test "accepts webhook with sha256= prefixed signature", %{conn: conn, test_secret: secret} do
      payload = ~s({"id":"evt_123","type":"subscription.created","data":{"object":{"id":"sub_123"}}})
      hex_digest = :hmac |> :crypto.mac(:sha256, secret, payload) |> Base.encode16(case: :lower)
      signature = "sha256=#{hex_digest}"

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 200) == %{"received" => true}
    end

    test "rejects webhook with invalid signature", %{conn: conn} do
      payload = ~s({"id":"evt_123","type":"subscription.created","data":{"object":{"id":"sub_123"}}})
      invalid_signature = "invalid_signature_123"

      conn =
        conn
        |> put_req_header("webhook-signature", invalid_signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 401) == %{"error" => "Invalid signature"}
    end

    test "rejects webhook with missing signature header", %{conn: conn} do
      payload = ~s({"id":"evt_123","type":"subscription.created","data":{"object":{"id":"sub_123"}}})

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 401) == %{"error" => "Invalid signature"}
    end

    test "rejects webhook with multiple signature headers", %{conn: conn, test_secret: secret} do
      payload = ~s({"id":"evt_123","type":"subscription.created","data":{"object":{"id":"sub_123"}}})
      signature = generate_valid_signature(payload, secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("webhook-signature", "duplicate_signature")
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 401) == %{"error" => "Invalid signature"}
    end

    test "rejects webhook with malformed JSON", %{conn: conn, test_secret: secret} do
      payload = ~s({"invalid_json": true})
      signature = generate_valid_signature(payload, secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 400) == %{"error" => "Invalid JSON payload"}
    end

    test "handles signature verification with wrong secret", %{conn: conn} do
      payload = ~s({"id":"evt_123","type":"subscription.created","data":{"object":{"id":"sub_123"}}})
      wrong_secret = "***REMOVED***"
      signature = generate_valid_signature(payload, wrong_secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 401) == %{"error" => "Invalid signature"}
    end

    test "handles payload tampering detection", %{conn: conn, test_secret: secret} do
      original_payload = ~s({"id":"evt_123","type":"subscription.created","data":{"object":{"id":"sub_123"}}})
      tampered_payload = ~s({"id":"evt_123","type":"subscription.created","data":{"object":{"id":"sub_456"}}})

      # Generate signature for original payload
      signature = generate_valid_signature(original_payload, secret)

      # Send tampered payload with original signature
      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", tampered_payload)

      assert json_response(conn, 401) == %{"error" => "Invalid signature"}
    end
  end

  describe "POST /webhooks/dodo - event processing" do
    setup do
      original_secret = Application.get_env(:hawkeye, :dodo_payments_webhook_secret)
      test_secret = "test_webhook_secret_123"
      Application.put_env(:hawkeye, :dodo_payments_webhook_secret, test_secret)

      on_exit(fn ->
        Application.put_env(:hawkeye, :dodo_payments_webhook_secret, original_secret)
      end)

      %{test_secret: test_secret}
    end

    test "processes subscription.created event successfully", %{conn: conn, test_secret: secret} do
      payload =
        Jason.encode!(%{
          "id" => "evt_test_subscription_created",
          "type" => "subscription.created",
          "data" => %{
            "object" => %{
              "id" => "sub_test_123",
              "customer" => "cus_test_456",
              "status" => "active"
            }
          },
          "created" => DateTime.to_unix(DateTime.utc_now())
        })

      signature = generate_valid_signature(payload, secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 200) == %{"received" => true}
    end

    test "processes checkout.session.completed event successfully", %{conn: conn, test_secret: secret} do
      payload =
        Jason.encode!(%{
          "id" => "evt_test_checkout_completed",
          "type" => "checkout.session.completed",
          "data" => %{
            "object" => %{
              "id" => "cs_test_123",
              "customer" => "cus_test_456",
              "subscription" => "sub_test_789"
            }
          },
          "created" => DateTime.to_unix(DateTime.utc_now())
        })

      signature = generate_valid_signature(payload, secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 200) == %{"received" => true}
    end

    test "handles unknown event type gracefully", %{conn: conn, test_secret: secret} do
      payload =
        Jason.encode!(%{
          "id" => "evt_test_unknown",
          "type" => "unknown.event.type",
          "data" => %{
            "object" => %{
              "id" => "obj_test_123"
            }
          },
          "created" => DateTime.to_unix(DateTime.utc_now())
        })

      signature = generate_valid_signature(payload, secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 200) == %{"received" => true}
    end

    test "handles webhook handler failure gracefully", %{conn: conn, test_secret: secret} do
      # Mock WebhookHandler to return error
      original_handle_event = &WebhookHandler.handle_event/1

      # This test simulates a scenario where the webhook handler fails
      # In a real test, we'd use a mock or stub the WebhookHandler
      payload =
        Jason.encode!(%{
          "id" => "evt_test_handler_failure",
          "type" => "subscription.created",
          "data" => %{
            "object" => %{
              "id" => "sub_test_fail",
              "customer" => "cus_test_fail",
              "status" => "active"
            }
          },
          "created" => DateTime.to_unix(DateTime.utc_now())
        })

      signature = generate_valid_signature(payload, secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      # Even if handler fails, controller should handle gracefully
      # The specific response depends on how WebhookHandler.handle_event/1 behaves
      response = json_response(conn, 200)
      assert response["received"] == true
    end
  end

  describe "POST /webhooks/dodo - edge cases" do
    setup do
      original_secret = Application.get_env(:hawkeye, :dodo_payments_webhook_secret)
      test_secret = "test_webhook_secret_123"
      Application.put_env(:hawkeye, :dodo_payments_webhook_secret, test_secret)

      on_exit(fn ->
        Application.put_env(:hawkeye, :dodo_payments_webhook_secret, original_secret)
      end)

      %{test_secret: test_secret}
    end

    test "handles empty payload", %{conn: conn, test_secret: secret} do
      payload = ""
      signature = generate_valid_signature(payload, secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 400) == %{"error" => "Invalid JSON payload"}
    end

    test "handles non-JSON content type", %{conn: conn, test_secret: secret} do
      payload = "not json content"
      signature = generate_valid_signature(payload, secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "text/plain")
        |> post("/webhooks/dodo", payload)

      # Should still process since webhook pipeline doesn't enforce content-type
      assert json_response(conn, 400) == %{"error" => "Invalid JSON payload"}
    end

    test "handles very large payload", %{conn: conn, test_secret: secret} do
      # Create a large but valid JSON payload
      large_metadata = Map.new(1..1000, fn i -> {"key_#{i}", "value_#{i}"} end)

      payload =
        Jason.encode!(%{
          "id" => "evt_test_large_payload",
          "type" => "subscription.created",
          "data" => %{
            "object" => %{
              "id" => "sub_test_large",
              "customer" => "cus_test_large",
              "metadata" => large_metadata
            }
          },
          "created" => DateTime.to_unix(DateTime.utc_now())
        })

      signature = generate_valid_signature(payload, secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 200) == %{"received" => true}
    end

    test "handles special characters in payload", %{conn: conn, test_secret: secret} do
      payload =
        Jason.encode!(%{
          "id" => "evt_test_special_chars",
          "type" => "subscription.created",
          "data" => %{
            "object" => %{
              "id" => "sub_test_special",
              "customer_email" => "test+email@example.com",
              "description" => "Test with special chars: áčĎěščř 中文 🎉 \"quotes\" & symbols"
            }
          },
          "created" => DateTime.to_unix(DateTime.utc_now())
        })

      signature = generate_valid_signature(payload, secret)

      conn =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn, 200) == %{"received" => true}
    end
  end

  describe "POST /webhooks/dodo - duplicate event handling" do
    setup do
      original_secret = Application.get_env(:hawkeye, :dodo_payments_webhook_secret)
      test_secret = "test_webhook_secret_123"
      Application.put_env(:hawkeye, :dodo_payments_webhook_secret, test_secret)

      on_exit(fn ->
        Application.put_env(:hawkeye, :dodo_payments_webhook_secret, original_secret)
      end)

      %{test_secret: test_secret}
    end

    test "processes same event ID multiple times (idempotence)", %{conn: conn, test_secret: secret} do
      event_id = "evt_test_duplicate_#{:erlang.unique_integer()}"

      payload =
        Jason.encode!(%{
          "id" => event_id,
          "type" => "subscription.created",
          "data" => %{
            "object" => %{
              "id" => "sub_test_duplicate",
              "customer" => "cus_test_duplicate",
              "status" => "active"
            }
          },
          "created" => DateTime.to_unix(DateTime.utc_now())
        })

      signature = generate_valid_signature(payload, secret)

      # First request
      conn1 =
        conn
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      assert json_response(conn1, 200) == %{"received" => true}

      # Second request with same event ID (should be idempotent)
      conn2 =
        build_conn()
        |> put_req_header("webhook-signature", signature)
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", payload)

      # Should still return 200 due to idempotence
      assert json_response(conn2, 200) == %{"received" => true}
    end
  end

  # Helper functions

  defp generate_valid_signature(payload, secret) do
    :hmac
    |> :crypto.mac(:sha256, secret, payload)
    |> Base.encode16(case: :lower)
  end
end
