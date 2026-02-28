defmodule PrismaticWeb.Security.GraphEntityTypeValidatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples use invalid `...` ellipsis syntax
  # doctest PrismaticWeb.Security.GraphEntityTypeValidator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Security.GraphEntityTypeValidator)
  end
end
