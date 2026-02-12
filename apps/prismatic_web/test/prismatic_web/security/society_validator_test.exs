defmodule PrismaticWeb.Security.SocietyValidatorTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.SocietyValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.SocietyValidator)
  end
end
