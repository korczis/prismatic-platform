defmodule Prismatic.Registries.CzechRegistryClientTest do
  use ExUnit.Case, async: true

  alias Prismatic.Registries.CzechRegistryClient

  test "module is loaded" do
    assert Code.ensure_loaded?(CzechRegistryClient)
  end

  test "comprehensive_search/1 is defined" do
    assert function_exported?(CzechRegistryClient, :comprehensive_search, 1)
  end

  test "search_business/1 is defined" do
    assert function_exported?(CzechRegistryClient, :search_business, 1)
  end
end
