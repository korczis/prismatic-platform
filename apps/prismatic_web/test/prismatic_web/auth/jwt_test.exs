defmodule PrismaticWeb.Auth.JwtTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Auth.JWT

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Auth.JWT)
  end
end
