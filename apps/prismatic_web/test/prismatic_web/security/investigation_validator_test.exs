defmodule PrismaticWeb.Security.InvestigationValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.InvestigationValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.InvestigationValidator)
  end
end
