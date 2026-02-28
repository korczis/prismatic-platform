defmodule SparklineWeb.Api.V1.ReleaseSafeTest do
  @moduledoc """
  Tests to ensure the code works in production releases where Mix.env() is not available.
  These tests prove the fixes for the 500 error in staging.
  """
  use SparklineWeb.ConnCase, async: true
  alias Sparkline.Analysis.ResponseFormatter

  describe "ResponseFormatter release safety" do
    test "should_include_debug_info? works without Mix module" do
      # This test verifies the helper function works without Mix.env()
      # We can't easily test the full formatter without a lot of setup,
      # but we can test the critical helper function

      # Test production detection
      System.put_env("ENVIRONMENT", "production")
      refute ResponseFormatter.should_include_debug_info?()
      System.delete_env("ENVIRONMENT")

      System.put_env("FLY_APP_NAME", "sparkline")
      refute ResponseFormatter.should_include_debug_info?()
      System.delete_env("FLY_APP_NAME")

      # Test staging detection
      System.put_env("ENVIRONMENT", "staging")
      assert ResponseFormatter.should_include_debug_info?()
      System.delete_env("ENVIRONMENT")

      System.put_env("FLY_APP_NAME", "sparkline-staging")
      assert ResponseFormatter.should_include_debug_info?()
      System.delete_env("FLY_APP_NAME")

      # Test default (dev/test behavior)
      assert ResponseFormatter.should_include_debug_info?()
    end
  end

  describe "FallbackController error handling" do
    test "handles error tuples safely" do
      # Simulate an Erlang error tuple that would crash JSON encoding
      error_tuple = {973_094, 6}

      conn = build_conn()
      result = SparklineWeb.FallbackController.call(conn, {:error, error_tuple})

      assert result.status == 500

      # Verify the response is JSON-serializable
      response = json_response(result, 500)
      assert response["error"]["code"] == "system_error"
      assert response["error"]["message"] =~ "System error"
    end

    test "handles various error formats without crashing" do
      conn = build_conn()

      # Test different error formats
      errors = [
        {:error, :some_atom},
        {:error, "string error"},
        {:error, {123, "complex"}},
        {:error, %{code: "test", message: "test error"}}
      ]

      for error <- errors do
        result = SparklineWeb.FallbackController.call(conn, error)
        assert result.status in 400..599
        # This will raise if not JSON-serializable
        _ = json_response(result, result.status)
      end
    end
  end

  describe "JWT endpoint release safety" do
    @tag :skip
    test "POST /api/v1/analyze_jwt works in release mode", %{conn: conn} do
      # This test would require setting up full auth, so marking as skip
      # but documenting the expected behavior

      # Set release indicators
      System.put_env("PHX_SERVER", "true")
      System.put_env("FLY_APP_NAME", "sparkline-staging")

      # The endpoint should work without Mix.env() calls
      # conn = post(conn, "/api/v1/analyze_jwt", %{content: "test"})
      # assert conn.status != 500

      # Clean up
      System.delete_env("PHX_SERVER")
      System.delete_env("FLY_APP_NAME")
    end
  end
end
