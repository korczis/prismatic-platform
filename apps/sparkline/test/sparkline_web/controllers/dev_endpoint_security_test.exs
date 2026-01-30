defmodule SparklineWeb.DevEndpointSecurityTest do
  @moduledoc """
  Security tests for DEV endpoint compile-time guards.

  These tests verify that all DEV-only controllers properly implement
  compile-time guards and cannot be accessed in production.

  ## P0 CRITICAL Security Requirements

  1. All DEV endpoints MUST have compile-time guards
  2. Production builds MUST return 404/403 for DEV endpoints
  3. Security logging MUST be enabled for access attempts
  4. Defense in depth with both compile-time and runtime guards
  """
  use SparklineWeb.ConnCase, async: true

  @moduletag :security

  # Get the absolute path to the sparkline app
  @sparkline_path Path.expand("../../../", __DIR__)

  describe "TestAppController compile-time guard" do
    test "module has compile-time guard pattern" do
      source =
        File.read!(
          Path.join([@sparkline_path, "lib/sparkline_web/controllers/test_app_controller.ex"])
        )

      # Verify compile-time guard pattern exists
      assert String.contains?(source, "Application.compile_env(:sparkline, :dev_routes)")
      assert String.contains?(source, "[SECURITY] Production access attempt")
    end

    test "module has production stub functions" do
      source =
        File.read!(
          Path.join([@sparkline_path, "lib/sparkline_web/controllers/test_app_controller.ex"])
        )

      # Verify production stub exists
      assert String.contains?(source, "def index(conn, _params), do: not_available(conn)")
      assert String.contains?(source, "def analyze(conn, _params), do: not_available(conn)")
      assert String.contains?(source, "def clear(conn, _params), do: not_available(conn)")
    end
  end

  describe "PerimeterTestController compile-time guard" do
    test "module has compile-time guard pattern" do
      source =
        File.read!(
          Path.join([
            @sparkline_path,
            "lib/sparkline_web/controllers/perimeter_test_controller.ex"
          ])
        )

      assert String.contains?(source, "Application.compile_env(:sparkline, :dev_routes)")
      assert String.contains?(source, "[SECURITY] Production access attempt")
    end

    test "module has production stub" do
      source =
        File.read!(
          Path.join([
            @sparkline_path,
            "lib/sparkline_web/controllers/perimeter_test_controller.ex"
          ])
        )

      assert String.contains?(source, "def index(conn, _params) do")
      assert String.contains?(source, "put_status(:not_found)")
    end
  end

  describe "DodoTestController compile-time guard" do
    test "module has compile-time guard pattern" do
      source =
        File.read!(
          Path.join([
            @sparkline_path,
            "lib/sparkline_web/controllers/api/v1/dodo_test_controller.ex"
          ])
        )

      assert String.contains?(source, "Application.compile_env(:sparkline, :dev_routes)")
      assert String.contains?(source, "[SECURITY] Production access attempt")
    end
  end

  describe "BillingSandboxController compile-time guard" do
    test "module has compile-time guard pattern" do
      source =
        File.read!(
          Path.join([
            @sparkline_path,
            "lib/sparkline_web/controllers/api/v1/dev/billing_sandbox_controller.ex"
          ])
        )

      assert String.contains?(source, "Application.compile_env(:sparkline, :dev_routes)")
      assert String.contains?(source, "[SECURITY] Production access attempt")
    end

    test "module has all production stubs" do
      source =
        File.read!(
          Path.join([
            @sparkline_path,
            "lib/sparkline_web/controllers/api/v1/dev/billing_sandbox_controller.ex"
          ])
        )

      # Verify production stubs exist for all actions
      assert String.contains?(
               source,
               "def test_cards(conn, _params), do: production_not_available(conn)"
             )

      assert String.contains?(
               source,
               "def simulate_payment(conn, _params), do: production_not_available(conn)"
             )

      assert String.contains?(
               source,
               "def generate_invoice(conn, _params), do: production_not_available(conn)"
             )

      assert String.contains?(
               source,
               "def simulate_usage(conn, _params), do: production_not_available(conn)"
             )

      assert String.contains?(
               source,
               "def reset_subscription(conn, _params), do: production_not_available(conn)"
             )
    end
  end

  describe "StagingDebugController compile-time guard" do
    test "module has compile-time guard pattern" do
      source =
        File.read!(
          Path.join([
            @sparkline_path,
            "lib/sparkline_web/controllers/staging_debug_controller.ex"
          ])
        )

      assert String.contains?(source, "Application.compile_env(:sparkline, :dev_routes)")
      assert String.contains?(source, "[SECURITY] Production access attempt")
    end

    test "module has all production stubs" do
      source =
        File.read!(
          Path.join([
            @sparkline_path,
            "lib/sparkline_web/controllers/staging_debug_controller.ex"
          ])
        )

      assert String.contains?(
               source,
               "def credit_ledger_debug(conn, _params), do: not_available(conn)"
             )

      assert String.contains?(
               source,
               "def workspace_balance_debug(conn, _params), do: not_available(conn)"
             )

      assert String.contains?(source, "def debug_health(conn, _params), do: not_available(conn)")

      assert String.contains?(
               source,
               "def fair_billing_status(conn, _params), do: not_available(conn)"
             )
    end
  end

  describe "StagingMintController compile-time guard" do
    test "module has compile-time guard pattern" do
      source =
        File.read!(
          Path.join([
            @sparkline_path,
            "lib/sparkline_web/controllers/api/v1/staging_mint_controller.ex"
          ])
        )

      assert String.contains?(source, "Application.compile_env(:sparkline, :dev_routes)")
      assert String.contains?(source, "[SECURITY] Production access attempt")
    end
  end

  describe "Dev.CreditsController compile-time guard" do
    test "module has compile-time guard pattern" do
      source =
        File.read!(
          Path.join([
            @sparkline_path,
            "lib/sparkline_web/controllers/api/v1/dev/credits_controller.ex"
          ])
        )

      assert String.contains?(source, "Application.compile_env(:sparkline, :dev_routes)")
      assert String.contains?(source, "[SECURITY] Production access attempt")
    end
  end

  describe "DevController (existing) compile-time guard" do
    test "module has compile-time guard pattern" do
      source =
        File.read!(
          Path.join([@sparkline_path, "lib/sparkline_web/controllers/api/v1/dev_controller.ex"])
        )

      assert String.contains?(source, "Application.compile_env(:sparkline, :dev_routes)")
    end
  end

  describe "DevUIController (existing) compile-time guard" do
    test "module has compile-time guard pattern" do
      source =
        File.read!(
          Path.join([@sparkline_path, "lib/sparkline_web/controllers/dev_ui_controller.ex"])
        )

      assert String.contains?(source, "Application.compile_env(:sparkline, :dev_routes)")
    end
  end

  describe "security logging patterns" do
    test "all guarded controllers log security warnings" do
      controllers = [
        "lib/sparkline_web/controllers/test_app_controller.ex",
        "lib/sparkline_web/controllers/perimeter_test_controller.ex",
        "lib/sparkline_web/controllers/api/v1/dodo_test_controller.ex",
        "lib/sparkline_web/controllers/api/v1/dev/billing_sandbox_controller.ex",
        "lib/sparkline_web/controllers/staging_debug_controller.ex",
        "lib/sparkline_web/controllers/api/v1/staging_mint_controller.ex",
        "lib/sparkline_web/controllers/api/v1/dev/credits_controller.ex"
      ]

      for path <- controllers do
        full_path = Path.join([@sparkline_path, path])
        source = File.read!(full_path)

        assert String.contains?(source, "Logger.warning"),
               "#{path} should contain security logging"

        assert String.contains?(source, "[SECURITY]"),
               "#{path} should have [SECURITY] log prefix"
      end
    end
  end

  describe "compile-time guard consistency" do
    test "all dev controllers use same guard pattern" do
      controllers = [
        "lib/sparkline_web/controllers/test_app_controller.ex",
        "lib/sparkline_web/controllers/perimeter_test_controller.ex",
        "lib/sparkline_web/controllers/api/v1/dodo_test_controller.ex",
        "lib/sparkline_web/controllers/api/v1/dev/billing_sandbox_controller.ex",
        "lib/sparkline_web/controllers/staging_debug_controller.ex",
        "lib/sparkline_web/controllers/api/v1/staging_mint_controller.ex",
        "lib/sparkline_web/controllers/api/v1/dev/credits_controller.ex"
      ]

      for path <- controllers do
        full_path = Path.join([@sparkline_path, path])
        source = File.read!(full_path)
        # All should use the dev_routes compile-time check
        assert String.contains?(source, "if Application.compile_env(:sparkline, :dev_routes)"),
               "#{path} should use if Application.compile_env(:sparkline, :dev_routes) guard"
      end
    end
  end
end
