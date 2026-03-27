defmodule PrismaticWeb.Investigations.DashboardLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Investigations.DashboardLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(DashboardLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(DashboardLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(DashboardLive, :render, 1)
    end
  end
end
