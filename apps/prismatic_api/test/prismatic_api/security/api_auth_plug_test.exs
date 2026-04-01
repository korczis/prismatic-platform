defmodule PrismaticApi.Security.ApiAuthPlugTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticApi.Security.ApiAuthPlug)
  end
end
