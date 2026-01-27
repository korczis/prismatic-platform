defmodule SparklineWeb.Api.V1.BillingWebhookRegressionTest do
  @moduledoc """
  Regression tests for billing webhook PostgreSQL parameter issues.

  Ensures webhook properly handles all payment_id/checkout_session_id combinations
  and returns appropriate HTTP status codes (never 500 errors).
  """
  use SparklineWeb.ConnCase, async: false

  alias Sparkline.Billing.PaymentIntent
  alias Sparkline.Repo
  import Phoenix.ConnTest

  @webhook_secret "test_webhook_secret"
  @webhook_endpoint "/api/v1/billing/webhooks/dodo"

  setup do
    # Configure test webhook secret
    Application.put_env(:sparkline, :dodo, webhook_secret: @webhook_secret)
    {:ok, []}
  end

  defp build_webhook_conn(payload) do
    raw_body = Jason.encode!(payload)
    {webhook_id, timestamp, signature} = generate_webhook_signature(raw_body)

    build_conn()
    |> put_req_header("content-type", "application/json")
    |> put_req_header("webhook-id", webhook_id)
    |> put_req_header("webhook-timestamp", timestamp)
    |> put_req_header("webhook-signature", signature)
  end

  defp generate_webhook_signature(raw_body, webhook_id \\ nil, timestamp \\ nil) do
    # Generate proper Dodo format signature
    webhook_id = webhook_id || "msg_#{Ecto.UUID.generate()}"
    timestamp = timestamp || "#{System.system_time(:second)}"
    signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
    signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()
    {webhook_id, timestamp, "v1=#{signature}"}
  end

  describe "handle_payment_success webhook PostgreSQL parameter handling" do
    test "returns 422 when payment_id is nil and checkout_session_id is nil" do
      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => nil,
          "checkout_session_id" => nil
        }
      }

      raw_body = Jason.encode!(payload)

      response =
        build_webhook_conn(payload)
        |> post(@webhook_endpoint, raw_body)
        |> json_response(:unprocessable_entity)

      assert response["error"] == "payment_intent_not_found"
      assert response["reason_code"] == "MISSING_PAYMENT_ID"
    end

    test "returns 422 when payment intent not found with valid payment_id" do
      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "pay_nonexistent",
          "checkout_session_id" => nil
        }
      }

      raw_body = Jason.encode!(payload)

      response =
        build_webhook_conn(payload)
        |> post(@webhook_endpoint, raw_body)
        |> json_response(:unprocessable_entity)

      assert response["error"] == "payment_intent_not_found"
      assert response["reason_code"] == "INTENT_NOT_FOUND"
    end

    test "returns 422 when payment intent not found with valid checkout_session_id" do
      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => nil,
          "checkout_session_id" => "cs_nonexistent"
        }
      }

      raw_body = Jason.encode!(payload)

      response =
        build_webhook_conn(payload)
        |> post(@webhook_endpoint, raw_body)
        |> json_response(:unprocessable_entity)

      assert response["error"] == "payment_intent_not_found"
      assert response["reason_code"] == "INTENT_NOT_FOUND"
    end

    test "successfully processes webhook with payment_id only" do
      # Create a pending payment intent with unique ID
      unique_id = System.unique_integer([:positive, :monotonic])
      payment_id = "pay_test_webhook_#{unique_id}"

      intent =
        %PaymentIntent{
          payment_id: payment_id,
          checkout_session_id: nil,
          provider: "dodo",
          environment: "production",
          status: "pending",
          workspace_id: Ecto.UUID.generate(),
          product_id: "prod_test",
          credits: 100
        }
        |> Repo.insert!()

      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => payment_id,
          "checkout_session_id" => nil,
          "product_id" => "prod_test",
          "amount" => 1000,
          "currency" => "USD"
        }
      }

      raw_body = Jason.encode!(payload)

      response =
        build_webhook_conn(payload)
        |> post(@webhook_endpoint, raw_body)
        |> json_response(:ok)

      assert response["status"] == "credited"

      # Verify intent was updated
      updated_intent = Repo.get!(PaymentIntent, intent.id)
      assert updated_intent.status == "credited"
    end

    test "successfully processes webhook with checkout_session_id only" do
      # Create a pending payment intent with unique ID
      unique_id = System.unique_integer([:positive, :monotonic])
      session_id = "cs_test_webhook_#{unique_id}"

      intent =
        %PaymentIntent{
          payment_id: nil,
          checkout_session_id: session_id,
          provider: "dodo",
          environment: "production",
          status: "pending",
          workspace_id: Ecto.UUID.generate(),
          product_id: "prod_test",
          credits: 100
        }
        |> Repo.insert!()

      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => nil,
          "checkout_session_id" => session_id,
          "product_id" => "prod_test",
          "amount" => 1000,
          "currency" => "USD"
        }
      }

      raw_body = Jason.encode!(payload)

      response =
        build_webhook_conn(payload)
        |> post(@webhook_endpoint, raw_body)
        |> json_response(:ok)

      assert response["status"] == "credited"

      # Verify intent was updated
      updated_intent = Repo.get!(PaymentIntent, intent.id)
      assert updated_intent.status == "credited"
    end

    test "handles empty strings as nil values" do
      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => "",
          "checkout_session_id" => ""
        }
      }

      raw_body = Jason.encode!(payload)

      response =
        build_webhook_conn(payload)
        |> post(@webhook_endpoint, raw_body)
        |> json_response(:unprocessable_entity)

      assert response["error"] == "payment_intent_not_found"
      # Empty strings are treated as valid parameters that don't match any intent
      assert response["reason_code"] == "INTENT_NOT_FOUND"
    end

    test "no 500 errors with any parameter combination" do
      # Test all problematic parameter combinations that could cause PostgreSQL errors
      test_cases = [
        {nil, nil, :unprocessable_entity},
        {"", "", :unprocessable_entity},
        {nil, "", :unprocessable_entity},
        {"", nil, :unprocessable_entity},
        {"pay_fake", nil, :unprocessable_entity},
        {nil, "cs_fake", :unprocessable_entity},
        {"pay_fake", "cs_fake", :unprocessable_entity}
      ]

      for {payment_id, session_id, expected_status} <- test_cases do
        payload = %{
          "type" => "payment.succeeded",
          "data" => %{
            "payment_id" => payment_id,
            "checkout_session_id" => session_id
          }
        }

        raw_body = Jason.encode!(payload)

        conn_response =
          build_webhook_conn(payload)
          |> post(@webhook_endpoint, raw_body)

        # CRITICAL: Ensure we NEVER return 500 errors
        refute conn_response.status == 500,
               "Got 500 error for payment_id=#{inspect(payment_id)}, session_id=#{inspect(session_id)}"

        assert conn_response.status == Plug.Conn.Status.code(expected_status),
               "Expected #{expected_status} for payment_id=#{inspect(payment_id)}, session_id=#{inspect(session_id)}"
      end
    end

    test "updates payment_id when intent found by checkout_session_id" do
      # Create intent with only checkout_session_id
      unique_id = System.unique_integer([:positive, :monotonic])
      session_id = "cs_update_test_#{unique_id}"
      new_payment_id = "pay_new_id_#{unique_id}"

      intent =
        %PaymentIntent{
          payment_id: nil,
          checkout_session_id: session_id,
          provider: "dodo",
          environment: "production",
          status: "pending",
          workspace_id: Ecto.UUID.generate(),
          product_id: "prod_test",
          credits: 100
        }
        |> Repo.insert!()

      payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "payment_id" => new_payment_id,
          "checkout_session_id" => session_id,
          "product_id" => "prod_test",
          "amount" => 1000,
          "currency" => "USD"
        }
      }

      raw_body = Jason.encode!(payload)

      response =
        build_webhook_conn(payload)
        |> post(@webhook_endpoint, raw_body)
        |> json_response(:ok)

      assert response["status"] == "credited"

      # Verify payment_id was updated
      updated_intent = Repo.get!(PaymentIntent, intent.id)
      assert updated_intent.payment_id == new_payment_id
      assert updated_intent.status == "credited"
    end
  end
end
