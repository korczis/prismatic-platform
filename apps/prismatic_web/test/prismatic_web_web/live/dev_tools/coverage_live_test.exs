defmodule PrismaticWeb.DevTools.CoverageLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.DevTools.CoverageLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(CoverageLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(CoverageLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(CoverageLive, :render, 1)
    end
  end
end
