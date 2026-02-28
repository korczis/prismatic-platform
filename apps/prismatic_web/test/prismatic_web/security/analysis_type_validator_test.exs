defmodule PrismaticWeb.Security.AnalysisTypeValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.AnalysisTypeValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.AnalysisTypeValidator)
  end
end
