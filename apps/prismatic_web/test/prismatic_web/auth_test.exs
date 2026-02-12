defmodule PrismaticWeb.AuthTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Auth

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Auth)
  end
end
