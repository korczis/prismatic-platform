defmodule PrismaticHawkeyeWeb.EndpointTest do
  @moduledoc """
  Regression coverage for the P0 fix to `PrismaticHawkeyeWeb.Endpoint`'s
  session `signing_salt`.

  Previously the salt was a bare hardcoded literal ("hawkeye_salt") with no
  env-var override at all — reachable in prod, letting anyone with repo
  read access forge session cookies for the visitor-intelligence dashboard.
  It is now read from HAWKEYE_SESSION_SIGNING_SALT via `System.get_env/2`
  at compile time (dev fallback only), matching the established pattern
  used by PrismaticWeb.Endpoint / SparklineWeb.Endpoint / PrismaticPerimeterWeb.Endpoint.
  """

  use ExUnit.Case, async: true

  @source_path Path.expand("../../lib/prismatic_hawkeye_web/endpoint.ex", __DIR__)

  describe "module compilation" do
    test "endpoint module is compiled and available" do
      assert Code.ensure_loaded?(PrismaticHawkeyeWeb.Endpoint)
    end

    test "endpoint is a Phoenix.Endpoint" do
      # function_exported?/3, unlike Code.ensure_loaded?/1, does NOT load the
      # module first — with ExUnit's randomized test order this test can run
      # before "endpoint module is compiled and available" above loads it,
      # making function_exported?/3 report false for real, exported
      # functions simply because the module was not yet resident.
      Code.ensure_loaded!(PrismaticHawkeyeWeb.Endpoint)

      assert function_exported?(PrismaticHawkeyeWeb.Endpoint, :config, 1)
      assert function_exported?(PrismaticHawkeyeWeb.Endpoint, :config, 2)
      assert function_exported?(PrismaticHawkeyeWeb.Endpoint, :start_link, 1)
    end
  end

  # These are static-analysis-style guards, not behavioral tests: they
  # verify the SOURCE references an env var (source-shape regression
  # against reintroducing the literal), not that the compiled salt value
  # actually changes at runtime when the env var changes. It can't be a
  # true runtime test without a fresh compile per test case, since
  # System.get_env/2 here runs once, at compile time, into a module
  # attribute (see the SECURITY comment above @session_signing_salt for why
  # a stronger runtime-resolved pattern was not adopted).
  describe "session signing_salt sourcing (regression)" do
    test "signing_salt is read via System.get_env/2, not a bare literal" do
      source = File.read!(@source_path)

      assert source =~ ~r/signing_salt:\s*@session_signing_salt/,
             "expected signing_salt to reference a module attribute sourced from env, not an inline literal"

      assert source =~ ~r/System\.get_env\("HAWKEYE_SESSION_SIGNING_SALT"/,
             "expected the salt to be sourced from HAWKEYE_SESSION_SIGNING_SALT"
    end

    test "the historical hardcoded literal is only reachable as a documented dev fallback, never bare" do
      source = File.read!(@source_path)

      refute source =~ ~r/signing_salt:\s*"hawkeye_salt"/,
             "the historical literal must not be assigned directly to signing_salt anymore"
    end
  end
end
