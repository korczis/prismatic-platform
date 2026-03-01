defmodule PerimeterWeb.EndpointTest do
  use ExUnit.Case, async: true

  describe "module compilation" do
    test "endpoint module is compiled and available" do
      assert Code.ensure_loaded?(PerimeterWeb.Endpoint)
    end

    test "endpoint is a Phoenix.Endpoint" do
      assert function_exported?(PerimeterWeb.Endpoint, :config, 1)
      assert function_exported?(PerimeterWeb.Endpoint, :config, 2)
      assert function_exported?(PerimeterWeb.Endpoint, :start_link, 1)
    end
  end
end
