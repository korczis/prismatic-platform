defmodule PrismaticWeb.CzechLegal.CacheManagerTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.CzechLegal.CacheManager)
  end
end
