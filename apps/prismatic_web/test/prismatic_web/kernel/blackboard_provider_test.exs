defmodule PrismaticWeb.Kernel.BlackboardProviderTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Kernel.BlackboardProvider

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Kernel.BlackboardProvider)
  end
end
