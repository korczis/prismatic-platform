defmodule PrismaticApi.Security.ApiHardeningTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticApi.Security.ApiHardening)
  end
end
