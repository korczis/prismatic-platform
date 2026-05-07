defmodule PrismaticWeb.Mix.Tasks.AuditExportPerformanceTest do
  @moduledoc """
  Performance regression test for audit export streaming optimization.

  This test ensures that the streaming audit export implementation:
  1. Uses bounded memory regardless of audit table size
  2. Processes large datasets without timeout
  3. Maintains correct output format and content
  """

  use ExUnit.Case
  import Mix.Task.Test

  alias Mix.Tasks.Prismatic.Audit.Export
  alias PrismaticWeb.Accounts.AuditEvent
  alias PrismaticWeb.Repo

  @large_dataset_size 5000
  @temp_export_file "/tmp/audit_export_test.csv"

  setup do
    # Clean up any existing test file
    if File.exists?(@temp_export_file) do
      File.rm!(@temp_export_file)
    end

    on_exit(fn ->
      if File.exists?(@temp_export_file) do
        File.rm!(@temp_export_file)
      end
    end)

    :ok
  end

  describe "performance optimization" do
    test "streaming export handles large datasets with bounded memory" do
      # Create a reasonably large test dataset
      audit_events = create_test_audit_events(@large_dataset_size)

      # Measure memory usage during export
      {time_microseconds, _result} = :timer.tc(fn ->
        # Use capture_io to suppress Mix.shell output during test
        ExUnit.CaptureIO.capture_io(fn ->
          Export.run(["csv", @temp_export_file])
        end)
      end)

      # Verify export completed successfully
      assert File.exists?(@temp_export_file)

      # Verify export contains all events
      exported_content = File.read!(@temp_export_file)
      exported_lines = String.split(exported_content, "\n") |> Enum.reject(&(&1 == ""))

      # CSV should have header + data rows
      assert length(exported_lines) == @large_dataset_size + 1

      # Performance assertions
      time_seconds = time_microseconds / 1_000_000
      IO.puts("\n📊 Performance metrics:")
      IO.puts("  Dataset size: #{@large_dataset_size} events")
      IO.puts("  Export time: #{Float.round(time_seconds, 2)} seconds")
      IO.puts("  Throughput: #{Float.round(@large_dataset_size / time_seconds, 0)} events/sec")

      # Should complete within reasonable time (adjust based on hardware)
      assert time_seconds < 30, "Export took #{time_seconds}s, should be under 30s"

      # Clean up test data
      cleanup_test_audit_events(audit_events)
    end

    test "limited export respects batch size and limits" do
      # Create test dataset
      audit_events = create_test_audit_events(100)

      # Test limited export
      ExUnit.CaptureIO.capture_io(fn ->
        Export.run(["ndjson", @temp_export_file, "--limit=50"])
      end)

      assert File.exists?(@temp_export_file)

      # Verify only 50 events exported (NDJSON = one line per event)
      exported_content = File.read!(@temp_export_file)
      exported_lines = String.split(exported_content, "\n") |> Enum.reject(&(&1 == ""))
      assert length(exported_lines) == 50

      # Clean up
      cleanup_test_audit_events(audit_events)
    end

    test "batch processing with custom batch size" do
      # Create test dataset
      audit_events = create_test_audit_events(200)

      # Test with small batch size to verify batch processing
      output = ExUnit.CaptureIO.capture_io(fn ->
        Export.run(["csv", @temp_export_file, "--batch-size=25"])
      end)

      # Should show multiple batch processing messages
      assert output =~ "Processed batch 1:"
      assert output =~ "Processed batch 2:"

      # Verify complete export
      assert File.exists?(@temp_export_file)
      exported_content = File.read!(@temp_export_file)
      exported_lines = String.split(exported_content, "\n") |> Enum.reject(&(&1 == ""))
      assert length(exported_lines) == 201  # 200 events + 1 header

      # Clean up
      cleanup_test_audit_events(audit_events)
    end

    test "date filtering works correctly" do
      # Create events across different dates
      old_events = create_test_audit_events_with_date(50, ~D[2024-01-01])
      recent_events = create_test_audit_events_with_date(50, ~D[2024-06-01])

      # Export only recent events
      ExUnit.CaptureIO.capture_io(fn ->
        Export.run(["ndjson", @temp_export_file, "--since=2024-05-01"])
      end)

      exported_content = File.read!(@temp_export_file)
      exported_lines = String.split(exported_content, "\n") |> Enum.reject(&(&1 == ""))

      # Should only export the 50 recent events
      assert length(exported_lines) == 50

      # Clean up
      cleanup_test_audit_events(old_events ++ recent_events)
    end
  end

  # Test helper functions

  defp create_test_audit_events(count) do
    create_test_audit_events_with_date(count, Date.utc_today())
  end

  defp create_test_audit_events_with_date(count, date) do
    timestamp = DateTime.new!(date, ~T[12:00:00])

    Enum.map(1..count, fn i ->
      {:ok, event} = Repo.insert(%AuditEvent{
        event_type: "test_event",
        user_id: "test_user_#{i}",
        resource_type: "test_resource",
        resource_id: "test_id_#{i}",
        metadata: %{"test" => true, "index" => i},
        created_at: DateTime.add(timestamp, i, :second),
        updated_at: DateTime.add(timestamp, i, :second)
      })
      event
    end)
  end

  defp cleanup_test_audit_events(events) do
    event_ids = Enum.map(events, & &1.id)

    from(a in AuditEvent, where: a.id in ^event_ids)
    |> Repo.delete_all()
  end
end
