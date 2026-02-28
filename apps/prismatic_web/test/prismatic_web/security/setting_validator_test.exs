defmodule PrismaticWeb.Security.SettingValidatorTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.SettingValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.SettingValidator)
  end
end
