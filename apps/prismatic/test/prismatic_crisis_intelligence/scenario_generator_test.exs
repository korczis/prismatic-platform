defmodule PrismaticCrisisIntelligence.ScenarioGeneratorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticCrisisIntelligence.ScenarioGenerator)
  end
end
