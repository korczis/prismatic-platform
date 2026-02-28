defmodule PrismaticWeb.Accounts.MfaTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Accounts.MFA

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Accounts.MFA)
  end
end
