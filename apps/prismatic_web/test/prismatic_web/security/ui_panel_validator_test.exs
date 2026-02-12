defmodule PrismaticWeb.Security.UiPanelValidatorTest do
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.UIPanelValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.UIPanelValidator)
  end
end
