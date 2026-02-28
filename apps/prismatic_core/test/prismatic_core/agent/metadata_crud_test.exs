defmodule PrismaticCore.Agent.MetadataCRUDTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.Agent.Metadata

  setup do
    Metadata.clear()
    :ok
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
end
