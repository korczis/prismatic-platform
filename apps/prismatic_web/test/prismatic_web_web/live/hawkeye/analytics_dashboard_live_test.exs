defmodule PrismaticWeb.Hawkeye.AnalyticsDashboardLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Hawkeye.AnalyticsDashboardLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(AnalyticsDashboardLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(AnalyticsDashboardLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(AnalyticsDashboardLive, :render, 1)
    end
  end
end
