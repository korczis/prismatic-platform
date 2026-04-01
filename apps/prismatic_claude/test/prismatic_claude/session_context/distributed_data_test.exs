defmodule PrismaticClaude.SessionContext.DistributedDataTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticClaude.SessionContext.DistributedData)
  end
end
