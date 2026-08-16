defmodule PerimeterWeb.EndpointTest do
  use ExUnit.Case, async: true

  # SECURITY (P0) regression: this module's signing_salt was previously a
  # bare hardcoded literal ("PERIMETER_SALT") with no env-var override.
  # PerimeterWeb.Endpoint is currently dead code — PrismaticPerimeter.Application
  # deliberately does NOT start it ("Endpoint is started by
  # prismatic_perimeter_web, NOT here") — but the literal was fixed
  # defensively so it can't become a live vulnerability if ever wired up.
  @source_path Path.expand("../../../lib/perimeter_web/endpoint.ex", __DIR__)

  describe "module compilation" do
    test "endpoint module is compiled and available" do
      assert Code.ensure_loaded?(PerimeterWeb.Endpoint)
    end

    test "endpoint is a Phoenix.Endpoint" do
      # function_exported?/3, unlike Code.ensure_loaded?/1, does NOT load the
      # module first — with ExUnit's randomized test order this test can run
      # before "endpoint module is compiled and available" above loads it,
      # making function_exported?/3 report false for real, exported
      # functions simply because the module was not yet resident.
      Code.ensure_loaded!(PerimeterWeb.Endpoint)

      assert function_exported?(PerimeterWeb.Endpoint, :config, 1)
      assert function_exported?(PerimeterWeb.Endpoint, :config, 2)
      assert function_exported?(PerimeterWeb.Endpoint, :start_link, 1)
    end
  end

  describe "session signing_salt sourcing (regression)" do
    test "signing_salt is read via System.get_env/2, not a bare literal" do
      source = File.read!(@source_path)

      assert source =~ ~r/signing_salt:\s*@session_signing_salt/,
             "expected signing_salt to reference a module attribute sourced from env, not an inline literal"

      assert source =~ ~r/System\.get_env\("PERIMETER_LEGACY_SESSION_SIGNING_SALT"/,
             "expected the salt to be sourced from PERIMETER_LEGACY_SESSION_SIGNING_SALT"
    end

    test "the historical hardcoded literal is only reachable as a documented dev fallback, never bare" do
      source = File.read!(@source_path)

      refute source =~ ~r/signing_salt:\s*"PERIMETER_SALT"/,
             "the historical literal must not be assigned directly to signing_salt anymore"
    end
  end
end
