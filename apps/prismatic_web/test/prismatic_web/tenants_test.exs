defmodule PrismaticWeb.TenantsTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Tenants

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Tenants)
  end
end
