defmodule PrismaticClaude.SessionContext.DistributedProcessorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticClaude.SessionContext.DistributedProcessor)
  end
end
