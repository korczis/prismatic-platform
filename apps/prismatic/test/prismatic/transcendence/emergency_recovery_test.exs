defmodule Prismatic.Transcendence.EmergencyRecoveryTest do
  @moduledoc """
  Recovery readiness of the emergency recovery safety module: checkpoint
  counting, status, safety assessment, health and restore failures.

  REGRESSION (#2110): `count_active_checkpoints/0` was
  `:ets.info(:emergency_checkpoints, :size) || 0`. Without a checkpoint table
  that returns `:undefined` (truthy, so `||` never fires), `:undefined == 0` is
  false and `:undefined < 3` is false, so a node with no recovery point at all
  was assessed `:safe`.

  `:emergency_checkpoints` and `:restoration_cache` are named tables shared with
  `EmergencyRollback`. This module is synchronous, so no other test is using
  them while the setup removes leftover copies.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Transcendence.EmergencyRecovery

  @tables [:emergency_checkpoints, :restoration_cache]

  setup do
    Enum.each(@tables, fn table ->
      if :ets.whereis(table) != :undefined, do: :ets.delete(table)
    end)

    assert Enum.all?(@tables, &(:ets.whereis(&1) == :undefined))
    :ok
  end

  describe "without a checkpoint store" do
    test "assess_safety/2 is :emergency, not :safe" do
      assert EmergencyRecovery.assess_safety(make_ref(), %{}) == :emergency
    end

    test "health_check/1 is unhealthy" do
      assert {:unhealthy, reason} = EmergencyRecovery.health_check(%{})
      assert reason =~ "No emergency checkpoints"
    end

    test "get_emergency_status/0 reports no checkpoints and an unmeasured cache" do
      status = EmergencyRecovery.get_emergency_status()

      assert status.active_checkpoints == 0
      assert status.restoration_cache_size == nil
    end

    test "emergency_restore/1 of an unknown checkpoint fails instead of restoring" do
      assert {:error, {:restoration_exception, _exception}} =
               EmergencyRecovery.emergency_restore("no-such-checkpoint")
    end
  end

  describe "an initialized recovery system" do
    setup do
      assert {:ok, recovery_ref} =
               EmergencyRecovery.initialize_emergency_system(auto_recovery: false)

      {:ok, recovery_ref: recovery_ref}
    end

    test "creates the checkpoint store, empty, with a measured cache" do
      status = EmergencyRecovery.get_emergency_status()

      assert status.active_checkpoints == 0
      assert is_integer(status.restoration_cache_size)
    end

    test "assess_safety/2 counts stored checkpoints", %{recovery_ref: ref} do
      assert EmergencyRecovery.assess_safety(ref, %{}) == :emergency

      for id <- ["cp-1", "cp-2", "cp-3"] do
        :ets.insert(:emergency_checkpoints, {id, %{id: id, timestamp: DateTime.utc_now()}})
      end

      assert EmergencyRecovery.get_emergency_status().active_checkpoints == 3
      refute EmergencyRecovery.assess_safety(ref, %{}) == :emergency
    end

    test "arm_auto_recovery/2 with no triggers arms nothing and succeeds",
         %{recovery_ref: ref} do
      assert :ok = EmergencyRecovery.arm_auto_recovery(ref, [])
    end
  end
end
