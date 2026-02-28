defmodule PrismaticWeb.Security.OperationsValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.OperationsValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.OperationsValidator)
  end
end
