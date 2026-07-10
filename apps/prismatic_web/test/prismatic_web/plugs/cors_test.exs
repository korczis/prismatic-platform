defmodule PrismaticWeb.Plugs.CorsTest do
  use ExUnit.Case, async: true

  test "cors plug module exists" do
    assert Code.ensure_loaded?(PrismaticWeb.Plugs.Cors)
  end
end
