defmodule PrismaticApi.Security.RateLimitBackendTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticApi.Security.RateLimitBackend)
  end
end
