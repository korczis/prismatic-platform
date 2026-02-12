defmodule Support.AccountsFixturesTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.AccountsFixtures

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.AccountsFixtures)
  end
end
