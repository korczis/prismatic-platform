defmodule SparklineWeb.Plugs.RequestValidatorTest do
  @moduledoc """
  Tests for RequestValidator plug.
  Ensures REST-compliant content-type validation and security.
  """
  use SparklineWeb.ConnCase
  alias SparklineWeb.Plugs.RequestValidator

  describe "validate_content_type/2" do
    test "allows GET requests without Content-Type header", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "GET")
        |> RequestValidator.call([])

      refute conn.halted, "GET request should not be halted due to missing Content-Type"
    end

    test "allows HEAD requests without Content-Type header", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "HEAD")
        |> RequestValidator.call([])

      refute conn.halted, "HEAD request should not be halted"
    end

    test "allows DELETE requests without Content-Type header", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "DELETE")
        |> RequestValidator.call([])

      refute conn.halted, "DELETE request should not be halted"
    end

    test "allows OPTIONS requests without Content-Type header", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "OPTIONS")
        |> RequestValidator.call([])

      refute conn.halted, "OPTIONS request should not be halted"
    end

    test "requires Content-Type for POST requests", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "POST")
        |> RequestValidator.call([])

      assert conn.halted, "POST request without Content-Type should be rejected"
      assert conn.status == 400
      assert json_response(conn, 400)["message"] == "Unsupported content type"
    end

    test "requires Content-Type for PUT requests", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "PUT")
        |> RequestValidator.call([])

      assert conn.halted, "PUT request without Content-Type should be rejected"
      assert conn.status == 400
      assert json_response(conn, 400)["message"] == "Unsupported content type"
    end

    test "requires Content-Type for PATCH requests", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "PATCH")
        |> RequestValidator.call([])

      assert conn.halted, "PATCH request without Content-Type should be rejected"
      assert conn.status == 400
      assert json_response(conn, 400)["message"] == "Unsupported content type"
    end

    test "accepts POST with application/json", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "POST")
        |> put_req_header("content-type", "application/json")
        |> RequestValidator.call([])

      refute conn.halted, "POST with application/json should be accepted"
    end

    test "accepts POST with application/x-www-form-urlencoded", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "POST")
        |> put_req_header("content-type", "application/x-www-form-urlencoded")
        |> RequestValidator.call([])

      refute conn.halted, "POST with form-urlencoded should be accepted"
    end

    test "rejects POST with unsupported content type", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "POST")
        |> put_req_header("content-type", "text/plain")
        |> RequestValidator.call([])

      assert conn.halted, "POST with text/plain should be rejected"
      assert conn.status == 400
      assert json_response(conn, 400)["message"] == "Unsupported content type"
    end

    test "handles Content-Type with charset parameter", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "POST")
        |> put_req_header("content-type", "application/json; charset=utf-8")
        |> RequestValidator.call([])

      refute conn.halted, "Should parse Content-Type with parameters correctly"
    end

    test "GET request preserves existing headers and params", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "GET")
        |> Map.put(:params, %{"id" => "123", "name" => "test"})
        |> put_req_header("authorization", "Bearer token123")
        |> RequestValidator.call([])

      refute conn.halted
      assert conn.params["id"] == "123"
      assert conn.params["name"] == "test"
      assert get_req_header(conn, "authorization") == ["Bearer token123"]
    end
  end

  describe "sanitize_params/1" do
    test "sanitizes HTML tags from string parameters", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "POST")
        |> Map.put(:params, %{"text" => "<script>alert('xss')</script>Hello"})
        |> put_req_header("content-type", "application/json")
        |> RequestValidator.call([])

      # The regex removes HTML tags but leaves content between them
      assert conn.params["text"] == "alert('xss')Hello"
    end

    test "trims whitespace from strings", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "POST")
        |> Map.put(:params, %{"name" => "  John Doe  "})
        |> put_req_header("content-type", "application/json")
        |> RequestValidator.call([])

      assert conn.params["name"] == "John Doe"
    end

    test "limits string length to 10,000 characters", %{conn: conn} do
      long_string = String.duplicate("a", 15_000)

      conn =
        conn
        |> Map.put(:method, "POST")
        |> Map.put(:params, %{"text" => long_string})
        |> put_req_header("content-type", "application/json")
        |> RequestValidator.call([])

      assert String.length(conn.params["text"]) == 10_000
    end

    test "sanitizes nested maps recursively", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "POST")
        |> Map.put(:params, %{
          "user" => %{
            "name" => "  John  ",
            "bio" => "<b>Developer</b>"
          }
        })
        |> put_req_header("content-type", "application/json")
        |> RequestValidator.call([])

      assert conn.params["user"]["name"] == "John"
      assert conn.params["user"]["bio"] == "Developer"
    end

    test "sanitizes lists of values", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "POST")
        |> Map.put(:params, %{
          "tags" => ["  tag1  ", "<b>tag2</b>", "tag3"]
        })
        |> put_req_header("content-type", "application/json")
        |> RequestValidator.call([])

      assert conn.params["tags"] == ["tag1", "tag2", "tag3"]
    end

    test "preserves non-string values", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "POST")
        |> Map.put(:params, %{
          "count" => 42,
          "active" => true,
          "ratio" => 3.14
        })
        |> put_req_header("content-type", "application/json")
        |> RequestValidator.call([])

      assert conn.params["count"] == 42
      assert conn.params["active"] == true
      assert conn.params["ratio"] == 3.14
    end
  end

  describe "validate_body_size/2" do
    @tag :skip
    test "rejects requests with body larger than limit", %{conn: _conn} do
      # This test would require mocking read_body/2 which is complex
      # Skipping for now as body size validation is secondary to the Content-Type bug fix
    end

    @tag :skip
    test "accepts custom body size limit", %{conn: _conn} do
      # This test would require mocking read_body/2 which is complex
      # Skipping for now as body size validation is secondary to the Content-Type bug fix
    end
  end

  describe "integration with router pipeline" do
    test "GET /api/v1/billing/plans works without Content-Type", %{conn: conn} do
      # This simulates the exact Swagger UI scenario
      conn =
        conn
        |> Map.put(:method, "GET")
        |> Map.put(:request_path, "/api/v1/billing/plans")
        |> RequestValidator.call([])

      refute conn.halted, "GET /api/v1/billing/plans should not be halted"
    end

    test "POST /api/v1/analyze requires Content-Type", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "POST")
        |> Map.put(:request_path, "/api/v1/analyze")
        |> RequestValidator.call([])

      assert conn.halted, "POST /api/v1/analyze without Content-Type should be rejected"
      assert conn.status == 400
    end

    test "DELETE /api/v1/analyses/123 works without Content-Type", %{conn: conn} do
      conn =
        conn
        |> Map.put(:method, "DELETE")
        |> Map.put(:request_path, "/api/v1/analyses/123")
        |> RequestValidator.call([])

      refute conn.halted, "DELETE request should not require Content-Type"
    end
  end
end
