defmodule PrismaticWeb.Security.EnhancedSecurityDashboardLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Security.EnhancedSecurityDashboardLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(EnhancedSecurityDashboardLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(EnhancedSecurityDashboardLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(EnhancedSecurityDashboardLive, :render, 1)
    end
  end
end
