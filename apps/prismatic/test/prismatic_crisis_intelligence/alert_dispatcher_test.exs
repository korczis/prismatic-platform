defmodule PrismaticCrisisIntelligence.AlertDispatcherTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PrismaticCrisisIntelligence.AlertDispatcher)
  end
end
