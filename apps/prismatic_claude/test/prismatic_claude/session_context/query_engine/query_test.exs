defmodule PrismaticClaude.SessionContext.QueryEngine.QueryTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticClaude.SessionContext.QueryEngine.Query)
  end
end
