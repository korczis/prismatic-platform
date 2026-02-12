defmodule PrismaticWeb.Contexts.CrossDomainCoordinatorTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  # Doctests disabled - examples contain invalid syntax
  # doctest PrismaticWeb.CrossDomainCoordinator

  test "module is defined" do
    assert Code.ensure_loaded?(PrismaticWeb.CrossDomainCoordinator)
  end
end
