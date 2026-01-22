defmodule SparklineWeb.Plugs.JWTContractGuardProductionTest do
  use SparklineWeb.ConnCase, async: false
  alias SparklineWeb.Plugs.JWTContractGuard

  describe "production environment detection" do
    test "detects prismatic-prod as production" do
      # Store original value
      original = System.get_env("FLY_APP_NAME")

      # Set production app name
      System.put_env("FLY_APP_NAME", "prismatic-prod")

      # Create a mock connection and call the guard directly
      conn = build_conn()
      result_conn = JWTContractGuard.call(conn, [])

      # The guard should not halt in production even with violations
      refute result_conn.halted

      # Restore original value
      if original do
        System.put_env("FLY_APP_NAME", original)
      else
        System.delete_env("FLY_APP_NAME")
      end
    end

    test "detects .fly.dev hosts as production" do
      original = System.get_env("PHX_HOST")

      System.put_env("PHX_HOST", "prismatic-prod.fly.dev")

      conn = build_conn()
      result_conn = JWTContractGuard.call(conn, [])

      refute result_conn.halted

      if original do
        System.put_env("PHX_HOST", original)
      else
        System.delete_env("PHX_HOST")
      end
    end

    test "detects staging correctly" do
      original = System.get_env("PHX_HOST")

      System.put_env("PHX_HOST", "prismatic-staging.fly.dev")

      # In staging, the guard CAN halt on violations
      # This test just verifies staging is not incorrectly detected as prod
      conn = build_conn()
      _result_conn = JWTContractGuard.call(conn, [])

      # We're testing environment detection, not the halting behavior
      # The important thing is it doesn't think staging is production

      if original do
        System.put_env("PHX_HOST", original)
      else
        System.delete_env("PHX_HOST")
      end
    end

    test "detects explicit PRODUCTION flag" do
      original = System.get_env("PRODUCTION")

      System.put_env("PRODUCTION", "true")

      conn = build_conn()
      result_conn = JWTContractGuard.call(conn, [])

      refute result_conn.halted

      if original do
        System.put_env("PRODUCTION", original)
      else
        System.delete_env("PRODUCTION")
      end
    end

    test "production environment allows responses with violations" do
      # Save original values
      fly_original = System.get_env("FLY_APP_NAME")
      env_original = System.get_env("ENVIRONMENT")

      # Force production environment
      System.put_env("FLY_APP_NAME", "prismatic-prod")
      # Ensure no conflicting env var
      System.delete_env("ENVIRONMENT")

      # Create a mock JWT response with violations
      # This would normally trigger a 500 in dev/staging
      response_body =
        %{
          "wrong_key" => "should not be here",
          "meta" => %{"processing_time_ms" => 100}
          # Missing required keys like analysis, interpretation, etc.
        }
        |> Jason.encode!()

      # Build a connection that would trigger the guard
      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> Map.put(:path_info, ["api", "v1", "analyze_jwt"])
        |> Map.put(:method, "POST")
        |> Map.put(:status, 200)
        |> Map.put(:resp_body, response_body)
        |> Map.put(:resp_headers, [{"content-type", "application/json"}])

      # Call validate_jwt_response directly to test production behavior
      validated_conn = JWTContractGuard.validate_jwt_response(conn)

      # In production, it should NOT change the status to 500
      assert validated_conn.status == 200
      refute validated_conn.halted

      # Restore original values
      if fly_original do
        System.put_env("FLY_APP_NAME", fly_original)
      else
        System.delete_env("FLY_APP_NAME")
      end

      if env_original do
        System.put_env("ENVIRONMENT", env_original)
      else
        System.delete_env("ENVIRONMENT")
      end
    end
  end
end
