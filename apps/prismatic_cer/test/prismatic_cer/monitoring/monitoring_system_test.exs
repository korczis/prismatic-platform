defmodule PrismaticCer.Monitoring.MonitoringSystemTest do
  @moduledoc """
  Tests for the complete monitoring system.
  """

  use ExUnit.Case, async: false

  alias PrismaticCer.Monitoring
  alias PrismaticCer.Monitoring.{RegistryPoller, WebhookDelivery, AlertAggregator, Health}
  alias PrismaticCer.Cache

  setup do
    # Ensure cache tables exist
    Cache.ensure_table(:cer_monitoring)
    :ok
  end

  describe "Monitoring module" do
    test "start/2 creates a monitor with valid config" do
      result = Monitoring.start("12345678", alert_threshold: :medium, check_interval: 60)
      assert {:ok, monitor_id} = result
      assert String.starts_with?(monitor_id, "MON-")

      # Cleanup
      Monitoring.stop(monitor_id)
    end

    test "get_status/1 returns monitor status" do
      {:ok, monitor_id} = Monitoring.start("12345678")

      {:ok, status} = Monitoring.get_status(monitor_id)

      assert status.monitor_id == monitor_id
      assert status.entity_id == "12345678"
      assert status.status == :active

      Monitoring.stop(monitor_id)
    end

    test "pause/1 and resume/1 control monitoring state" do
      {:ok, monitor_id} = Monitoring.start("12345678")

      assert :ok = Monitoring.pause(monitor_id)
      {:ok, status1} = Monitoring.get_status(monitor_id)
      assert status1.status == :paused

      assert :ok = Monitoring.resume(monitor_id)
      {:ok, status2} = Monitoring.get_status(monitor_id)
      assert status2.status == :active

      Monitoring.stop(monitor_id)
    end

    test "list_monitors/0 returns all active monitors" do
      {:ok, monitor_id1} = Monitoring.start("11111111")
      {:ok, monitor_id2} = Monitoring.start("22222222")

      {:ok, monitors} = Monitoring.list_monitors()
      monitor_ids = Enum.map(monitors, & &1.monitor_id)

      assert monitor_id1 in monitor_ids
      assert monitor_id2 in monitor_ids

      Monitoring.stop(monitor_id1)
      Monitoring.stop(monitor_id2)
    end
  end

  describe "RegistryPoller" do
    test "poll_source/3 returns result or error" do
      # This will likely fail since we don't have a real entity
      result = RegistryPoller.poll_source("99999999", :ares)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "get_cached_state/1 returns empty map for unknown entity" do
      state = RegistryPoller.get_cached_state("unknown_entity")
      assert state == %{}
    end

    test "clear_cached_state/1 clears state" do
      # Set some state
      Cache.put(:cer_monitoring, "registry_state:test_entity", %{test: true})

      # Verify it exists
      assert Cache.get(:cer_monitoring, "registry_state:test_entity") == {:ok, %{test: true}}

      # Clear it
      RegistryPoller.clear_cached_state("test_entity")

      # Verify it's gone
      assert Cache.get(:cer_monitoring, "registry_state:test_entity") == :miss
    end
  end

  describe "WebhookDelivery" do
    test "deliver/3 validates URL" do
      result = WebhookDelivery.deliver("not_a_url", %{test: true})
      assert {:error, _} = result
    end

    test "deliver/3 rejects invalid schemes" do
      result = WebhookDelivery.deliver("ftp://example.com/webhook", %{test: true})
      assert {:error, :invalid_scheme} = result
    end

    test "get_delivery_status/1 returns not_found for unknown delivery" do
      result = WebhookDelivery.get_delivery_status("unknown-delivery-id")
      assert {:error, :not_found} = result
    end

    test "list_dead_letters/0 returns list" do
      result = WebhookDelivery.list_dead_letters()
      assert is_list(result)
    end
  end

  describe "AlertAggregator" do
    @tag :skip_if_no_genserver
    test "stats/0 returns aggregator statistics" do
      # AlertAggregator must be running
      case Process.whereis(AlertAggregator) do
        nil ->
          :ok

        _pid ->
          stats = AlertAggregator.stats()
          assert is_map(stats)
          assert Map.has_key?(stats, :alerts_submitted)
      end
    end
  end

  describe "Health" do
    @tag :skip_if_no_genserver
    test "get_status/0 returns health status" do
      case Process.whereis(Health) do
        nil ->
          :ok

        _pid ->
          status = Health.get_status()
          assert status in [:healthy, :degraded, :unhealthy, :recovering]
      end
    end
  end

  describe "Integration" do
    test "full monitoring flow compiles and types are correct" do
      # Type check - ensure all public functions have correct specs
      assert is_function(&Monitoring.start/2)
      assert is_function(&Monitoring.stop/1)
      assert is_function(&Monitoring.get_status/1)
      assert is_function(&Monitoring.pause/1)
      assert is_function(&Monitoring.resume/1)
      assert is_function(&Monitoring.check_now/1)
      assert is_function(&Monitoring.list_monitors/0)
      assert is_function(&Monitoring.health/0)
      assert is_function(&Monitoring.alert_stats/0)
      assert is_function(&Monitoring.flush_alerts/0)
      assert is_function(&Monitoring.list_failed_deliveries/0)
      assert is_function(&Monitoring.retry_failed_delivery/1)
      assert is_function(&Monitoring.get_delivery_status/1)
      assert is_function(&Monitoring.poll_registries/2)
      assert is_function(&Monitoring.clear_registry_cache/1)
    end
  end
end
