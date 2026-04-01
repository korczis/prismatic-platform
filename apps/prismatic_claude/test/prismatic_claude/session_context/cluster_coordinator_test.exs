defmodule PrismaticClaude.SessionContext.ClusterCoordinatorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticClaude.SessionContext.ClusterCoordinator)
  end
end
