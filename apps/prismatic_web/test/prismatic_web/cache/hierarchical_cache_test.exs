defmodule PrismaticWeb.Cache.HierarchicalCacheTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Cache.HierarchicalCache)
  end
end
