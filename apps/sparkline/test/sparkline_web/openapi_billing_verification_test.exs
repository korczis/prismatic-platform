defmodule SparklineWeb.OpenAPIBillingVerificationTest do
  @moduledoc """
  CHARLIE SQUAD - OpenAPI JSON Structure Verification
  Tests that billing controller responses are properly formatted for Swagger UI
  """
  use SparklineWeb.ConnCase, async: true

  describe "OpenAPI JSON structure verification" do
    test "existing billing endpoints have proper response structure", %{conn: conn} do
      conn = get(conn, "/api/openapi")

      assert conn.status == 200
      openapi_json = Jason.decode!(conn.resp_body)

      # Check existing billing endpoints
      billing_paths =
        openapi_json["paths"]
        |> Map.keys()
        |> Enum.filter(&String.contains?(&1, "/billing/"))
        # Check first 5 billing endpoints
        |> Enum.take(5)

      assert length(billing_paths) > 0, "Should have billing endpoints in OpenAPI spec"

      for path <- billing_paths do
        path_spec = openapi_json["paths"][path]

        # Check each HTTP method
        for {method, method_spec} when is_map(method_spec) <- path_spec do
          if Map.has_key?(method_spec, "responses") do
            responses = method_spec["responses"]

            # Verify responses is a proper map
            assert is_map(responses), "#{path} #{method} responses should be a map"

            # Verify no struct contamination
            refute Map.has_key?(responses, "__struct__"),
                   "#{path} #{method} should not have __struct__ in responses"

            # Check for valid HTTP status codes
            for {status_code, response_spec} <- responses do
              assert is_binary(status_code), "Status code should be a string"

              assert Regex.match?(~r/^\d{3}$/, status_code),
                     "#{status_code} should be a 3-digit HTTP status code"

              assert is_map(response_spec), "Response spec should be a map"
            end
          end
        end
      end
    end

    test "OpenAPI responses don't contain Elixir struct artifacts", %{conn: conn} do
      conn = get(conn, "/api/openapi")
      openapi_json = Jason.decode!(conn.resp_body)

      # Convert to string and check for struct contamination
      json_string = Jason.encode!(openapi_json)

      refute String.contains?(json_string, "__struct__"),
             "OpenAPI JSON should not contain __struct__ keys"

      # Check for problematic Elixir module artifacts in response definitions
      # Note: Some "Elixir." references may be acceptable in description fields
      # The critical check is that responses themselves don't have struct pollution
      for {_path, path_spec} <- openapi_json["paths"] || %{} do
        for {_method, method_spec} when is_map(method_spec) <- path_spec do
          responses = method_spec["responses"] || %{}
          response_string = Jason.encode!(responses)

          refute String.contains?(response_string, "__struct__"),
                 "Response should not contain __struct__"
        end
      end
    end

    test "OpenAPI JSON is valid and parseable", %{conn: conn} do
      conn = get(conn, "/api/openapi")

      assert conn.status == 200
      assert {:ok, _json} = Jason.decode(conn.resp_body)
    end
  end

  describe "Swagger UI functionality" do
    test "Swagger UI page is accessible", %{conn: conn} do
      conn = get(conn, "/api/swaggerui")

      assert conn.status == 200
      assert conn.resp_body =~ "swagger-ui"
    end

    test "Swagger UI can load OpenAPI specification", %{conn: conn} do
      # First ensure OpenAPI endpoint works
      openapi_conn = get(conn, "/api/openapi")
      assert openapi_conn.status == 200

      # Then check Swagger UI references correct URL
      swagger_conn = get(conn, "/api/swaggerui")
      assert swagger_conn.resp_body =~ "/api/openapi"
    end
  end
end
