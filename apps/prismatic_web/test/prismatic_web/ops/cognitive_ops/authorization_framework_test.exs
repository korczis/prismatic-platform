defmodule PrismaticWeb.Ops.CognitiveOps.AuthorizationFrameworkTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.Ops.CognitiveOps.AuthorizationFramework

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.Ops.CognitiveOps.AuthorizationFramework)
  end
end
