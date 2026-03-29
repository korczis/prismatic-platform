defmodule PrismaticCrisisIntelligence.ResponseOrchestratorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticCrisisIntelligence.ResponseOrchestrator)
  end
end
