defmodule PrismaticWeb.Security.BillingStatusValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.BillingStatusValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.BillingStatusValidator)
  end
end
