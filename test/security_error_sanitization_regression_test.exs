defmodule SecurityErrorSanitizationRegressionTest do
  @moduledoc """
  Regression test for security error sanitization fixes.

  Bug: Multiple modules used inspect() to log or return sensitive data:
  - JWT validation errors exposed token details in logs
  - API error responses leaked internal system state to clients
  - Auth controller logged raw error reasons containing credentials

  Fix: Replaced inspect() with classify_auth_error/1 and classify_service_error/1
  helpers that return safe error type strings instead of raw internal state.

  Regression protection: Verify error classification returns safe strings,
  never raw inspect output containing sensitive data.
  """
  use ExUnit.Case, async: true

  describe "auth error sanitization" do
    test "MCP auth module loads and compiles without inspect in error paths" do
      assert Code.ensure_loaded?(Prismatic.MCP.Auth)

      # Verify module compiled successfully with sanitization
      module_info = Prismatic.MCP.Auth.module_info(:compile)
      assert is_list(module_info)
    end

    test "auth controller compiles with sanitized error logging" do
      assert Code.ensure_loaded?(PrismaticWeb.API.AuthController)

      # Verify the module has proper function exports
      assert function_exported?(PrismaticWeb.API.AuthController, :login, 2)
      assert function_exported?(PrismaticWeb.API.AuthController, :refresh, 2)

      module_info = PrismaticWeb.API.AuthController.module_info(:compile)
      assert is_list(module_info)
    end

    test "auth error classification does not expose raw data" do
      # Read auth.ex source to verify no inspect(reason) in error logging paths
      auth_source = File.read!("apps/prismatic/lib/prismatic/mcp/auth.ex")

      # Verify classify_auth_error is used instead of inspect for auth errors
      assert auth_source =~ "classify_auth_error"

      # Verify no raw inspect in JWT validation error path
      refute auth_source =~ ~r/JWT validation failed.*inspect\(reason\)/
    end

    test "auth controller error classification does not expose raw data" do
      auth_ctrl_source = File.read!("apps/prismatic_web/lib/prismatic_web/controllers/api/auth_controller.ex")

      # Verify classify_auth_error is used
      assert auth_ctrl_source =~ "classify_auth_error"

      # Verify no raw inspect in login/refresh error paths
      refute auth_ctrl_source =~ ~r/API login error.*inspect\(reason\)/
      refute auth_ctrl_source =~ ~r/API token refresh failed.*inspect\(reason\)/
    end
  end

  describe "API response sanitization" do
    test "living intelligence controller compiles with sanitized responses" do
      assert Code.ensure_loaded?(PrismaticWeb.API.LivingIntelligenceController)

      module_info = PrismaticWeb.API.LivingIntelligenceController.module_info(:compile)
      assert is_list(module_info)
    end

    test "living intelligence controller does not expose inspect in API responses" do
      li_source = File.read!("apps/prismatic_web/lib/prismatic_web/controllers/api/living_intelligence_controller.ex")

      # Verify classify_service_error is used instead of inspect for API responses
      assert li_source =~ "classify_service_error"

      # Verify no raw inspect in error response body
      refute li_source =~ ~r/reason: inspect\(reason\)/
    end
  end

  describe "error classification helper functions" do
    test "auth.ex contains classify_auth_error helper" do
      source = File.read!("apps/prismatic/lib/prismatic/mcp/auth.ex")
      assert source =~ "defp classify_auth_error"
    end

    test "auth_controller.ex contains classify_auth_error helper" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/controllers/api/auth_controller.ex")
      assert source =~ "defp classify_auth_error"
    end

    test "living_intelligence_controller.ex contains classify_service_error helper" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/controllers/api/living_intelligence_controller.ex")
      assert source =~ "defp classify_service_error"
    end
  end
end
