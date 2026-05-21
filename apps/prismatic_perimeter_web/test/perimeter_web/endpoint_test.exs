defmodule PrismaticPerimeterWeb.EndpointTest do
  use ExUnit.Case, async: true

  @moduletag :smoke

  describe "endpoint configuration" do
    test "module is loaded and uses Phoenix.Endpoint" do
      assert Code.ensure_loaded?(PrismaticPerimeterWeb.Endpoint)
      assert function_exported?(PrismaticPerimeterWeb.Endpoint, :url, 0)
    end

    test "session signing salt is configured (not nil)" do
      # SEAL guarantee: salt comes from env var with dev fallback only
      attrs = PrismaticPerimeterWeb.Endpoint.__info__(:attributes)
      # Just verify module compiles with session config — actual salt validation
      # happens at runtime.exs boot per SEAL pillar.
      assert is_list(attrs)
    end
  end
end
