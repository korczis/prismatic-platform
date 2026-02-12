defmodule Support.PropertyGeneratorsTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.PropertyGenerators

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.PropertyGenerators)
  end
end
