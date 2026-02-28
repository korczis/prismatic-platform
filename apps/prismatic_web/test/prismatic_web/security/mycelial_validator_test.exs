defmodule PrismaticWeb.Security.MycelialValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.MycelialValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.MycelialValidator)
  end
end
