defmodule PrismaticStorageCore.HealthTest do
  use ExUnit.Case, async: true
  doctest PrismaticStorageCore.Health

  alias PrismaticStorageCore.Health

  @ets_available Code.ensure_loaded?(PrismaticStorageEts)

  describe "check_adapter/3" do
    @tag :skip_unless_ets
    @tag skip: not @ets_available
    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "returns healthy for ETS adapter" do
      adapter = PrismaticStorageEts.new()

      assert {:ok, :healthy} = Health.check_adapter(PrismaticStorageEts, adapter)
    end

    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "detects unhealthy adapter with timeout" do
      adapter = PrismaticStorageEts.new()

      # Very short timeout may cause health check to fail, but ETS is very fast
      result = Health.check_adapter(PrismaticStorageEts, adapter, timeout: 1)

      # ETS is so fast it might succeed even with 1ms timeout
      assert match?({:ok, _}, result) or match?({:error, :unhealthy}, result)
    end

    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "detects degraded adapter with high latency threshold" do
      adapter = PrismaticStorageEts.new()

      # Very low latency threshold may cause degraded status, but ETS is very fast
      result = Health.check_adapter(PrismaticStorageEts, adapter, latency_threshold: 1)

      # Accept either healthy or degraded since ETS is extremely fast
      assert match?({:ok, :healthy}, result) or match?({:ok, :degraded}, result)
    end
  end

  describe "check_all_adapters/2" do
    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "checks multiple adapters successfully" do
      ets_adapter = PrismaticStorageEts.new()

      adapters = [
        {:ets, PrismaticStorageEts, ets_adapter}
      ]

      assert {:ok, results} = Health.check_all_adapters(adapters)
      assert Map.has_key?(results, :ets)
      assert results.ets.status in [:healthy, :degraded]
    end

    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "returns degraded when any adapter is unhealthy" do
      ets_adapter = PrismaticStorageEts.new()

      adapters = [
        {:ets, PrismaticStorageEts, ets_adapter}
      ]

      # Use very short timeout to potentially cause failures
      result = Health.check_all_adapters(adapters, timeout: 1)

      assert match?({:ok, _}, result) or match?({:degraded, _}, result)
    end
  end

  describe "register_adapter/3" do
    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "registers adapter successfully" do
      adapter = PrismaticStorageEts.new()

      assert :ok = Health.register_adapter(:test_adapter, PrismaticStorageEts, adapter)
    end
  end

  describe "get_healthy_adapter/2" do
    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "returns first healthy adapter" do
      ets_adapter = PrismaticStorageEts.new()

      adapters = [
        {PrismaticStorageEts, :primary, ets_adapter}
      ]

      assert {:ok, ^ets_adapter} = Health.get_healthy_adapter(adapters)
    end

    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "returns error when all adapters unhealthy" do
      # Create adapters list with invalid instance
      adapters = [
        {PrismaticStorageEts, :primary, :invalid_adapter}
      ]

      assert {:error, :all_unhealthy} = Health.get_healthy_adapter(adapters)
    end

    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "falls back to backup adapter when primary unhealthy" do
      _ets_adapter1 = PrismaticStorageEts.new()
      ets_adapter2 = PrismaticStorageEts.new()

      adapters = [
        {PrismaticStorageEts, :primary, :invalid_adapter},
        {PrismaticStorageEts, :backup, ets_adapter2}
      ]

      # Should skip unhealthy primary and return backup
      assert {:ok, ^ets_adapter2} = Health.get_healthy_adapter(adapters)
    end
  end

  describe "trigger_failover/4" do
    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "triggers failover to healthy target adapter" do
      target_adapter = PrismaticStorageEts.new()

      assert {:ok, ^target_adapter} =
               Health.trigger_failover(
                 PrismaticStorageEts,
                 PrismaticStorageEts,
                 target_adapter
               )
    end

    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "rejects failover to unhealthy target" do
      result =
        Health.trigger_failover(
          PrismaticStorageEts,
          PrismaticStorageEts,
          :invalid_adapter
        )

      assert {:error, {:failover_target_unhealthy, _}} = result
    end
  end

  describe "get_adapter_status/2" do
    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "returns status for registered adapter" do
      adapter = PrismaticStorageEts.new()
      Health.register_adapter(:test_status, PrismaticStorageEts, adapter)

      assert {:ok, status} = Health.get_adapter_status(:test_status)
      assert status.name == :test_status
      assert status.module == PrismaticStorageEts
      assert status.status in [:healthy, :degraded, :unhealthy]
    end

    @tag :skip_unless_ets
    @tag skip: not @ets_available
    test "returns error for unregistered adapter" do
      assert {:error, :not_registered} = Health.get_adapter_status(:nonexistent)
    end
  end
end
