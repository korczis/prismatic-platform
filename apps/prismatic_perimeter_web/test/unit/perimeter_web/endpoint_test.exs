defmodule PrismaticPerimeterWeb.EndpointTest do
  use ExUnit.Case, async: true

  describe "module compilation" do
    test "endpoint module is compiled and available" do
      assert Code.ensure_loaded?(PrismaticPerimeterWeb.Endpoint)
    end

    test "endpoint is a Phoenix.Endpoint" do
      assert function_exported?(PrismaticPerimeterWeb.Endpoint, :url, 0)
      assert function_exported?(PrismaticPerimeterWeb.Endpoint, :config, 1)
      assert function_exported?(PrismaticPerimeterWeb.Endpoint, :config, 2)
    end
  end
end
