defmodule PrismaticWeb.Hawkeye.GDPRDashboardLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Hawkeye.GDPRDashboardLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(GDPRDashboardLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(GDPRDashboardLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(GDPRDashboardLive, :render, 1)
    end
  end
end
