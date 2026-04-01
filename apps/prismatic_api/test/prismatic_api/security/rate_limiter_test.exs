defmodule PrismaticApi.Security.RateLimiterTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticApi.Security.RateLimiter)
  end
end
