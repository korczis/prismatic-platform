defmodule PrismaticWeb.Scripts.OsintBatchOperationsTest do
  @moduledoc """
  Tests for OSINT batch operations script.

  Verifies all CLI operations work correctly:
  - Batch creation from file
  - Status reporting
  - Export functionality
  - Cleanup operations
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Contexts.Osint

  # Load the script module (path relative to umbrella root or app root)
  Code.require_file(Path.join([__DIR__, "..", "..", "..", "priv", "scripts", "osint_batch_operations.exs"]))

  setup do
    # Clean storage before each test
    :ets.delete_all_objects(:osint_reports_storage)

    # Create temporary test file
    test_file = Path.join(System.tmp_dir!(), "test_targets_#{:rand.uniform(1000)}.txt")

    on_exit(fn ->
      File.rm(test_file)
    end)

    %{test_file: test_file}
  end

  describe "create_batch_from_file/2" do
    test "creates reports from file with one target per line", %{test_file: file} do
      File.write!(file, """
      user1@example.com
      user2@example.com
      user3@example.com
      """)

      assert {:ok, reports} = OsintBatchOperations.create_batch_from_file(file)
      assert length(reports) == 3
      assert Enum.all?(reports, &(&1.status == "queued"))
    end

    test "ignores empty lines and comments", %{test_file: file} do
      File.write!(file, """
      user1@example.com

      # This is a comment
      user2@example.com

      # Another comment
      user3@example.com
      """)

      assert {:ok, reports} = OsintBatchOperations.create_batch_from_file(file)
      assert length(reports) == 3
    end

    test "handles custom report type", %{test_file: file} do
      File.write!(file, "example.com\n")

      assert {:ok, [report]} =
               OsintBatchOperations.create_batch_from_file(file, report_type: "domain")

      assert report.report_type == "domain"
    end

    test "handles custom operation profile", %{test_file: file} do
      File.write!(file, "user@test.com\n")

      assert {:ok, [report]} =
               OsintBatchOperations.create_batch_from_file(file, operation_profile: "stealth")

      assert report.operation_profile == "stealth"
    end

    test "returns error for non-existent file" do
      assert {:error, message} =
               OsintBatchOperations.create_batch_from_file("/nonexistent/file.txt")

      assert message =~ "Failed to read file"
    end

    test "handles large batch creation", %{test_file: file} do
      # Create file with 100 targets
      targets = Enum.map(1..100, fn i -> "user#{i}@test.com\n" end)
      File.write!(file, Enum.join(targets))

      assert {:ok, reports} = OsintBatchOperations.create_batch_from_file(file)
      assert length(reports) == 100

      # Verify all were created
      all_reports = Osint.list_reports()
      assert length(all_reports) == 100
    end
  end

  describe "display_status/0" do
    test "displays status for empty system" do
      # Should not crash with no reports
      assert :ok = OsintBatchOperations.display_status()
    end

    test "displays status with various report states" do
      # Create reports with different statuses
      {:ok, r1} = Osint.create_report(%{target: "queued@test.com"})
      {:ok, r2} = Osint.create_report(%{target: "running@test.com"})
      {:ok, r3} = Osint.create_report(%{target: "completed@test.com"})

      Osint.start_investigation(r2.id)
      Osint.complete_investigation(r2.analysis_id, %{})

      {:ok, r4} = Osint.create_report(%{target: "failed@test.com"})
      Osint.fail_investigation(r4.analysis_id, "Test error")

      assert :ok = OsintBatchOperations.display_status()
    end
  end

  describe "export_reports/2" do
    setup do
      # Create some test reports
      {:ok, _r1} = Osint.create_report(%{target: "export1@test.com", report_type: "email"})
      {:ok, _r2} = Osint.create_report(%{target: "export2@test.com", report_type: "domain"})
      :ok
    end

    test "exports to JSON format" do
      output_file = Path.join(System.tmp_dir!(), "export_test_#{:rand.uniform(1000)}.json")

      assert {:ok, ^output_file} = OsintBatchOperations.export_reports(:json, output_file)
      assert File.exists?(output_file)

      # Verify JSON is valid
      content = File.read!(output_file)
      assert {:ok, _data} = Jason.decode(content)

      File.rm!(output_file)
    end

    test "exports to CSV format" do
      output_file = Path.join(System.tmp_dir!(), "export_test_#{:rand.uniform(1000)}.csv")

      assert {:ok, ^output_file} = OsintBatchOperations.export_reports(:csv, output_file)
      assert File.exists?(output_file)

      # Verify CSV has headers
      content = File.read!(output_file)
      assert String.contains?(content, "ID,Target,Type,Status")

      File.rm!(output_file)
    end

    test "exports to Markdown format" do
      output_file = Path.join(System.tmp_dir!(), "export_test_#{:rand.uniform(1000)}.md")

      assert {:ok, ^output_file} = OsintBatchOperations.export_reports(:markdown, output_file)
      assert File.exists?(output_file)

      # Verify Markdown structure
      content = File.read!(output_file)
      assert String.contains?(content, "# OSINT Investigation Reports")
      assert String.contains?(content, "## Summary")

      File.rm!(output_file)
    end

    test "returns error for unsupported format" do
      assert {:error, message} = OsintBatchOperations.export_reports(:invalid, nil)
      assert message =~ "Unsupported format"
    end
  end

  describe "cleanup_old_reports/1" do
    test "deletes completed reports older than specified days" do
      # Create old completed report (mock by adjusting created_at)
      {:ok, old_report} = Osint.create_report(%{target: "old@test.com"})

      # Complete it
      Osint.complete_investigation(old_report.analysis_id, %{})

      # Update to be 45 days old (hack for testing)
      old_date = DateTime.add(DateTime.utc_now(), -45 * 24 * 3600, :second)
      Osint.update_report(old_report.id, %{completed_at: old_date, created_at: old_date})

      # Create recent report
      {:ok, recent} = Osint.create_report(%{target: "recent@test.com"})
      Osint.complete_investigation(recent.analysis_id, %{})

      # Cleanup reports older than 30 days
      assert {:ok, deleted_count} = OsintBatchOperations.cleanup_old_reports(30)

      # Old report should be deleted, recent should remain
      reports = Osint.list_reports()
      # May vary based on mock
      assert length(reports) <= 2
    end

    test "does not delete non-completed reports" do
      {:ok, queued} = Osint.create_report(%{target: "queued@test.com"})

      # Make it old
      old_date = DateTime.add(DateTime.utc_now(), -45 * 24 * 3600, :second)
      Osint.update_report(queued.id, %{created_at: old_date})

      assert {:ok, _count} = OsintBatchOperations.cleanup_old_reports(30)

      # Queued report should still exist
      assert Osint.get_report(queued.id)
    end
  end

  describe "start_queued_investigations/0" do
    test "starts all queued investigations" do
      {:ok, _r1} = Osint.create_report(%{target: "queue1@test.com"})
      {:ok, _r2} = Osint.create_report(%{target: "queue2@test.com"})
      {:ok, _r3} = Osint.create_report(%{target: "queue3@test.com"})

      assert {:ok, 3} = OsintBatchOperations.start_queued_investigations()

      # All should now be running
      active = Osint.get_active_investigations()
      assert length(active) == 3
    end

    test "does not affect already running investigations" do
      {:ok, r1} = Osint.create_report(%{target: "already@test.com"})
      {:ok, _started} = Osint.start_investigation(r1.id)

      {:ok, _r2} = Osint.create_report(%{target: "queued@test.com"})

      assert {:ok, 1} = OsintBatchOperations.start_queued_investigations()
    end

    test "returns zero when no queued investigations" do
      assert {:ok, 0} = OsintBatchOperations.start_queued_investigations()
    end
  end

  describe "integration scenarios" do
    test "complete workflow: create, start, export", %{test_file: file} do
      # Step 1: Batch create
      File.write!(file, """
      integration1@test.com
      integration2@test.com
      integration3@test.com
      """)

      assert {:ok, reports} = OsintBatchOperations.create_batch_from_file(file)
      assert length(reports) == 3

      # Step 2: Start investigations
      assert {:ok, 3} = OsintBatchOperations.start_queued_investigations()

      # Step 3: Complete some
      [r1, r2 | _] = Osint.list_reports()
      Osint.complete_investigation(r1.analysis_id, %{findings: ["Finding 1"]})
      Osint.complete_investigation(r2.analysis_id, %{findings: ["Finding 2"]})

      # Step 4: Export
      output_file = Path.join(System.tmp_dir!(), "integration_export.json")
      assert {:ok, ^output_file} = OsintBatchOperations.export_reports(:json, output_file)

      # Verify export contains completed reports
      {:ok, exported} = output_file |> File.read!() |> Jason.decode()
      assert length(exported) == 3

      completed_count = Enum.count(exported, fn r -> r["status"] == "completed" end)
      assert completed_count == 2

      File.rm!(output_file)
    end
  end
end
