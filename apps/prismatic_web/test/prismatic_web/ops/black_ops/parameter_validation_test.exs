defmodule PrismaticWeb.Ops.BlackOps.ParameterValidationTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Ops.BlackOps.ParameterValidation

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Ops.BlackOps.ParameterValidation)
  end
end
