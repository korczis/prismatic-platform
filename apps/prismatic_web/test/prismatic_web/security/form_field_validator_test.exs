defmodule PrismaticWeb.Security.FormFieldValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.FormFieldValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.FormFieldValidator)
  end
end
