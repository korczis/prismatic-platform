defmodule PrismaticWeb.Kernel.AgentsProviderTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Kernel.AgentsProvider

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Kernel.AgentsProvider)
  end
end
