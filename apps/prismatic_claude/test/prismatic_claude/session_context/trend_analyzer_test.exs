defmodule PrismaticClaude.SessionContext.TrendAnalyzerTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticClaude.SessionContext.TrendAnalyzer)
  end
end
