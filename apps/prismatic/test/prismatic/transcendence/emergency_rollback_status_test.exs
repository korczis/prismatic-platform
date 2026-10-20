defmodule Prismatic.Transcendence.EmergencyRollbackStatusTest do
  @moduledoc """
  Status, safety and health reads of EmergencyRollback with and without its
  checkpoint store.

  REGRESSION (#2110): `get_emergency_status/0` read the last checkpoint with a
  bare `:ets.tab2list/1`, so without a checkpoint store it raised ArgumentError
  instead of reporting no checkpoint; the restoration cache size now reads as
  nil (not measured) rather than 0 when the cache table does not exist.

  `:emergency_checkpoints` and `:restoration_cache` are named tables shared with
  EmergencyRecovery. This module is synchronous, so no other test is using them
  while the setup removes leftover copies.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Transcendence.EmergencyRollback

  @tables [:emergency_checkpoints, :restoration_cache]

  setup do
    Enum.each(@tables, fn table ->
      if :ets.whereis(table) != :undefined, do: :ets.delete(table)
    end)

    :ok
  end

  test "without a checkpoint store: no checkpoint, unmeasured cache, emergency" do
    status = EmergencyRollback.get_emergency_status()

    assert status.active_checkpoints == 0
    assert status.last_checkpoint == nil
    assert status.restoration_cache_size == nil

    assert EmergencyRollback.assess_safety(make_ref(), %{}) == :emergency
    assert {:unhealthy, _reason} = EmergencyRollback.health_check(%{})
  end

  test "with a checkpoint store: counted checkpoints, latest one and a measured cache" do
    :ets.new(:emergency_checkpoints, [:set, :named_table, :public])
    :ets.new(:restoration_cache, [:set, :named_table, :public])

    for {id, offset} <- [{"cp-1", 0}, {"cp-2", 10}, {"cp-3", 20}] do
      timestamp = DateTime.add(~U[2026-10-20 00:00:00Z], offset, :second)
      :ets.insert(:emergency_checkpoints, {id, %{id: id, timestamp: timestamp}})
    end

    status = EmergencyRollback.get_emergency_status()

    assert status.active_checkpoints == 3
    assert %{id: "cp-3"} = status.last_checkpoint
    assert is_integer(status.restoration_cache_size)
    refute EmergencyRollback.assess_safety(make_ref(), %{}) == :emergency
  end
end
