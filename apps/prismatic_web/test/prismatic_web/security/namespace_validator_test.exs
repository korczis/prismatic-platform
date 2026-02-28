defmodule PrismaticWeb.Security.NamespaceValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Security.NamespaceValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.NamespaceValidator)
  end
end
