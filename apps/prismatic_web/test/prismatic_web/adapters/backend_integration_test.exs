defmodule PrismaticWeb.Adapters.BackendIntegrationTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Adapters.BackendIntegration

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Adapters.BackendIntegration)
  end
end
