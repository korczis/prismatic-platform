defmodule PrismaticWeb.Monitoring.RouteDashboardLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Monitoring.RouteDashboardLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(RouteDashboardLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(RouteDashboardLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(RouteDashboardLive, :render, 1)
    end
  end
end
