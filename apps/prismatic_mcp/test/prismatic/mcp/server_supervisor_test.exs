defmodule Prismatic.MCP.ServerSupervisorTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(Prismatic.MCP.ServerSupervisor)
    end
  end
end
