defmodule PrismaticWeb.Hawkeye.HomeLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Hawkeye.HomeLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(HomeLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(HomeLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(HomeLive, :render, 1)
    end
  end
end
