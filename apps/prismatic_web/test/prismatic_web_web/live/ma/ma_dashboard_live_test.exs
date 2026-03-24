defmodule PrismaticWeb.MA.MADashboardLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.MA.MADashboardLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(PrismaticWeb.MA.MADashboardLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(PrismaticWeb.MA.MADashboardLive, :render, 1)
    end
  end
end
