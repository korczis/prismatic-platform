defmodule PerimeterStandalone.DiscoveryTest do
  @moduledoc """
  Integration test for DiscoveryService.

  Tests that the service module exists and has the correct API.
  Network-dependent tests are tagged :network for conditional execution.
  """

  use ExUnit.Case, async: true

  alias PerimeterStandalone.DiscoveryService

  describe "module API" do
    test "DiscoveryService module exists" do
      assert Code.ensure_loaded?(PerimeterStandalone.DiscoveryService)
    end

    test "create_discovery is exported" do
      exports = DiscoveryService.__info__(:functions)
      assert {:create_discovery, 2} in exports
    end

    test "get_discovery/1 is exported" do
      # Default args compile to /2 in beam but function_exported? checks actual arities
      exports = DiscoveryService.__info__(:functions)
      assert {:get_discovery, 1} in exports
    end

    test "list_discoveries is exported" do
      exports = DiscoveryService.__info__(:functions)
      assert {:list_discoveries, 2} in exports
    end
  end
end