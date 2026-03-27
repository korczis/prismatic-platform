defmodule PrismaticWeb.Admin.LLMCostDashboardLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Admin.LLMCostDashboardLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(LLMCostDashboardLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(LLMCostDashboardLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(LLMCostDashboardLive, :render, 1)
    end
  end
end
