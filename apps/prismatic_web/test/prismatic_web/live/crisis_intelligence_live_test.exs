defmodule PrismaticWeb.CrisisIntelligenceLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.CrisisIntelligenceLive - crisis intelligence pipeline dashboard.

  Note: CrisisIntelligenceLive does not have a route in the router, so we test
  the module's structure and callback existence directly.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.CrisisIntelligenceLive

  describe "module structure" do
    test "exports mount/3 callback" do
      assert function_exported?(CrisisIntelligenceLive, :mount, 3)
    end

    test "exports render/1 callback" do
      assert function_exported?(CrisisIntelligenceLive, :render, 1)
    end

    test "exports handle_info/2 for refresh_dashboard" do
      assert function_exported?(CrisisIntelligenceLive, :handle_info, 2)
    end
  end
end
