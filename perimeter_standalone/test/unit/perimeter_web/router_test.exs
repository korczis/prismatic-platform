defmodule PrismaticPerimeterWeb.RouterTest do
  use ExUnit.Case, async: true

  describe "module compilation" do
    test "router module is compiled and available" do
      assert Code.ensure_loaded?(PrismaticPerimeterWeb.Router)
    end

    test "router uses Phoenix.Router" do
      assert function_exported?(PrismaticPerimeterWeb.Router, :__routes__, 0)
    end

    test "router defines expected routes" do
      routes = PrismaticPerimeterWeb.Router.__routes__()
      paths = Enum.map(routes, & &1.path)

      assert "/health" in paths
      assert "/api/perimeter/docs" in paths
      assert "/api/perimeter/openapi.json" in paths
    end
  end
end
