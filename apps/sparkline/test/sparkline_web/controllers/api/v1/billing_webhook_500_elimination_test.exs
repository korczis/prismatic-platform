defmodule SparklineWeb.BillingWebhook500EliminationTest do
  @moduledoc """
  Regression tests to ensure FallbackController handles all error patterns
  and never crashes, returning appropriate HTTP status codes.
  """
  use SparklineWeb.ConnCase, async: true

  describe "fallback controller comprehensive error handling" do
    test "handles DodoClient map-based errors with code and message" do
      conn = build_conn()

      # Map-based error from DodoClient
      result =
        SparklineWeb.FallbackController.call(
          conn,
          {:error, %{code: "api_error", message: "Validation failed"}}
        )

      assert %Plug.Conn{} = result
      assert result.status == 422
    end

    test "handles DodoClient map-based errors with details" do
      conn = build_conn()

      result =
        SparklineWeb.FallbackController.call(
          conn,
          {:error,
           %{code: "validation_error", message: "Invalid data", details: %{field: "required"}}}
        )

      assert %Plug.Conn{} = result
      assert result.status == 422
    end

    test "handles :missing_checkout_url error" do
      conn = build_conn()

      result = SparklineWeb.FallbackController.call(conn, {:error, :missing_checkout_url})

      assert %Plug.Conn{} = result
      assert result.status == 502
    end

    test "handles :payment_not_found error" do
      conn = build_conn()

      result = SparklineWeb.FallbackController.call(conn, {:error, :payment_not_found})

      assert %Plug.Conn{} = result
      assert result.status == 404
    end

    test "handles :webhook_secret_missing error" do
      conn = build_conn()

      result = SparklineWeb.FallbackController.call(conn, {:error, :webhook_secret_missing})

      assert %Plug.Conn{} = result
      assert result.status == 500
    end

    test "handles transaction_failed error" do
      conn = build_conn()

      result =
        SparklineWeb.FallbackController.call(
          conn,
          {:error, {:transaction_failed, "constraint violation"}}
        )

      assert %Plug.Conn{} = result
      assert result.status == 422
    end

    test "handles database_error" do
      conn = build_conn()

      result =
        SparklineWeb.FallbackController.call(
          conn,
          {:error, {:database_error, "connection timeout"}}
        )

      assert %Plug.Conn{} = result
      assert result.status == 422
    end

    test "handles :insufficient_credits error" do
      conn = build_conn()

      result = SparklineWeb.FallbackController.call(conn, {:error, :insufficient_credits})

      assert %Plug.Conn{} = result
      assert result.status == 422
    end

    test "handles :credit_failed error" do
      conn = build_conn()

      result = SparklineWeb.FallbackController.call(conn, {:error, :credit_failed})

      assert %Plug.Conn{} = result
      assert result.status == 422
    end

    test "handles Req.TransportError" do
      conn = build_conn()

      result =
        SparklineWeb.FallbackController.call(
          conn,
          {:error, %Req.TransportError{reason: :timeout}}
        )

      assert %Plug.Conn{} = result
      assert result.status == 502
    end

    test "handles Req.Response error" do
      conn = build_conn()

      result =
        SparklineWeb.FallbackController.call(
          conn,
          {:error, %Req.Response{status: 500, body: "Internal Server Error"}}
        )

      assert %Plug.Conn{} = result
      assert result.status == 502
    end

    test "handles unknown atom errors gracefully (returns 422, not 500)" do
      conn = build_conn()

      result = SparklineWeb.FallbackController.call(conn, {:error, :unknown_error_atom})

      assert %Plug.Conn{} = result
      # Generic atom errors should return 422, not 500
      assert result.status == 422
    end

    test "handles Ecto.Changeset errors" do
      conn = build_conn()

      changeset = %Ecto.Changeset{
        errors: [email: {"has already been taken", []}],
        valid?: false
      }

      result = SparklineWeb.FallbackController.call(conn, {:error, changeset})

      assert %Plug.Conn{} = result
      assert result.status == 422
    end

    test "catch-all handles completely unexpected patterns" do
      conn = build_conn()

      # This is a pattern that should hit the catch-all
      result = SparklineWeb.FallbackController.call(conn, {:error, {:custom_tuple, "data"}})

      assert %Plug.Conn{} = result
      # Catch-all returns 500 for truly unexpected patterns
      assert result.status == 500
    end

    test "handles standard error atoms" do
      conn = build_conn()

      standard_errors = [
        {:error, :not_found, "Resource not found"},
        {:error, :forbidden, "Access denied"},
        {:error, :conflict, "Conflict detected"},
        {:error, :bad_request, "Invalid request"},
        {:error, :unprocessable_entity, "Validation error"}
      ]

      expected_statuses = [404, 403, 409, 400, 422]

      for {{error, expected_status}, index} <-
            Enum.with_index(Enum.zip(standard_errors, expected_statuses)) do
        result = SparklineWeb.FallbackController.call(build_conn(), error)
        assert %Plug.Conn{} = result, "Error #{index} did not return a conn"

        assert result.status == expected_status,
               "Error #{inspect(error)} returned #{result.status}, expected #{expected_status}"
      end
    end
  end

  describe "error response structure" do
    test "returns canonical error format" do
      conn = build_conn()

      result = SparklineWeb.FallbackController.call(conn, {:error, :not_found})

      assert %Plug.Conn{} = result
      assert result.status == 404

      body = Jason.decode!(result.resp_body)
      assert is_map(body["error"])
      assert body["error"]["code"] == "not_found"
      assert is_binary(body["error"]["message"])
    end

    test "includes details when provided" do
      conn = build_conn()

      result =
        SparklineWeb.FallbackController.call(
          conn,
          {:error, %{code: "validation_error", message: "Invalid", details: %{field: "email"}}}
        )

      body = Jason.decode!(result.resp_body)
      assert body["error"]["details"]["field"] == "email"
    end
  end
end
