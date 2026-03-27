defmodule PrismaticWeb.DD.IntakeLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  alias PrismaticWeb.DD.IntakeLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(IntakeLive)
    end

    test "has mount/3 callback" do
      assert function_exported?(IntakeLive, :mount, 3)
    end

    test "has render/1 callback" do
      assert function_exported?(IntakeLive, :render, 1)
    end
  end
end
