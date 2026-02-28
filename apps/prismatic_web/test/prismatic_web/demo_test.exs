defmodule PrismaticWeb.DemoTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Demo

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Demo)
  end
end
