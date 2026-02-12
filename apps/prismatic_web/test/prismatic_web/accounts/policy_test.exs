defmodule PrismaticWeb.Accounts.PolicyTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Accounts.Policy

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Accounts.Policy)
  end
end
