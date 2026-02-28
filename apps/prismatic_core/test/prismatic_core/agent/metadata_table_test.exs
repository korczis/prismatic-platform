defmodule PrismaticCore.Agent.MetadataTableTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.Agent.Metadata

  setup do
    Metadata.clear()
    :ok
  end

  test "ETS table is always created on startup and is idempotent" do
    assert Metadata.ensure_table!() == :ok
    assert Metadata.ensure_table!() == :ok
    assert :ets.whereis(:agent_metadata) != :undefined
  end

  test "is race-condition safe and idempotent under concurrent ensure_table!" do
    tasks =
      for _ <- 1..10 do
        Task.async(fn -> Metadata.ensure_table!() end)
      end

    results = Enum.map(tasks, &Task.await/1)
    assert Enum.all?(results, &(&1 == :ok))
    assert :ets.whereis(:agent_metadata) != :undefined
  end
end
