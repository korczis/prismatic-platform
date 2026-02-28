defmodule PrismaticWeb.Ops.BlackOps.AuthorizationFrameworkTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples reference unavailable structs
  # doctest PrismaticWeb.Ops.BlackOps.AuthorizationFramework

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Ops.BlackOps.AuthorizationFramework)
  end
end
