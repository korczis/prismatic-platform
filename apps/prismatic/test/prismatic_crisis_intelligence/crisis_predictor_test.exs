defmodule PrismaticCrisisIntelligence.CrisisPredictorTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticCrisisIntelligence.CrisisPredictor)
  end
end
