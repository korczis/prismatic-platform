defmodule PrismaticApi.Controllers.FallbackControllerTest do
  @moduledoc """
  Comprehensive test suite for FallbackController - error handling for all API requests.

  Tests all error pattern clauses, HTTP status mapping, error response formatting.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use PrismaticApi.ConnCase, async: true

  alias PrismaticApi.Controllers.FallbackController

  @moduletag capture_log: true

  describe "call/2 - Not Found Errors (404)" do
    test "handles :not_found atom" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :not_found})

      assert result.status == 404
      response = json_response(result, 404)

      assert response["ok"] == false
      assert response["error"] == "Not found"
      assert response["code"] == "NOT_FOUND"
    end

    test "handles :endpoint_not_found atom" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :endpoint_not_found})

      assert result.status == 404
      response = json_response(result, 404)

      assert response["ok"] == false
      assert response["error"] == "Endpoint not found"
      assert response["code"] == "ENDPOINT_NOT_FOUND"
    end
  end

  describe "call/2 - Authentication Errors (401)" do
    test "handles :unauthorized atom" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :unauthorized})

      assert result.status == 401
      response = json_response(result, 401)

      assert response["ok"] == false
      assert response["error"] == "Unauthorized"
      assert response["code"] == "UNAUTHORIZED"
    end

    test "handles :invalid_token" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :invalid_token})

      assert result.status == 401
      response = json_response(result, 401)

      assert response["ok"] == false
      assert response["error"] == "Invalid or malformed token"
      assert response["code"] == "INVALID_TOKEN"
    end

    test "handles :token_expired" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :token_expired})

      assert result.status == 401
      response = json_response(result, 401)

      assert response["ok"] == false
      assert response["error"] == "Token has expired"
      assert response["code"] == "TOKEN_EXPIRED"
    end

    test "handles :token_revoked" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :token_revoked})

      assert result.status == 401
      response = json_response(result, 401)

      assert response["ok"] == false
      assert response["error"] == "Token has been revoked"
      assert response["code"] == "TOKEN_REVOKED"
    end

    test "handles :missing_token" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :missing_token})

      assert result.status == 401
      response = json_response(result, 401)

      assert response["ok"] == false
      assert response["error"] == "Missing Authorization header"
      assert response["code"] == "MISSING_TOKEN"
      assert response["hint"] == "Include 'Authorization: Bearer <token>' header"
    end
  end

  describe "call/2 - Forbidden Errors (403)" do
    test "handles :forbidden atom" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :forbidden})

      assert result.status == 403
      response = json_response(result, 403)

      assert response["ok"] == false
      assert response["error"] == "Forbidden"
      assert response["code"] == "FORBIDDEN"
    end

    test "handles :insufficient_scope" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :insufficient_scope})

      assert result.status == 403
      response = json_response(result, 403)

      assert response["ok"] == false
      assert response["error"] == "Insufficient permissions for this operation"
      assert response["code"] == "INSUFFICIENT_SCOPE"
    end
  end

  describe "call/2 - Rate Limiting Errors (429)" do
    test "handles :rate_limited atom" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :rate_limited})

      assert result.status == 429
      response = json_response(result, 429)

      assert response["ok"] == false
      assert response["error"] == "Rate limit exceeded"
      assert response["code"] == "RATE_LIMITED"
    end
  end

  describe "call/2 - Bad Request Errors (400)" do
    test "handles :bad_request atom" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :bad_request})

      assert result.status == 400
      response = json_response(result, 400)

      assert response["ok"] == false
      assert response["error"] == "Bad request"
      assert response["code"] == "BAD_REQUEST"
    end

    test "handles :invalid_params with details" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :invalid_params, %{field: ["is required"]}})

      assert result.status == 400
      response = json_response(result, 400)

      assert response["ok"] == false
      assert response["error"] == "Invalid parameters"
      assert response["code"] == "INVALID_PARAMS"
      assert response["details"] == %{"field" => ["is required"]}
    end
  end

  describe "call/2 - Validation Errors (422)" do
    test "handles :validation_error atom" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :validation_error})

      assert result.status == 422
      response = json_response(result, 422)

      assert response["ok"] == false
      assert response["error"] == "Validation failed"
      assert response["code"] == "VALIDATION_ERROR"
    end

    test "handles :validation_error with details" do
      conn = build_conn()
      details = %{name: ["can't be blank"], email: ["is invalid"]}
      result = FallbackController.call(conn, {:error, :validation_error, details})

      assert result.status == 422
      response = json_response(result, 422)

      assert response["ok"] == false
      assert response["error"] == "Validation failed"
      assert response["code"] == "VALIDATION_ERROR"
      assert response["details"] == %{"name" => ["can't be blank"], "email" => ["is invalid"]}
    end

    test "handles Ecto.Changeset errors" do
      # Create a changeset with errors
      types = %{name: :string, email: :string}

      changeset =
        {%{}, types}
        |> Ecto.Changeset.cast(%{name: "", email: "invalid"}, [:name, :email])
        |> Ecto.Changeset.validate_required([:name])
        |> Ecto.Changeset.validate_format(:email, ~r/@/)

      conn = build_conn()
      result = FallbackController.call(conn, {:error, changeset})

      assert result.status == 422
      response = json_response(result, 422)

      assert response["ok"] == false
      assert response["error"] == "Validation failed"
      assert response["code"] == "VALIDATION_ERROR"
      assert is_map(response["details"])
    end
  end

  describe "call/2 - Internal Server Errors (500)" do
    test "handles unknown error atoms" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :some_unknown_error})

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["error"] == "Internal server error"
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "handles nil error" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, nil})

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["error"] == "Internal server error"
      assert response["code"] == "INTERNAL_ERROR"
    end
  end

  describe "call/2 - Malformed Error Tuples" do
    test "handles empty error tuple" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error})

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["error"] == "Internal server error"
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "handles non-tuple errors" do
      conn = build_conn()
      result = FallbackController.call(conn, "some string error")

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["error"] == "Internal server error"
      assert response["code"] == "INTERNAL_ERROR"
    end
  end

  describe "error response structure" do
    test "all responses have required ok field" do
      conn = build_conn()

      # Test various error types
      errors = [
        {:error, :not_found},
        {:error, :unauthorized},
        {:error, :forbidden},
        {:error, :bad_request},
        {:error, :unknown}
      ]

      for error <- errors do
        result = FallbackController.call(conn, error)
        response = Jason.decode!(result.resp_body)

        assert Map.has_key?(response, "ok")
        assert response["ok"] == false
      end
    end

    test "all responses have error message" do
      conn = build_conn()

      errors = [
        {:error, :not_found},
        {:error, :unauthorized},
        {:error, :forbidden}
      ]

      for error <- errors do
        result = FallbackController.call(conn, error)
        response = Jason.decode!(result.resp_body)

        assert Map.has_key?(response, "error")
        assert is_binary(response["error"])
      end
    end

    test "all responses have code field" do
      conn = build_conn()

      errors = [
        {:error, :not_found},
        {:error, :unauthorized},
        {:error, :forbidden}
      ]

      for error <- errors do
        result = FallbackController.call(conn, error)
        response = Jason.decode!(result.resp_body)

        assert Map.has_key?(response, "code")
        assert is_binary(response["code"])
        # Code should be SCREAMING_SNAKE_CASE
        assert response["code"] =~ ~r/^[A-Z_]+$/
      end
    end
  end

  describe "HTTP status code mapping" do
    test "404 for not_found errors" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :not_found})
      assert result.status == 404
    end

    test "401 for authentication errors" do
      conn = build_conn()

      auth_errors = [
        :unauthorized,
        :invalid_token,
        :token_expired,
        :token_revoked,
        :missing_token
      ]

      for error <- auth_errors do
        result = FallbackController.call(conn, {:error, error})
        assert result.status == 401, "Expected 401 for #{error}, got #{result.status}"
      end
    end

    test "403 for authorization errors" do
      conn = build_conn()

      authz_errors = [:forbidden, :insufficient_scope]

      for error <- authz_errors do
        result = FallbackController.call(conn, {:error, error})
        assert result.status == 403, "Expected 403 for #{error}, got #{result.status}"
      end
    end

    test "429 for rate limiting" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :rate_limited})
      assert result.status == 429
    end

    test "400 for bad requests" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :bad_request})
      assert result.status == 400
    end

    test "422 for validation errors" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :validation_error})
      assert result.status == 422
    end

    test "500 for unknown errors" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :unknown_error_type})
      assert result.status == 500
    end
  end

  describe "content-type header" do
    test "responses have JSON content type" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :not_found})

      content_types =
        result.resp_headers
        |> Enum.filter(fn {key, _} -> key == "content-type" end)
        |> Enum.map(fn {_, value} -> value end)

      assert Enum.any?(content_types, &String.contains?(&1, "application/json"))
    end
  end
end
