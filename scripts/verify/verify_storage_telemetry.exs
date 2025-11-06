#!/usr/bin/env elixir

# Verification Script: Storage Telemetry System
# Purpose: Verify all storage telemetry processes are running and accessible

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("STORAGE TELEMETRY VERIFICATION")
IO.puts(String.duplicate("=", 70) <> "\n")

# Step 1: Check Storage.Supervisor
IO.puts("Step 1: Checking Prismatic.Storage.Supervisor...")

case Process.whereis(Prismatic.Storage.Supervisor) do
  nil ->
    IO.puts("  ❌ Storage.Supervisor NOT RUNNING")
    IO.puts("  Action: Start Phoenix server first: mix phx.server")
    System.halt(1)

  pid ->
    IO.puts("  ✅ Storage.Supervisor RUNNING (PID: #{inspect(pid)})")
end

# Step 2: Check TelemetrySupervisor
IO.puts("\nStep 2: Checking Prismatic.Storage.TelemetrySupervisor...")

case Process.whereis(Prismatic.Storage.TelemetrySupervisor) do
  nil ->
    IO.puts("  ❌ TelemetrySupervisor NOT RUNNING")
    IO.puts("  Possible cause: Failed to start during application init")

  pid ->
    IO.puts("  ✅ TelemetrySupervisor RUNNING (PID: #{inspect(pid)})")
end

# Step 3: Check individual collectors
IO.puts("\nStep 3: Checking individual telemetry collectors...")

collectors = [
  PrismaticStorage.Telemetry.SystemCollector,
  PrismaticStorage.Telemetry.HealthCollector,
  PrismaticStorage.Telemetry.OperationCollector,
  PrismaticStorage.Telemetry.RealDataCollector,
  PrismaticStorage.Telemetry.AdapterMonitor
]

results =
  Enum.map(collectors, fn collector ->
    case Process.whereis(collector) do
      nil ->
        IO.puts("  ❌ #{inspect(collector)} NOT RUNNING")
        {:error, collector}

      pid ->
        IO.puts("  ✅ #{inspect(collector)} RUNNING (PID: #{inspect(pid)})")
        {:ok, collector, pid}
    end
  end)

# Step 4: Get health status from Storage.Supervisor
IO.puts("\nStep 4: Getting health status from Storage.Supervisor...")

try do
  health = Prismatic.Storage.Supervisor.health_status()
  IO.puts("  Health Status:")
  IO.puts("    Overall: #{inspect(health[:overall_status])}")
  IO.puts("    Total Children: #{health[:total_children]}")
  IO.puts("    Running: #{health[:running]}")
  IO.puts("\n  Component Health:")

  Enum.each(health, fn {key, value} ->
    case key do
      :overall_status -> :skip
      :total_children -> :skip
      :running -> :skip
      component -> IO.puts("    #{component}: #{inspect(value)}")
    end
  end)
rescue
  error ->
    IO.puts("  ⚠️  Failed to get health status: #{inspect(error)}")
end

# Step 5: Get health status from TelemetrySupervisor
IO.puts("\nStep 5: Getting health status from TelemetrySupervisor...")

try do
  health = Prismatic.Storage.TelemetrySupervisor.health_status()
  IO.puts("  Collector Status:")
  IO.puts("    Total Collectors: #{health[:total_collectors]}")
  IO.puts("    Running: #{health[:running]}")
  IO.puts("\n  Individual Collectors:")

  Enum.each(health, fn {key, value} ->
    case key do
      :total_collectors -> :skip
      :running -> :skip
      collector -> IO.puts("    #{collector}: #{inspect(value)}")
    end
  end)
rescue
  error ->
    IO.puts("  ⚠️  Failed to get telemetry health status: #{inspect(error)}")
end

# Step 6: Test OperationCollector metrics collection
IO.puts("\nStep 6: Testing OperationCollector metrics...")

try do
  metrics = PrismaticStorage.Telemetry.OperationCollector.get_metrics()
  IO.puts("  ✅ OperationCollector responding")
  IO.puts("    Operation Counts: #{inspect(metrics[:operation_counts])}")
  IO.puts("    Collection Count: #{metrics[:collection_count]}")
  IO.puts("    Total Errors: #{metrics[:total_errors]}")
  IO.puts("    Error Rate: #{metrics[:error_rate]}%")
rescue
  error ->
    IO.puts("  ❌ Failed to get metrics: #{inspect(error)}")
end

# Summary
IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("SUMMARY")
IO.puts(String.duplicate("=", 70))

failed_count = Enum.count(results, &match?({:error, _}, &1))
success_count = Enum.count(results, &match?({:ok, _, _}, &1))

if failed_count == 0 do
  IO.puts("\n✅ ALL CHECKS PASSED (#{success_count}/#{success_count} collectors running)")
  IO.puts("\nStorage Telemetry System is FULLY OPERATIONAL")
  System.halt(0)
else
  IO.puts("\n❌ SOME CHECKS FAILED (#{success_count}/#{length(results)} collectors running)")
  IO.puts("\nFailed collectors:")

  Enum.each(results, fn
    {:error, collector} -> IO.puts("  - #{inspect(collector)}")
    _ -> :ok
  end)

  IO.puts("\nAction required: Check logs for startup errors")
  System.halt(1)
end
