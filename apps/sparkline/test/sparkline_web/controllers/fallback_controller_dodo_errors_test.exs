defmodule SparklineWeb.FallbackControllerDodoErrorsTest do
  use SparklineWeb.ConnCase, async: true
  alias SparklineWeb.FallbackController

  describe "DodoClient error handling" do
    test "handles error map with code and message", %{conn: conn} do
      error = {:error, %{code: "api_error", message: "Failed to deserialize metadata"}}
      conn = FallbackController.call(conn, error)

      assert conn.status == 422
      assert json = json_response(conn, 422)
      assert json["error"]["code"] == "api_error"
      assert json["error"]["message"] == "Failed to deserialize metadata"
    end

    test "handles error map with code, message, and details", %{conn: conn} do
      error =
        {:error,
         %{
           code: "misconfigured_dodo_api_key",
           message: "Dodo API key is not configured",
           details: %{environment: "test"}
         }}

      conn = FallbackController.call(conn, error)

      assert conn.status == 500
      assert json = json_response(conn, 500)
      assert json["error"]["code"] == "misconfigured_dodo_api_key"
      assert json["error"]["message"] == "Dodo API key is not configured"
      assert json["error"]["details"]["environment"] == "test"
    end

    test "handles :missing_checkout_url error", %{conn: conn} do
      conn = FallbackController.call(conn, {:error, :missing_checkout_url})

      assert conn.status == 502
      assert json = json_response(conn, 502)
      assert json["error"]["code"] == "upstream_error"
      assert json["error"]["message"] =~ "missing checkout URL"
    end

    test "handles :payment_not_found error", %{conn: conn} do
      conn = FallbackController.call(conn, {:error, :payment_not_found})

      assert conn.status == 404
      assert json = json_response(conn, 404)
      assert json["error"]["code"] == "payment_not_found"
      assert json["error"]["message"] == "Payment not found"
    end

    test "handles :webhook_secret_missing error", %{conn: conn} do
      conn = FallbackController.call(conn, {:error, :webhook_secret_missing})

      assert conn.status == 500
      assert json = json_response(conn, 500)
      assert json["error"]["code"] == "configuration_error"
      assert json["error"]["message"] =~ "Webhook secret"
    end

    test "handles Req.TransportError with timeout", %{conn: conn} do
      error = {:error, %Req.TransportError{reason: :timeout}}
      conn = FallbackController.call(conn, error)

      assert conn.status == 502
      assert json = json_response(conn, 502)
      assert json["error"]["code"] == "upstream_network_error"
      assert json["error"]["message"] =~ "timed out"
    end

    test "handles Req.TransportError with connection refused", %{conn: conn} do
      error = {:error, %Req.TransportError{reason: :econnrefused}}
      conn = FallbackController.call(conn, error)

      assert conn.status == 502
      assert json = json_response(conn, 502)
      assert json["error"]["code"] == "upstream_network_error"
      assert json["error"]["message"] =~ "Could not connect"
    end

    test "handles Req.Response with 503 status", %{conn: conn} do
      error = {:error, %Req.Response{status: 503, body: "Service unavailable"}}
      conn = FallbackController.call(conn, error)

      # Maps 5xx to 502
      assert conn.status == 502
      assert json = json_response(conn, 502)
      assert json["error"]["code"] == "upstream_http_error"
      assert json["error"]["message"] == "Service unavailable"
    end

    test "handles Req.Response with 429 status", %{conn: conn} do
      error = {:error, %Req.Response{status: 429, body: %{"message" => "Rate limited"}}}
      conn = FallbackController.call(conn, error)

      # Passes through 429
      assert conn.status == 429
      assert json = json_response(conn, 429)
      assert json["error"]["code"] == "upstream_http_error"
      assert json["error"]["message"] == "Rate limited"
    end

    test "handles Req.Response with 400 status and error field", %{conn: conn} do
      error = {:error, %Req.Response{status: 400, body: %{"error" => "Bad request"}}}
      conn = FallbackController.call(conn, error)

      # Passes through 400
      assert conn.status == 400
      assert json = json_response(conn, 400)
      assert json["error"]["code"] == "upstream_http_error"
      assert json["error"]["message"] == "Bad request"
    end

    test "maps validation_error code to 422 status", %{conn: conn} do
      error = {:error, %{code: "validation_error", message: "Invalid data"}}
      conn = FallbackController.call(conn, error)

      assert conn.status == 422
      assert json = json_response(conn, 422)
      assert json["error"]["code"] == "validation_error"
    end

    test "maps parse_error code to 502 status", %{conn: conn} do
      error = {:error, %{code: "parse_error", message: "Failed to parse"}}
      conn = FallbackController.call(conn, error)

      assert conn.status == 502
      assert json = json_response(conn, 502)
      assert json["error"]["code"] == "parse_error"
    end

    test "maps unknown error codes to 502 status", %{conn: conn} do
      error = {:error, %{code: "unknown_dodo_error", message: "Something went wrong"}}
      conn = FallbackController.call(conn, error)

      # Defaults to 502 for unknown upstream errors
      assert conn.status == 502
      assert json = json_response(conn, 502)
      assert json["error"]["code"] == "unknown_dodo_error"
      assert json["error"]["message"] == "Something went wrong"
    end
  end
end
