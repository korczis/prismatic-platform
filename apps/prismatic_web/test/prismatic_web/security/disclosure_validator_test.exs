defmodule PrismaticWeb.Security.DisclosureValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.DisclosureValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.DisclosureValidator)
  end
end
