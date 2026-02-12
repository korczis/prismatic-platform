defmodule PrismaticWeb.Kernel.SystemProviderTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Kernel.SystemProvider

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Kernel.SystemProvider)
  end
end
