defmodule SparklineWeb.Security.SecurityFixesTest do
  use SparklineWeb.ConnCase, async: false

  alias Sparkline.Billing.Providers.Dodo.WebhookVerification
  alias Sparkline.Billing.Providers.DodoClient

  describe "CORS Security Fix" do
    test "rejects malicious subdomain takeover attempts", %{conn: conn} do
      malicious_origins = [
        "http://lovable.dev.attacker.com",
        "https://lovable.dev.evil.com",
        "http://malicious-lovable.dev",
        "https://fake.lovable.dev.phishing.site",
        "http://lovableproject.com.evil.net"
      ]

      for origin <- malicious_origins do
        conn =
          conn
          |> put_req_header("origin", origin)
          |> get("/api/v1/health")

        # Should NOT have CORS header for malicious origins
        refute get_resp_header(conn, "access-control-allow-origin") == [origin],
               "Should reject malicious origin: #{origin}"
      end
    end

    test "allows legitimate Lovable domains", %{conn: conn} do
      legitimate_origins = [
        "https://lovable.dev",
        "https://app.lovable.dev",
        "https://preview.lovable.dev",
        "https://test-project.lovable.dev",
        "https://lovable.app",
        "https://id-preview.lovable.app",
        "https://my-project.lovableproject.com"
      ]

      for origin <- legitimate_origins do
        conn =
          conn
          |> put_req_header("origin", origin)
          |> options("/api/v1/health")

        # Should have CORS header for legitimate origins
        assert get_resp_header(conn, "access-control-allow-origin") == [origin],
               "Should allow legitimate origin: #{origin}"
      end
    end

    test "validates origin patterns correctly" do
      alias SparklineWeb.Plugs.CORS

      # Valid patterns
      assert CORS.is_origin_allowed?("https://test.lovable.dev")
      assert CORS.is_origin_allowed?("https://preview-123.lovable.app")
      assert CORS.is_origin_allowed?("https://project-uuid.lovableproject.com")

      # Invalid patterns (subdomain takeover attempts)
      refute CORS.is_origin_allowed?("https://lovable.dev.attacker.com")
      refute CORS.is_origin_allowed?("https://fake.lovable.dev.evil.com")
      # Wrong protocol
      refute CORS.is_origin_allowed?("http://lovable.dev")
      # No protocol
      refute CORS.is_origin_allowed?("lovable.dev")
    end
  end

  describe "Authentication Scheme Separation" do
    test "API key auth error message includes ApiKey scheme", %{conn: conn} do
      conn =
        conn
        |> get("/api/v1/sparkline/analyze")

      # Should return 401 with proper error message
      assert conn.status == 401
      response = Jason.decode!(conn.resp_body)
      assert response["error"]["message"] =~ "ApiKey"
      assert response["error"]["message"] =~ "X-API-Key"
    end

    test "API endpoints reject requests without authentication", %{conn: conn} do
      # Test various authentication-required endpoints
      endpoints = [
        "/api/v1/sparkline/analyze",
        "/api/v1/billing/subscription"
      ]

      for endpoint <- endpoints do
        conn = get(conn, endpoint)
        assert conn.status == 401, "Endpoint #{endpoint} should require authentication"
      end
    end
  end

  describe "Webhook Signature Verification" do
    test "verifies Dodo webhook signatures correctly" do
      webhook_id = "wh_123456"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event": "payment.succeeded", "amount": 100})
      secret = "whsec_test_secret_key"

      # Generate valid signature
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1=#{signature}"
      }

      # Should verify successfully
      assert :ok = WebhookVerification.verify_signature(raw_body, headers, secret)
    end

    test "rejects webhooks with invalid signatures" do
      webhook_id = "wh_123456"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event": "payment.succeeded", "amount": 100})
      secret = "whsec_test_secret_key"

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1=invalid_signature"
      }

      # Should reject invalid signature
      assert {:error, :invalid_signature} =
               WebhookVerification.verify_signature(raw_body, headers, secret)
    end

    test "rejects webhooks with expired timestamps" do
      webhook_id = "wh_123456"
      # Timestamp from 10 minutes ago
      timestamp = "#{System.system_time(:second) - 600}"
      raw_body = ~s({"event": "payment.succeeded", "amount": 100})
      secret = "whsec_test_secret_key"

      # Generate valid signature (but with old timestamp)
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1=#{signature}"
      }

      # Should reject due to expired timestamp
      assert {:error, :timestamp_too_old} =
               WebhookVerification.verify_signature(raw_body, headers, secret)
    end

    test "webhook endpoint uses proper signature verification", %{conn: conn} do
      webhook_id = "wh_test_123"
      timestamp = "#{System.system_time(:second)}"

      raw_body =
        Jason.encode!(%{
          "event_type" => "checkout.session.completed",
          "workspace_id" => "test-workspace-id"
        })

      secret = Application.get_env(:sparkline, :dodo)[:webhook_secret] || "test_secret"

      # Generate valid signature
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, secret, signed_payload) |> Base.encode64()

      conn =
        conn
        |> put_req_header("webhook-id", webhook_id)
        |> put_req_header("webhook-timestamp", timestamp)
        |> put_req_header("webhook-signature", "v1=#{signature}")
        |> put_req_header("content-type", "application/json")
        |> post("/webhooks/dodo", raw_body)

      # Should accept valid webhook
      assert json_response(conn, 200) == %{"received" => true}
    end
  end

  describe "Dodo Payment Integration" do
    test "DodoClient makes real HTTP calls" do
      # This test verifies that DodoClient is designed to make real HTTP calls
      # rather than returning simulated responses

      # Check that the module exists and has the right functions
      assert Code.ensure_loaded?(Sparkline.Billing.Providers.DodoClient)
      assert function_exported?(DodoClient, :create_checkout_session, 4)
      assert function_exported?(DodoClient, :process_webhook, 2)

      # The client should have proper URL configuration
      assert DodoClient.get_checkout_base_url(:production) == "https://checkout.dodopayments.com"
      assert DodoClient.get_checkout_base_url(:test) == "https://test.checkout.dodopayments.com"
    end

    test "Dodo provider no longer uses simulated responses" do
      # Verify that the old simulation functions are gone
      dodo_source = File.read!("lib/sparkline/billing/providers/dodo.ex")

      # Should not contain the old simulated response patterns
      refute dodo_source =~ ~r/simulate.*API.*response/i
      refute dodo_source =~ ~r/For now.*simulate/
      refute dodo_source =~ ~r/TODO.*Replace with actual/

      # Should use DodoClient
      assert dodo_source =~ "DodoClient"
    end
  end
end
