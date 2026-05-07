# TACH:COVERAGE_OK - Smoke test stub; comprehensive coverage deferred to a dedicated effort.
defmodule PrismaticWeb.Live.Tracking.DashboardLiveTest do
  use ExUnit.Case, async: true

  describe "smoke" do
    test "module is defined" do
      assert Code.ensure_loaded?(PrismaticWeb.Live.Tracking.DashboardLive)
    end
  end
end
