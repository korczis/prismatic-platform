defmodule PrismaticWeb.Contexts.AgentManagementTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Contexts.AgentManagement)
  end
end
