defmodule PrismaticCore.Agent.MetadataTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.Agent.Metadata

  setup do
    # Ensure table is cleared before each test
    Metadata.clear()
    :ok
  end

  test "ETS table is always created on startup and is idempotent" do
    assert Metadata.ensure_table!() == :ok
    assert Metadata.ensure_table!() == :ok
    assert :ets.whereis(:agent_metadata) != :undefined
  end

  test "put/get/delete/all/clear operations work as expected" do
    agent_id = "agent-1"
    meta = %{foo: "bar", count: 1}

    assert Metadata.put(agent_id, meta) == :ok
    assert Metadata.get(agent_id) == {:ok, meta}
    assert Enum.any?(Metadata.all(), fn {id, m} -> id == agent_id and m == meta end)

    assert Metadata.delete(agent_id) == :ok
    assert Metadata.get(agent_id) == :error

    assert Metadata.clear() == :ok
    assert Metadata.all() == []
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

  test "logs only once if the table was missing" do
    require Logger
    Logger.configure_backend(:console, metadata: [:test])

    # Remove table if exists
    if :ets.whereis(:agent_metadata) != :undefined do
      :ets.delete(:agent_metadata)
    end

    # Clear the warning flag to allow a fresh test
    Process.delete(:prismatic_agent_metadata_warning_logged)

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert Metadata.ensure_table!() == :ok
      end)

    assert log =~ "Created ETS table :agent_metadata"
    # Second call should not log again
    log2 =
      ExUnit.CaptureLog.capture_log(fn ->
        assert Metadata.ensure_table!() == :ok
      end)

    refute log2 =~ "Created ETS table :agent_metadata"
  end
end
