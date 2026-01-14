defmodule SparklineWeb.EndpointParseErrorHandlingTest do
  use SparklineWeb.ConnCase

  describe "endpoint parse error handling" do
    test "returns 400 JSON error when sending form data with application/json content-type", %{
      conn: conn
    } do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", "content=abc")

      assert json = json_response(conn, 400)

      assert json == %{
               "error" => %{
                 "code" => "invalid_json",
                 "message" => "Malformed JSON request body"
               }
             }
    end

    test "returns 400 JSON error when sending invalid JSON", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", "{invalid json")

      assert json = json_response(conn, 400)

      assert json == %{
               "error" => %{
                 "code" => "invalid_json",
                 "message" => "Malformed JSON request body"
               }
             }
    end

    test "continues to work normally with valid JSON", %{conn: conn} do
      valid_json =
        Jason.encode!(%{
          "content" => "test content",
          "author" => "test author"
        })

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", valid_json)

      # The actual endpoint may return a different status/response
      # but it should not return our parse error
      refute conn.status == 400
      response = json_response(conn, conn.status)

      # Ensure it's not our parse error response
      refute match?(%{"error" => %{"code" => "invalid_json"}}, response)
    end

    test "handles URL-encoded data correctly when content-type is correct", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/x-www-form-urlencoded")
        |> post("/api/sparkline/v1/analyze", "content=test&author=author")

      # Should be parsed correctly and hit the endpoint
      # (may return auth error or other, but not parse error)
      response = json_response(conn, conn.status)
      refute match?(%{"error" => %{"code" => "invalid_json"}}, response)
    end

    test "handles multipart form data correctly", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "multipart/form-data; boundary=----boundary")
        |> post(
          "/api/sparkline/v1/analyze",
          "------boundary\r\nContent-Disposition: form-data; name=\"content\"\r\n\r\ntest\r\n------boundary--\r\n"
        )

      # Should be parsed correctly and hit the endpoint
      # (may return auth error or other, but not parse error)
      response = json_response(conn, conn.status)
      refute match?(%{"error" => %{"code" => "invalid_json"}}, response)
    end
  end

  describe "error response format" do
    test "parse error returns proper JSON structure", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", "not json at all")

      assert conn.status == 400
      assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]

      json = json_response(conn, 400)
      assert Map.has_key?(json, "error")
      assert Map.has_key?(json["error"], "code")
      assert Map.has_key?(json["error"], "message")
      assert json["error"]["code"] == "invalid_json"
      assert json["error"]["message"] == "Malformed JSON request body"
    end

    test "parse error does not expose internal error details", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/sparkline/v1/analyze", "content=abc")

      json = json_response(conn, 400)

      # Ensure we don't expose internal details like stack traces
      refute String.contains?(Jason.encode!(json), "Jason.DecodeError")
      refute String.contains?(Jason.encode!(json), "unexpected byte")
      refute String.contains?(Jason.encode!(json), "position")
    end
  end
end
