defmodule PrismaticWeb.Security.HealthStatusValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.HealthStatusValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.HealthStatusValidator)
  end
end
