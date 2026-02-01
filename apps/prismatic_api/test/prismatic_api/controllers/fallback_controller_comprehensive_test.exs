defmodule PrismaticApi.Controllers.FallbackControllerComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for FallbackController - 100% code coverage.

  Tests all code paths including:
  - All error atom patterns (not_found, unauthorized, forbidden, etc.)
  - All HTTP status code mappings
  - Error message formatting
  - Response structure validation
  - Changeset error formatting
  - Edge cases and malformed inputs

  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use PrismaticApi.ConnCase, async: true

  alias PrismaticApi.Controllers.FallbackController

  @moduletag capture_log: true

  # =============================================================================
  # 404 Not Found Errors
  # =============================================================================

  describe "call/2 - 404 Not Found" do
    test "handles {:error, :not_found}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :not_found})

      assert result.status == 404
      response = json_response(result, 404)

      assert response["ok"] == false
      assert response["error"] == "Not found"
      assert response["code"] == "NOT_FOUND"
    end

    test "handles {:error, :endpoint_not_found}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :endpoint_not_found})

      assert result.status == 404
      response = json_response(result, 404)

      assert response["ok"] == false
      assert response["error"] == "Endpoint not found"
      assert response["code"] == "ENDPOINT_NOT_FOUND"
    end

    test "assigns api_error for :not_found" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :not_found})

      assert result.assigns.api_error == :not_found
    end

    test "assigns api_error for :endpoint_not_found" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :endpoint_not_found})

      assert result.assigns.api_error == :endpoint_not_found
    end
  end

  # =============================================================================
  # 401 Unauthorized Errors
  # =============================================================================

  describe "call/2 - 401 Unauthorized" do
    test "handles {:error, :unauthorized}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :unauthorized})

      assert result.status == 401
      response = json_response(result, 401)

      assert response["ok"] == false
      assert response["error"] == "Unauthorized"
      assert response["code"] == "UNAUTHORIZED"
    end

    test "handles {:error, :invalid_token}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :invalid_token})

      assert result.status == 401
      response = json_response(result, 401)

      assert response["ok"] == false
      assert response["error"] == "Invalid or malformed token"
      assert response["code"] == "INVALID_TOKEN"
    end

    test "handles {:error, :token_expired}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :token_expired})

      assert result.status == 401
      response = json_response(result, 401)

      assert response["ok"] == false
      assert response["error"] == "Token has expired"
      assert response["code"] == "TOKEN_EXPIRED"
    end

    test "handles {:error, :token_revoked}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :token_revoked})

      assert result.status == 401
      response = json_response(result, 401)

      assert response["ok"] == false
      assert response["error"] == "Token has been revoked"
      assert response["code"] == "TOKEN_REVOKED"
    end

    test "handles {:error, :missing_token}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :missing_token})

      assert result.status == 401
      response = json_response(result, 401)

      assert response["ok"] == false
      assert response["error"] == "Missing Authorization header"
      assert response["code"] == "MISSING_TOKEN"
      assert response["hint"] == "Include 'Authorization: Bearer <token>' header"
    end

    test "assigns api_error for all auth errors" do
      errors = [:unauthorized, :invalid_token, :token_expired, :token_revoked, :missing_token]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, {:error, error})
        assert result.assigns.api_error == error, "Expected api_error to be #{error}"
      end
    end
  end

  # =============================================================================
  # 403 Forbidden Errors
  # =============================================================================

  describe "call/2 - 403 Forbidden" do
    test "handles {:error, :forbidden}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :forbidden})

      assert result.status == 403
      response = json_response(result, 403)

      assert response["ok"] == false
      assert response["error"] == "Forbidden"
      assert response["code"] == "FORBIDDEN"
    end

    test "handles {:error, :insufficient_scope}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :insufficient_scope})

      assert result.status == 403
      response = json_response(result, 403)

      assert response["ok"] == false
      assert response["error"] == "Insufficient permissions for this operation"
      assert response["code"] == "INSUFFICIENT_SCOPE"
    end

    test "assigns api_error for forbidden errors" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :forbidden})

      assert result.assigns.api_error == :forbidden
    end

    test "assigns api_error for insufficient_scope" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :insufficient_scope})

      assert result.assigns.api_error == :insufficient_scope
    end
  end

  # =============================================================================
  # 429 Rate Limited Errors
  # =============================================================================

  describe "call/2 - 429 Rate Limited" do
    test "handles {:error, :rate_limited}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :rate_limited})

      assert result.status == 429
      response = json_response(result, 429)

      assert response["ok"] == false
      assert response["error"] == "Rate limit exceeded"
      assert response["code"] == "RATE_LIMITED"
      assert response["hint"] == "Please slow down and retry after a short delay"
    end

    test "assigns api_error for rate_limited" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :rate_limited})

      assert result.assigns.api_error == :rate_limited
    end
  end

  # =============================================================================
  # 400 Bad Request Errors
  # =============================================================================

  describe "call/2 - 400 Bad Request" do
    test "handles {:error, :bad_request}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :bad_request})

      assert result.status == 400
      response = json_response(result, 400)

      assert response["ok"] == false
      assert response["error"] == "Bad request"
      assert response["code"] == "BAD_REQUEST"
    end

    test "handles {:error, :invalid_params, details}" do
      details = %{field: ["is required"], other: ["must be integer"]}
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :invalid_params, details})

      assert result.status == 400
      response = json_response(result, 400)

      assert response["ok"] == false
      assert response["error"] == "Invalid parameters"
      assert response["code"] == "INVALID_PARAMS"
      assert response["details"]["field"] == ["is required"]
      assert response["details"]["other"] == ["must be integer"]
    end

    test "handles empty invalid_params details" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :invalid_params, %{}})

      assert result.status == 400
      response = json_response(result, 400)

      assert response["details"] == %{}
    end

    test "assigns api_error for bad_request" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :bad_request})

      assert result.assigns.api_error == :bad_request
    end

    test "assigns api_error for invalid_params" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :invalid_params, %{}})

      assert result.assigns.api_error == :invalid_params
    end
  end

  # =============================================================================
  # 422 Validation Errors
  # =============================================================================

  describe "call/2 - 422 Validation Errors" do
    test "handles {:error, :validation_error}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :validation_error})

      assert result.status == 422
      response = json_response(result, 422)

      assert response["ok"] == false
      assert response["error"] == "Validation failed"
      assert response["code"] == "VALIDATION_ERROR"
    end

    test "handles {:error, :validation_error, details}" do
      details = %{name: ["can't be blank"], email: ["is invalid format"]}
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :validation_error, details})

      assert result.status == 422
      response = json_response(result, 422)

      assert response["ok"] == false
      assert response["error"] == "Validation failed"
      assert response["code"] == "VALIDATION_ERROR"
      assert response["details"]["name"] == ["can't be blank"]
      assert response["details"]["email"] == ["is invalid format"]
    end

    test "handles {:error, reason} where reason is binary" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, "Custom error message"})

      assert result.status == 422
      response = json_response(result, 422)

      assert response["ok"] == false
      assert response["error"] == "Custom error message"
      assert response["code"] == "UNPROCESSABLE_ENTITY"
    end

    test "handles empty string error reason" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, ""})

      assert result.status == 422
      response = json_response(result, 422)

      assert response["error"] == ""
    end

    test "assigns api_error for validation_error" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :validation_error})

      assert result.assigns.api_error == :validation_error
    end

    test "assigns api_error for string reason" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, "string error"})

      assert result.assigns.api_error == "string error"
    end
  end

  # =============================================================================
  # Ecto Changeset Errors
  # =============================================================================

  describe "call/2 - Ecto Changeset Errors" do
    test "handles Ecto.Changeset with validation errors" do
      types = %{name: :string, email: :string, age: :integer}

      changeset =
        {%{}, types}
        |> Ecto.Changeset.cast(%{name: "", email: "invalid"}, [:name, :email, :age])
        |> Ecto.Changeset.validate_required([:name, :age])
        |> Ecto.Changeset.validate_format(:email, ~r/@/)

      conn = build_conn()
      result = FallbackController.call(conn, {:error, changeset})

      assert result.status == 422
      response = json_response(result, 422)

      assert response["ok"] == false
      assert response["error"] == "Validation failed"
      assert response["code"] == "VALIDATION_ERROR"
      assert is_map(response["details"])
      assert Map.has_key?(response["details"], "name") or Map.has_key?(response["details"], "age")
    end

    test "handles Ecto.Changeset with multiple errors per field" do
      types = %{password: :string}

      changeset =
        {%{}, types}
        |> Ecto.Changeset.cast(%{password: "a"}, [:password])
        |> Ecto.Changeset.validate_length(:password, min: 8)
        |> Ecto.Changeset.validate_format(:password, ~r/[A-Z]/, message: "must have uppercase")

      conn = build_conn()
      result = FallbackController.call(conn, {:error, changeset})

      assert result.status == 422
      response = json_response(result, 422)

      assert is_list(response["details"]["password"])
    end

    test "handles Ecto.Changeset with interpolated error messages" do
      types = %{count: :integer}

      changeset =
        {%{}, types}
        |> Ecto.Changeset.cast(%{count: 1}, [:count])
        |> Ecto.Changeset.validate_number(:count, greater_than: 10)

      conn = build_conn()
      result = FallbackController.call(conn, {:error, changeset})

      assert result.status == 422
      response = json_response(result, 422)

      # Error message should have %{number} interpolated
      assert is_list(response["details"]["count"])
    end

    test "assigns api_error for changeset" do
      types = %{name: :string}

      changeset =
        {%{}, types}
        |> Ecto.Changeset.cast(%{}, [:name])
        |> Ecto.Changeset.validate_required([:name])

      conn = build_conn()
      result = FallbackController.call(conn, {:error, changeset})

      assert result.assigns.api_error == :validation_error
    end
  end

  # =============================================================================
  # 500 Internal Server Errors
  # =============================================================================

  describe "call/2 - 500 Internal Server Errors" do
    test "handles unknown error atoms" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :some_obscure_error})

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["error"] == "Internal server error"
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "handles nil error reason" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, nil})

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["error"] == "Internal server error"
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "handles map error reason" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, %{some: "data"}})

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["error"] == "Internal server error"
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "handles list error reason" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, [:some, :list]})

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "handles tuple error reason" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, {:nested, :tuple}})

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "assigns api_error for unknown atoms" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :unknown_atom})

      assert result.assigns.api_error == :unknown_atom
    end
  end

  # =============================================================================
  # Malformed Error Tuples
  # =============================================================================

  describe "call/2 - Malformed Error Tuples" do
    test "handles empty error tuple {:error}" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error})

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["error"] == "Internal server error"
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "assigns api_error for empty tuple" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error})

      assert result.assigns.api_error == :malformed_error
    end
  end

  # =============================================================================
  # Unknown Error Formats (catch-all)
  # =============================================================================

  describe "call/2 - Unknown Error Formats" do
    test "handles plain string" do
      conn = build_conn()
      result = FallbackController.call(conn, "plain string error")

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["error"] == "Internal server error"
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "handles integer" do
      conn = build_conn()
      result = FallbackController.call(conn, 42)

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "handles list" do
      conn = build_conn()
      result = FallbackController.call(conn, [1, 2, 3])

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "handles map" do
      conn = build_conn()
      result = FallbackController.call(conn, %{key: "value"})

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "handles nil" do
      conn = build_conn()
      result = FallbackController.call(conn, nil)

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "handles :ok tuple (wrong type)" do
      conn = build_conn()
      result = FallbackController.call(conn, {:ok, "success"})

      assert result.status == 500
      response = json_response(result, 500)

      assert response["ok"] == false
      assert response["code"] == "INTERNAL_ERROR"
    end

    test "assigns api_error for unknown formats" do
      conn = build_conn()
      result = FallbackController.call(conn, "unknown format")

      assert result.assigns.api_error == :unknown_error
    end
  end

  # =============================================================================
  # Response Structure Validation
  # =============================================================================

  describe "response structure" do
    test "all responses include ok field" do
      errors = [
        {:error, :not_found},
        {:error, :unauthorized},
        {:error, :forbidden},
        {:error, :bad_request},
        {:error, :validation_error},
        {:error, :rate_limited},
        {:error, :unknown_error},
        {:error}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        response = Jason.decode!(result.resp_body)

        assert Map.has_key?(response, "ok"), "Missing 'ok' field for #{inspect(error)}"
        assert response["ok"] == false, "Expected ok=false for #{inspect(error)}"
      end
    end

    test "all responses include error message" do
      errors = [
        {:error, :not_found},
        {:error, :unauthorized},
        {:error, :forbidden},
        {:error, :bad_request}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        response = Jason.decode!(result.resp_body)

        assert Map.has_key?(response, "error"), "Missing 'error' field for #{inspect(error)}"
        assert is_binary(response["error"]), "Expected string error for #{inspect(error)}"
      end
    end

    test "all responses include code field" do
      errors = [
        {:error, :not_found},
        {:error, :unauthorized},
        {:error, :forbidden},
        {:error, :bad_request}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        response = Jason.decode!(result.resp_body)

        assert Map.has_key?(response, "code"), "Missing 'code' field for #{inspect(error)}"
        assert is_binary(response["code"]), "Expected string code for #{inspect(error)}"
      end
    end

    test "error codes are SCREAMING_SNAKE_CASE" do
      errors = [
        {:error, :not_found},
        {:error, :unauthorized},
        {:error, :forbidden},
        {:error, :bad_request},
        {:error, :rate_limited}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        response = Jason.decode!(result.resp_body)
        code = response["code"]

        assert code =~ ~r/^[A-Z][A-Z0-9_]*$/,
               "Code '#{code}' is not SCREAMING_SNAKE_CASE for #{inspect(error)}"
      end
    end
  end

  # =============================================================================
  # HTTP Status Code Mapping
  # =============================================================================

  describe "HTTP status code mapping" do
    test "404 for not_found variants" do
      errors = [
        {:error, :not_found},
        {:error, :endpoint_not_found}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        assert result.status == 404, "Expected 404 for #{inspect(error)}, got #{result.status}"
      end
    end

    test "401 for authentication errors" do
      errors = [
        {:error, :unauthorized},
        {:error, :invalid_token},
        {:error, :token_expired},
        {:error, :token_revoked},
        {:error, :missing_token}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        assert result.status == 401, "Expected 401 for #{inspect(error)}, got #{result.status}"
      end
    end

    test "403 for authorization errors" do
      errors = [
        {:error, :forbidden},
        {:error, :insufficient_scope}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        assert result.status == 403, "Expected 403 for #{inspect(error)}, got #{result.status}"
      end
    end

    test "429 for rate limiting" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :rate_limited})
      assert result.status == 429
    end

    test "400 for bad request variants" do
      errors = [
        {:error, :bad_request},
        {:error, :invalid_params, %{}}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        assert result.status == 400, "Expected 400 for #{inspect(error)}, got #{result.status}"
      end
    end

    test "422 for validation errors" do
      errors = [
        {:error, :validation_error},
        {:error, :validation_error, %{}},
        {:error, "string reason"}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        assert result.status == 422, "Expected 422 for #{inspect(error)}, got #{result.status}"
      end
    end

    test "500 for unknown errors" do
      errors = [
        {:error, :unknown_error_type},
        {:error, nil},
        {:error},
        "plain string",
        nil
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        assert result.status == 500, "Expected 500 for #{inspect(error)}, got #{result.status}"
      end
    end
  end

  # =============================================================================
  # Content Type Header
  # =============================================================================

  describe "content-type header" do
    test "all responses have JSON content type" do
      errors = [
        {:error, :not_found},
        {:error, :unauthorized},
        {:error, :forbidden},
        {:error, :bad_request},
        {:error, :rate_limited}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)

        content_types =
          result.resp_headers
          |> Enum.filter(fn {key, _} -> key == "content-type" end)
          |> Enum.map(fn {_, value} -> value end)

        assert Enum.any?(content_types, &String.contains?(&1, "application/json")),
               "Missing JSON content-type for #{inspect(error)}"
      end
    end
  end

  # =============================================================================
  # Hint Field Tests
  # =============================================================================

  describe "hint field" do
    test ":missing_token includes hint" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :missing_token})
      response = json_response(result, 401)

      assert Map.has_key?(response, "hint")
      assert is_binary(response["hint"])
      assert String.contains?(response["hint"], "Authorization")
    end

    test ":rate_limited includes hint" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :rate_limited})
      response = json_response(result, 429)

      assert Map.has_key?(response, "hint")
      assert is_binary(response["hint"])
      assert String.contains?(response["hint"], "retry")
    end

    test "most errors do not include hint" do
      errors = [
        {:error, :not_found},
        {:error, :unauthorized},
        {:error, :forbidden},
        {:error, :bad_request}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        response = Jason.decode!(result.resp_body)

        refute Map.has_key?(response, "hint"),
               "Unexpected hint for #{inspect(error)}"
      end
    end
  end

  # =============================================================================
  # Details Field Tests
  # =============================================================================

  describe "details field" do
    test ":invalid_params includes details" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :invalid_params, %{field: ["error"]}})
      response = json_response(result, 400)

      assert Map.has_key?(response, "details")
      assert is_map(response["details"])
    end

    test ":validation_error with details includes details" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, :validation_error, %{name: ["required"]}})
      response = json_response(result, 422)

      assert Map.has_key?(response, "details")
      assert is_map(response["details"])
    end

    test "Ecto.Changeset includes details" do
      types = %{name: :string}

      changeset =
        {%{}, types}
        |> Ecto.Changeset.cast(%{}, [:name])
        |> Ecto.Changeset.validate_required([:name])

      conn = build_conn()
      result = FallbackController.call(conn, {:error, changeset})
      response = json_response(result, 422)

      assert Map.has_key?(response, "details")
      assert is_map(response["details"])
    end

    test "simple errors do not include details" do
      errors = [
        {:error, :not_found},
        {:error, :unauthorized},
        {:error, :forbidden},
        {:error, :bad_request}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)
        response = Jason.decode!(result.resp_body)

        refute Map.has_key?(response, "details"),
               "Unexpected details for #{inspect(error)}"
      end
    end
  end

  # =============================================================================
  # Edge Cases
  # =============================================================================

  describe "edge cases" do
    test "handles very long error message" do
      long_message = String.duplicate("error ", 1000)
      conn = build_conn()
      result = FallbackController.call(conn, {:error, long_message})

      assert result.status == 422
      response = json_response(result, 422)
      assert response["error"] == long_message
    end

    test "handles unicode in error message" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, "Unicode error: \u00e9\u00e8\u00ea"})

      assert result.status == 422
      response = json_response(result, 422)
      assert String.contains?(response["error"], "Unicode")
    end

    test "handles special characters in error message" do
      conn = build_conn()
      result = FallbackController.call(conn, {:error, "Error with <html> & 'quotes'"})

      assert result.status == 422
      response = json_response(result, 422)
      assert String.contains?(response["error"], "<html>")
    end

    test "handles deeply nested error details" do
      details = %{
        nested: %{
          deeply: %{
            very: %{
              deep: ["error at bottom"]
            }
          }
        }
      }

      conn = build_conn()
      result = FallbackController.call(conn, {:error, :validation_error, details})
      response = json_response(result, 422)

      assert get_in(response["details"], ["nested", "deeply", "very", "deep"]) == [
               "error at bottom"
             ]
    end

    test "handles array in error details" do
      details = %{
        items: [
          %{index: 0, error: "invalid"},
          %{index: 1, error: "missing"}
        ]
      }

      conn = build_conn()
      result = FallbackController.call(conn, {:error, :validation_error, details})
      response = json_response(result, 422)

      assert is_list(response["details"]["items"])
      assert length(response["details"]["items"]) == 2
    end
  end

  # =============================================================================
  # Concurrent Request Handling
  # =============================================================================

  describe "concurrent requests" do
    test "handles multiple concurrent error responses" do
      errors = [
        {:error, :not_found},
        {:error, :unauthorized},
        {:error, :forbidden},
        {:error, :rate_limited},
        {:error, :bad_request}
      ]

      tasks =
        for error <- errors do
          Task.async(fn ->
            conn = build_conn()
            FallbackController.call(conn, error)
          end)
        end

      results = Task.await_many(tasks)

      assert length(results) == length(errors)

      statuses = Enum.map(results, & &1.status)
      assert Enum.sort(statuses) == Enum.sort([404, 401, 403, 429, 400])
    end
  end
end
