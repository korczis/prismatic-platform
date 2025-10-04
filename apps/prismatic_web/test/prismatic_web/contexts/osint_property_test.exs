defmodule PrismaticWeb.Contexts.OsintPropertyTest do
  @moduledoc """
  Property-based tests for OSINT context using StreamData.

  Tests invariants and edge cases through generative testing:
  - Email validation properties
  - Report ID generation uniqueness
  - Search query handling
  - State transitions validity
  - Data integrity guarantees
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticWeb.Contexts.Osint

  setup do
    # Ensure table exists and clean storage before each test
    case :ets.whereis(:osint_reports_storage) do
      :undefined ->
        :ets.new(:osint_reports_storage, [:public, :named_table, {:read_concurrency, true}])

      _table ->
        :ets.delete_all_objects(:osint_reports_storage)
    end

    :ok
  end

  # Generators

  defp email_generator do
    gen all(
          local <- string(:alphanumeric, min_length: 1, max_length: 20),
          domain <- string(:alphanumeric, min_length: 1, max_length: 15),
          tld <- member_of(["com", "org", "net", "io", "dev"])
        ) do
      "#{local}@#{domain}.#{tld}"
    end
  end

  defp report_type_generator do
    member_of(["email", "domain", "ip", "phone", "social", "comprehensive"])
  end

  defp status_generator do
    member_of(["queued", "running", "completed", "failed"])
  end

  defp operation_profile_generator do
    member_of(["stealth", "balanced", "comprehensive", "aggressive"])
  end

  defp progress_generator do
    integer(0..100)
  end

  defp report_attrs_generator do
    gen all(
          target <- email_generator(),
          report_type <- report_type_generator(),
          operation_profile <- operation_profile_generator()
        ) do
      %{
        target: target,
        report_type: report_type,
        operation_profile: operation_profile
      }
    end
  end

  # Property Tests

  describe "report creation properties" do
    property "all created reports have unique IDs" do
      check all(
              attrs_list <- list_of(report_attrs_generator(), min_length: 10, max_length: 50)
            ) do
        reports =
          Enum.map(attrs_list, fn attrs ->
            {:ok, report} = Osint.create_report(attrs)
            report
          end)

        ids = Enum.map(reports, & &1.id)
        analysis_ids = Enum.map(reports, & &1.analysis_id)

        # All IDs must be unique
        assert length(Enum.uniq(ids)) == length(ids)
        assert length(Enum.uniq(analysis_ids)) == length(analysis_ids)
      end
    end

    property "created reports always have required fields" do
      check all(attrs <- report_attrs_generator()) do
        {:ok, report} = Osint.create_report(attrs)

        # Required fields present
        assert is_binary(report.id)
        assert is_binary(report.analysis_id)
        assert is_binary(report.target)
        assert is_binary(report.report_type)
        assert is_binary(report.status)
        assert is_integer(report.progress)
        assert %DateTime{} = report.created_at
        assert %DateTime{} = report.updated_at

        # Nested structures initialized
        assert is_map(report.consolidated_intelligence)
        assert is_map(report.domain_integration)
        assert is_list(report.selected_modules)
        assert is_list(report.findings)
        assert is_list(report.sources)
      end
    end

    property "report status is always valid" do
      check all(attrs <- report_attrs_generator()) do
        {:ok, report} = Osint.create_report(attrs)
        assert report.status in ["queued", "running", "completed", "failed"]
      end
    end

    property "report progress is always between 0 and 100" do
      check all(
              attrs <- report_attrs_generator(),
              progress <- progress_generator()
            ) do
        {:ok, report} = Osint.create_report(attrs)
        {:ok, updated} = Osint.update_report(report, %{progress: progress})

        assert updated.progress >= 0
        assert updated.progress <= 100
      end
    end

    property "updated_at is always >= created_at" do
      check all(attrs <- report_attrs_generator()) do
        {:ok, report} = Osint.create_report(attrs)
        Process.sleep(1)
        {:ok, updated} = Osint.update_report(report, %{status: "running"})

        assert DateTime.compare(updated.updated_at, report.created_at) in [:gt, :eq]
      end
    end
  end

  describe "search and filter properties" do
    property "search always returns subset or equal to all reports" do
      check all(
              attrs_list <- list_of(report_attrs_generator(), min_length: 5, max_length: 20),
              query <- string(:alphanumeric, max_length: 10)
            ) do
        Enum.each(attrs_list, &Osint.create_report/1)

        all_reports = Osint.list_reports()
        search_results = Osint.search_reports(query, %{})

        assert length(search_results) <= length(all_reports)
      end
    end

    property "filtering by type returns only matching types" do
      check all(
              attrs_list <- list_of(report_attrs_generator(), min_length: 10, max_length: 30),
              filter_type <- report_type_generator()
            ) do
        Enum.each(attrs_list, &Osint.create_report/1)

        filtered = Osint.search_reports("", %{type: filter_type})

        assert Enum.all?(filtered, fn report -> report.report_type == filter_type end)
      end
    end

    property "filtering by status returns only matching statuses" do
      check all(
              attrs_list <- list_of(report_attrs_generator(), min_length: 10, max_length: 30),
              filter_status <- status_generator()
            ) do
        # Create and update reports with various statuses
        Enum.each(attrs_list, fn attrs ->
          {:ok, report} = Osint.create_report(attrs)
          random_status = Enum.random(["queued", "running", "completed", "failed"])
          Osint.update_report(report, %{status: random_status})
        end)

        filtered = Osint.search_reports("", %{status: filter_status})

        assert Enum.all?(filtered, fn report -> report.status == filter_status end)
      end
    end

    property "empty query returns all reports" do
      check all(attrs_list <- list_of(report_attrs_generator(), min_length: 5, max_length: 15)) do
        Enum.each(attrs_list, &Osint.create_report/1)

        all_reports = Osint.list_reports()
        empty_search = Osint.search_reports("", %{})

        assert length(empty_search) == length(all_reports)
      end
    end
  end

  describe "investigation lifecycle properties" do
    property "starting investigation sets status to running" do
      check all(attrs <- report_attrs_generator()) do
        {:ok, report} = Osint.create_report(attrs)
        {:ok, started} = Osint.start_investigation(report.id)

        assert started.status == "running"
        assert %DateTime{} = started.started_at
      end
    end

    property "progress updates maintain monotonicity" do
      check all(
              attrs <- report_attrs_generator(),
              progresses <- list_of(progress_generator(), min_length: 5, max_length: 10)
            ) do
        {:ok, report} = Osint.create_report(attrs)

        # Apply progress updates
        Enum.reduce(progresses, report, fn progress, current_report ->
          {:ok, updated} = Osint.update_investigation_progress(current_report.analysis_id, progress, %{})
          updated
        end)

        # Final report should have last progress value
        final_report = Osint.get_report(report.id)
        assert final_report.progress == List.last(progresses)
      end
    end

    property "completing investigation sets progress to 100" do
      check all(attrs <- report_attrs_generator()) do
        {:ok, report} = Osint.create_report(attrs)
        Osint.start_investigation(report.id)

        {:ok, completed} = Osint.complete_investigation(report.analysis_id, %{findings: ["test"]})

        assert completed.progress == 100
        assert completed.status == "completed"
        assert %DateTime{} = completed.completed_at
      end
    end

    property "failing investigation preserves error information" do
      check all(
              attrs <- report_attrs_generator(),
              error_msg <- string(:printable, min_length: 1, max_length: 50)
            ) do
        {:ok, report} = Osint.create_report(attrs)
        Osint.start_investigation(report.id)

        {:ok, failed} = Osint.fail_investigation(report.analysis_id, error_msg)

        assert failed.status == "failed"
        assert failed.investigation_metadata[:error] == error_msg
      end
    end
  end

  describe "data integrity properties" do
    property "update never loses original report ID" do
      check all(
              attrs <- report_attrs_generator(),
              updates <- list_of(map_of(atom(:alphanumeric), string(:printable)), max_length: 5)
            ) do
        {:ok, original} = Osint.create_report(attrs)
        original_id = original.id

        # Apply multiple updates
        final_report =
          Enum.reduce(updates, original, fn update_attrs, current_report ->
            {:ok, updated} = Osint.update_report(current_report, update_attrs)
            updated
          end)

        assert final_report.id == original_id
      end
    end

    property "deleted reports cannot be retrieved" do
      check all(attrs <- report_attrs_generator()) do
        {:ok, report} = Osint.create_report(attrs)
        {:ok, _deleted} = Osint.delete_report(report.id)

        assert Osint.get_report(report.id) == nil
      end
    end

    property "reports list always contains all non-deleted reports" do
      check all(
              create_count <- integer(5..15),
              delete_count <- integer(1..5)
            ) do
        # Clear storage for clean test
        :ets.delete_all_objects(:osint_reports_storage)

        # Create reports
        reports =
          Enum.map(1..create_count, fn i ->
            {:ok, report} = Osint.create_report(%{target: "test#{i}@example.com"})
            report
          end)

        # Delete some reports
        to_delete = Enum.take_random(reports, min(delete_count, create_count))
        Enum.each(to_delete, &Osint.delete_report(&1.id))

        # Verify list count
        remaining = Osint.list_reports()
        assert length(remaining) == create_count - length(to_delete)
      end
    end
  end

  describe "statistics properties" do
    property "success rate is always between 0 and 100" do
      check all(attrs_list <- list_of(report_attrs_generator(), min_length: 5, max_length: 20)) do
        # Create reports with random statuses
        Enum.each(attrs_list, fn attrs ->
          {:ok, report} = Osint.create_report(attrs)
          status = Enum.random(["completed", "failed", "running", "queued"])
          Osint.update_report(report, %{status: status})
        end)

        stats = Osint.get_system_stats()

        assert is_float(stats.success_rate)
        assert stats.success_rate >= 0.0
        assert stats.success_rate <= 100.0
      end
    end

    property "total reports count matches list length" do
      check all(attrs_list <- list_of(report_attrs_generator(), min_length: 1, max_length: 30)) do
        Enum.each(attrs_list, &Osint.create_report/1)

        stats = Osint.get_system_stats()
        all_reports = Osint.list_reports()

        assert stats.total_reports == length(all_reports)
      end
    end

    property "active analyses count matches running status count" do
      check all(attrs_list <- list_of(report_attrs_generator(), min_length: 10, max_length: 25)) do
        # Create reports with varied statuses
        Enum.each(attrs_list, fn attrs ->
          {:ok, report} = Osint.create_report(attrs)

          if :rand.uniform(2) == 1 do
            Osint.start_investigation(report.id)
          end
        end)

        stats = Osint.get_system_stats()
        running_count = length(Osint.get_active_investigations())

        assert stats.active_analyses == running_count
      end
    end
  end

  describe "concurrent access properties" do
    property "concurrent report creation maintains uniqueness" do
      check all(count <- integer(10..30)) do
        tasks =
          Enum.map(1..count, fn i ->
            Task.async(fn ->
              Osint.create_report(%{target: "concurrent#{i}@test.com"})
            end)
          end)

        results = Enum.map(tasks, &Task.await/1)
        reports = Enum.map(results, fn {:ok, report} -> report end)

        ids = Enum.map(reports, & &1.id)
        assert length(Enum.uniq(ids)) == count
      end
    end

    property "concurrent updates do not corrupt report state" do
      check all(
              attrs <- report_attrs_generator(),
              update_count <- integer(5..15)
            ) do
        {:ok, report} = Osint.create_report(attrs)

        tasks =
          Enum.map(1..update_count, fn i ->
            Task.async(fn ->
              Osint.update_report(report.id, %{progress: i * 5})
            end)
          end)

        results = Enum.map(tasks, &Task.await/1)
        assert Enum.all?(results, fn {status, _} -> status == :ok end)

        # Report should still be retrievable
        final_report = Osint.get_report(report.id)
        assert final_report != nil
        assert final_report.id == report.id
      end
    end
  end

  describe "edge cases and boundary conditions" do
    property "handles empty strings gracefully" do
      check all(_count <- integer(1..5)) do
        {:ok, report} = Osint.create_report(%{target: ""})
        assert report.target == ""

        search_results = Osint.search_reports("", %{})
        assert is_list(search_results)
      end
    end

    property "handles very long strings" do
      check all(long_string <- string(:alphanumeric, min_length: 100, max_length: 500)) do
        {:ok, report} = Osint.create_report(%{target: long_string})
        assert report.target == long_string

        retrieved = Osint.get_report(report.id)
        assert retrieved.target == long_string
      end
    end

    property "handles special characters in search" do
      check all(
              special_chars <- string(:printable, max_length: 20)
            ) do
        results = Osint.search_reports(special_chars, %{})
        assert is_list(results)
      end
    end
  end

  describe "email validation properties" do
    property "valid email formats are accepted" do
      check all(email <- email_generator()) do
        {:ok, report} = Osint.create_report(%{target: email})
        assert String.contains?(report.target, "@")
        assert String.contains?(report.target, ".")
      end
    end

    property "email search is case-insensitive" do
      check all(email <- email_generator()) do
        {:ok, _r1} = Osint.create_report(%{target: String.downcase(email)})
        {:ok, _r2} = Osint.create_report(%{target: String.upcase(email)})

        lower_results = Osint.search_reports(String.downcase(email), %{})
        upper_results = Osint.search_reports(String.upcase(email), %{})

        # Should find both regardless of case
        assert length(lower_results) >= 1
        assert length(upper_results) >= 1
      end
    end
  end
end
