defmodule SparklineWeb.Plugs.JWTContractGuardTest do
  use ExUnit.Case, async: true
  import Plug.Test
  import Plug.Conn

  alias SparklineWeb.Plugs.JWTContractGuard

  describe "JWTContractGuard plug" do
    test "skips non-JWT endpoints" do
      conn = conn(:get, "/api/v1/workspaces")
      result = JWTContractGuard.call(conn, [])

      # Should pass through unchanged for non-JWT endpoints
      assert result.path_info == ["api", "v1", "workspaces"]
      # No callback registered
      assert Map.get(result.private, :before_send, []) == []
    end

    test "registers validation for JWT analyze endpoint" do
      conn = conn(:post, "/api/v1/analyze_jwt")
      result = JWTContractGuard.call(conn, [])

      # Should register before_send callback for JWT endpoints
      assert result.path_info == ["api", "v1", "analyze_jwt"]
      assert length(Map.get(result.private, :before_send, [])) == 1
    end

    test "registers validation for JWT analysis detail endpoint" do
      conn = conn(:get, "/api/v1/analyses/123")
      result = JWTContractGuard.call(conn, [])

      # Should register before_send callback for JWT endpoints
      assert result.path_info == ["api", "v1", "analyses", "123"]
      assert length(Map.get(result.private, :before_send, [])) == 1
    end

    test "validates valid JWT response in non-production" do
      # Mock environment to non-production
      System.put_env("ENVIRONMENT", "test")

      try do
        valid_response = %{
          "meta" => %{"processing_time_ms" => 1234, "input_type" => "text"},
          "analysis" => %{},
          "analysis_traits" => %{},
          "platform_intelligence" => %{},
          "interpretation" => %{},
          "counterfactuals" => %{},
          "counterfactuals_all" => %{},
          "explanations" => %{},
          "debug_available" => false,
          "extensions" => %{}
        }

        conn =
          conn(:post, "/api/v1/analyze_jwt")
          |> put_resp_content_type("application/json")
          |> put_resp_body(Jason.encode!(valid_response))

        # Should pass validation without errors
        result = JWTContractGuard.validate_jwt_response(conn)
        assert result.status != 500
      after
        System.delete_env("ENVIRONMENT")
      end
    end

    test "fails on missing extensions field in non-production" do
      # Mock environment to non-production
      System.put_env("ENVIRONMENT", "test")

      try do
        invalid_response = %{
          "meta" => %{"processing_time_ms" => 1234},
          "analysis" => %{},
          "analysis_traits" => %{},
          "platform_intelligence" => %{},
          "interpretation" => %{},
          "counterfactuals" => %{},
          "counterfactuals_all" => %{},
          "explanations" => %{},
          "debug_available" => false
          # Missing "extensions" field - this should cause failure
        }

        conn =
          conn(:post, "/api/v1/analyze_jwt")
          |> put_resp_content_type("application/json")
          |> put_resp_body(Jason.encode!(invalid_response))

        # Should fail validation with 500 error
        result = JWTContractGuard.validate_jwt_response(conn)
        assert result.status == 500
        assert result.halted == true

        # Check error response
        {:ok, error_body} = Jason.decode(result.resp_body)
        assert error_body["error"] == "JWT Contract Violation"
        assert is_list(error_body["violations"])
      after
        System.delete_env("ENVIRONMENT")
      end
    end

    test "fails on top-level processing_time_ms in non-production" do
      # Mock environment to non-production
      System.put_env("ENVIRONMENT", "test")

      try do
        invalid_response = %{
          "meta" => %{"processing_time_ms" => 1234},
          "analysis" => %{},
          "analysis_traits" => %{},
          "platform_intelligence" => %{},
          "interpretation" => %{},
          "counterfactuals" => %{},
          "counterfactuals_all" => %{},
          "explanations" => %{},
          "debug_available" => false,
          "extensions" => %{},
          # This should not be at top level
          "processing_time_ms" => 1234
        }

        conn =
          conn(:post, "/api/v1/analyze_jwt")
          |> put_resp_content_type("application/json")
          |> put_resp_body(Jason.encode!(invalid_response))

        # Should fail validation
        result = JWTContractGuard.validate_jwt_response(conn)
        assert result.status == 500

        {:ok, error_body} = Jason.decode(result.resp_body)
        violations = error_body["violations"]
        assert Enum.any?(violations, &String.contains?(&1, "processing_time_ms"))
      after
        System.delete_env("ENVIRONMENT")
      end
    end

    test "logs violations but allows response in production" do
      # Mock environment to production
      System.put_env("ENVIRONMENT", "production")

      try do
        invalid_response = %{
          "meta" => %{},
          "analysis" => %{}
          # Intentionally incomplete response to trigger violations
        }

        conn =
          conn(:post, "/api/v1/analyze_jwt")
          |> put_resp_content_type("application/json")
          |> put_resp_body(Jason.encode!(invalid_response))

        # In production, should log but not halt
        result = JWTContractGuard.validate_jwt_response(conn)
        assert result.status != 500
        assert result.halted != true
      after
        System.delete_env("ENVIRONMENT")
      end
    end

    test "skips validation for non-JSON responses" do
      conn =
        conn(:post, "/api/v1/analyze_jwt")
        |> put_resp_content_type("text/html")
        |> put_resp_body("<html>Not JSON</html>")

      # Should skip validation for non-JSON
      result = JWTContractGuard.validate_jwt_response(conn)
      assert result.status != 500
    end
  end

  defp put_resp_body(conn, body) do
    %{conn | resp_body: body}
  end
end
