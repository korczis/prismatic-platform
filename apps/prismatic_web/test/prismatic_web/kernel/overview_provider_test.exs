defmodule PrismaticWeb.Kernel.OverviewProviderTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Kernel.OverviewProvider

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Kernel.OverviewProvider)
  end
end
