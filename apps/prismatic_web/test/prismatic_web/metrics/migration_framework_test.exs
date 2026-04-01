defmodule PrismaticWeb.Metrics.MigrationFrameworkTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Metrics.MigrationFramework)
  end
end
