defmodule PrismaticApi.Security.ApiKeyManagerTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticApi.Security.ApiKeyManager)
  end
end
