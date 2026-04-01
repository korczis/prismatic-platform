defmodule PrismaticClaude.SessionContext.EdgeProcessorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticClaude.SessionContext.EdgeProcessor)
  end
end
