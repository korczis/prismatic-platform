defmodule PrismaticHydraNexus.Coordination.ConductorTest do
  use ExUnit.Case

  alias PrismaticHydraNexus.Coordination.Conductor
  alias PrismaticNexus.Entity.Store

  setup do
    Conductor.reset_metrics()
    Store.clear()
    :ok
  end

  describe "metrics/0" do
    test "returns initial metrics" do
      metrics = Conductor.metrics()
      assert metrics.entities_emitted == 0
      assert metrics.errors == 0
      assert metrics.adapters_processed == 0
      assert is_nil(metrics.last_activity)
      assert %DateTime{} = metrics.started_at
    end
  end

  describe "process_adapter_output/3" do
    test "processes valid adapter output" do
      raw_data = %{name: "Navigara AI s.r.o.", ico: "21893641"}

      assert {:ok, count} = Conductor.process_adapter_output("czech_ares", :czech, raw_data)
      assert is_integer(count)
      assert count >= 0
    end

    test "updates metrics after processing" do
      raw_data = %{name: "Test Corp", ico: "12345678"}
      {:ok, _count} = Conductor.process_adapter_output("czech_ares", :czech, raw_data)

      metrics = Conductor.metrics()
      assert metrics.entities_emitted > 0
      assert metrics.adapters_processed == 1
      assert %DateTime{} = metrics.last_activity
    end

    test "tracks distinct adapters" do
      {:ok, _} = Conductor.process_adapter_output("ares", :czech, %{name: "A", ico: "1"})
      {:ok, _} = Conductor.process_adapter_output("justice", :czech, %{name: "B", ico: "2"})
      {:ok, _} = Conductor.process_adapter_output("ares", :czech, %{name: "C", ico: "3"})

      metrics = Conductor.metrics()
      assert metrics.adapters_processed == 2
    end

    test "processes global adapter output" do
      raw_data = %{domain: "example.com", ip: "1.2.3.4"}

      assert {:ok, count} = Conductor.process_adapter_output("shodan", :global, raw_data)
      assert count >= 0
    end

    test "processes sanctions adapter output" do
      raw_data = %{name: "Test Person", country: "RU"}

      assert {:ok, count} = Conductor.process_adapter_output("ofac", :sanctions, raw_data)
      assert count >= 0
    end

    test "stores entities in nexus store" do
      raw_data = %{name: "Stored Corp", ico: "99999999"}
      {:ok, _count} = Conductor.process_adapter_output("ares", :czech, raw_data)

      assert Store.count() > 0
    end
  end

  describe "reset_metrics/0" do
    test "resets all metrics to initial state" do
      {:ok, _} = Conductor.process_adapter_output("test", :czech, %{name: "X", ico: "1"})
      metrics_before = Conductor.metrics()
      assert metrics_before.entities_emitted > 0

      :ok = Conductor.reset_metrics()

      metrics_after = Conductor.metrics()
      assert metrics_after.entities_emitted == 0
      assert metrics_after.errors == 0
      assert metrics_after.adapters_processed == 0
    end
  end
end
