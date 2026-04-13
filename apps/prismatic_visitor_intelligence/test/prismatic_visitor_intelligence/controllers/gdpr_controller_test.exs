# TACH:GENERATED - Test coverage for gdpr_controller.ex
defmodule PrismaticVisitorIntelligence.Controllers.GdprControllerTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  describe "valid_admin_token?/1" do
    test "uses constant-time comparison for admin token" do
      # Regression test: timing attack fix (== → Plug.Crypto.secure_compare)
      source = File.read!("lib/prismatic_visitor_intelligence/controllers/gdpr_controller.ex")
      assert source =~ "Plug.Crypto.secure_compare"
      refute source =~ ~r/token\s*==\s*admin_token/
    end
  end
end
