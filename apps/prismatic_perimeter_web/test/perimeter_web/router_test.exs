defmodule PrismaticPerimeterWeb.RouterTest do
  use ExUnit.Case, async: true

  @moduletag :smoke

  describe "router compilation" do
    test "router module is loaded" do
      assert Code.ensure_loaded?(PrismaticPerimeterWeb.Router)
    end

    test "router exposes call/2 (Plug behaviour)" do
      assert function_exported?(PrismaticPerimeterWeb.Router, :call, 2)
      assert function_exported?(PrismaticPerimeterWeb.Router, :init, 1)
    end
  end
end
