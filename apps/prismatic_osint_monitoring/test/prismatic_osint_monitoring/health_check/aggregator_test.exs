defmodule PrismaticOsintMonitoring.HealthCheck.AggregatorTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintMonitoring.HealthCheck.Aggregator

  setup do
    {:ok, pid} = start_supervised(Aggregator)
    {:ok, aggregator: pid}
  end

  describe "update_adapter_status/2" do
    test "updates adapter health status" do
      assert :ok = Aggregator.update_adapter_status("test_adapter", :healthy)

      {:ok, status} = Aggregator.adapter_status("test_adapter")
      assert status == :healthy
    end

    test "updates multiple adapters" do
      Aggregator.update_adapter_status("adapter_1", :healthy)
      Aggregator.update_adapter_status("adapter_2", :degraded)
      Aggregator.update_adapter_status("adapter_3", :unhealthy)

      {:ok, status1} = Aggregator.adapter_status("adapter_1")
      {:ok, status2} = Aggregator.adapter_status("adapter_2")
      {:ok, status3} = Aggregator.adapter_status("adapter_3")

      assert status1 == :healthy
      assert status2 == :degraded
      assert status3 == :unhealthy
    end

    test "overwrites previous status" do
      Aggregator.update_adapter_status("test_adapter", :healthy)
      Aggregator.update_adapter_status("test_adapter", :unhealthy)

      {:ok, status} = Aggregator.adapter_status("test_adapter")
      assert status == :unhealthy
    end
  end

  describe "current_status/0" do
    test "returns empty status when no adapters registered" do
      {:ok, status} = Aggregator.current_status()

      assert status.healthy == 0
      assert status.degraded == 0
      assert status.unhealthy == 0
      assert status.unknown == 0
      assert status.total == 0
    end

    test "returns accurate status counts" do
      Aggregator.update_adapter_status("adapter_1", :healthy)
      Aggregator.update_adapter_status("adapter_2", :healthy)
      Aggregator.update_adapter_status("adapter_3", :degraded)
      Aggregator.update_adapter_status("adapter_4", :unhealthy)
      Aggregator.update_adapter_status("adapter_5", :unknown)

      {:ok, status} = Aggregator.current_status()

      assert status.healthy == 2
      assert status.degraded == 1
      assert status.unhealthy == 1
      assert status.unknown == 1
      assert status.total == 5
    end

    test "includes last_updated timestamp" do
      Aggregator.update_adapter_status("test_adapter", :healthy)

      {:ok, status} = Aggregator.current_status()

      assert %DateTime{} = status.last_updated
    end
  end

  describe "adapter_status/1" do
    test "returns error for unknown adapter" do
      assert {:error, :not_found} = Aggregator.adapter_status("unknown_adapter")
    end

    test "returns current status for known adapter" do
      Aggregator.update_adapter_status("test_adapter", :degraded)

      {:ok, status} = Aggregator.adapter_status("test_adapter")
      assert status == :degraded
    end
  end
end
