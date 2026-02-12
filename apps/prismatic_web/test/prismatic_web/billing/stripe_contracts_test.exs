defmodule PrismaticWeb.Billing.StripeContractsTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Billing.StripeContracts

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Billing.StripeContracts)
  end
end
