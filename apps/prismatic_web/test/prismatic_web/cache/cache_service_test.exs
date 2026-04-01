defmodule PrismaticWeb.Cache.CacheServiceTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Cache.CacheService)
  end
end
