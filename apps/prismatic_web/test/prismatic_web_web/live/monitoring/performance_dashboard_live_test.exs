defmodule PrismaticWeb.Monitoring.PerformanceDashboardLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Monitoring.PerformanceDashboardLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PerformanceDashboardLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PerformanceDashboardLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PerformanceDashboardLive, :render, 1)
    end
  end
end
