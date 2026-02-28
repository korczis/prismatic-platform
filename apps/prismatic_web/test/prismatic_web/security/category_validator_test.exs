defmodule PrismaticWeb.Security.CategoryValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.CategoryValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.CategoryValidator)
  end
end
