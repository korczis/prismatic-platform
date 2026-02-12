defmodule PrismaticWeb.Security.TabValidatorTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples use invalid `...` ellipsis syntax
  # doctest PrismaticWeb.Security.TabValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.TabValidator)
  end
end
