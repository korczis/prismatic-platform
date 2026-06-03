defmodule PrismaticWeb.Plugs.CorsTest do
  use ExUnit.Case, async: true

  test "cors plug module exists" do
    assert PrismaticWeb.Plugs.Cors
  end
end
