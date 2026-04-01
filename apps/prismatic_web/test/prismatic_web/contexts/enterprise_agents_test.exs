defmodule PrismaticWeb.Contexts.EnterpriseAgentsTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticWeb.Contexts.EnterpriseAgents)
  end
end
