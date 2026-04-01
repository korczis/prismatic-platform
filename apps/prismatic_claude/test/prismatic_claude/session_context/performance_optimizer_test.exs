defmodule PrismaticClaude.SessionContext.PerformanceOptimizerTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticClaude.SessionContext.PerformanceOptimizer)
  end
end
