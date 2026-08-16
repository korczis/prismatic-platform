defmodule PrismaticIrPvmWebWeb.EndpointTest do
  @moduledoc """
  Regression coverage for the P0 fix to `PrismaticIrPvmWebWeb.Endpoint`'s
  session `signing_salt`.

  Previously the salt was a bare hardcoded literal ("emergency_fix") with
  no env-var override at all — reachable in prod (this endpoint is started
  unconditionally by `PrismaticIrPvmWeb.Application`), letting anyone with
  repo read access forge session cookies. It is now read from
  IR_PVM_WEB_SESSION_SIGNING_SALT via `System.get_env/2` at compile time
  (dev fallback only), matching the established pattern used by
  PrismaticWeb.Endpoint / SparklineWeb.Endpoint / PrismaticPerimeterWeb.Endpoint.
  """

  use ExUnit.Case, async: true

  @source_path Path.expand("../../lib/prismatic_ir_pvm_web_web/endpoint.ex", __DIR__)

  describe "module compilation" do
    test "endpoint module is compiled and available" do
      assert Code.ensure_loaded?(PrismaticIrPvmWebWeb.Endpoint)
    end

    test "endpoint is a Phoenix.Endpoint" do
      # function_exported?/3, unlike Code.ensure_loaded?/1, does NOT load the
      # module first — with ExUnit's randomized test order this test can run
      # before "endpoint module is compiled and available" above loads it,
      # making function_exported?/3 report false for real, exported
      # functions simply because the module was not yet resident.
      Code.ensure_loaded!(PrismaticIrPvmWebWeb.Endpoint)

      assert function_exported?(PrismaticIrPvmWebWeb.Endpoint, :config, 1)
      assert function_exported?(PrismaticIrPvmWebWeb.Endpoint, :config, 2)
      assert function_exported?(PrismaticIrPvmWebWeb.Endpoint, :start_link, 1)
    end
  end

  # These are static-analysis-style guards, not behavioral tests: they
  # verify the SOURCE references an env var (source-shape regression
  # against reintroducing the literal), not that the compiled salt value
  # actually changes at runtime when the env var changes. It can't be a
  # true runtime test without a fresh compile per test case, since
  # System.get_env/2 here runs once, at compile time (see the SECURITY
  # comment above the Plug.Session call for why a stronger runtime-resolved
  # pattern was not adopted).
  describe "session signing_salt sourcing (regression)" do
    test "signing_salt is read via System.get_env/2, not a bare literal" do
      source = File.read!(@source_path)

      assert source =~ ~r/System\.get_env\("IR_PVM_WEB_SESSION_SIGNING_SALT"/,
             "expected the salt to be sourced from IR_PVM_WEB_SESSION_SIGNING_SALT"
    end

    test "the historical literal is only reachable as a documented dev fallback argument, never a bare assignment" do
      source = File.read!(@source_path)

      refute source =~ ~r/signing_salt:\s*"emergency_fix"\s*\n/,
             "the historical literal must not be assigned directly to signing_salt anymore"

      assert source =~ ~r/signing_salt:\s*System\.get_env\(/
    end
  end
end
