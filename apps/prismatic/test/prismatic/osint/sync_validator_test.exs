defmodule Prismatic.OSINT.SyncValidatorTest do
  use ExUnit.Case, async: false
  doctest Prismatic.OSINT.SyncValidator

  alias Prismatic.OSINT.SyncValidator

  describe "validate_counts/0" do
    test "returns count comparison report" do
      assert {:ok, report} = SyncValidator.validate_counts()

      assert Map.has_key?(report, :status)
      assert Map.has_key?(report, :postgresql_count)
      assert Map.has_key?(report, :meilisearch_count)
      assert Map.has_key?(report, :difference)
      assert Map.has_key?(report, :match)

      assert report.status in [:ok, :warning, :error]
      assert is_integer(report.postgresql_count)
      assert is_integer(report.meilisearch_count)
    end

    test "sets status to :ok when counts match" do
      # This test would need mocked data or actual setup
      assert {:ok, report} = SyncValidator.validate_counts()

      if report.postgresql_count == report.meilisearch_count do
        assert report.status == :ok
        assert report.match == true
        assert report.difference == 0
      end
    end
  end

  describe "validate_documents/1" do
    test "validates list of UUIDs" do
      test_uuids = [
        "a1b2c3d4-e5f6-7890-abcd-ef0123456789",
        "b2c3d4e5-f6a7-8901-bcde-f0123456789a"
      ]

      assert {:ok, results} = SyncValidator.validate_documents(test_uuids)

      assert is_map(results)
      assert map_size(results) == 2

      Enum.each(test_uuids, fn uuid ->
        assert Map.has_key?(results, uuid)
        validation = results[uuid]

        assert Map.has_key?(validation, :uuid)
        assert Map.has_key?(validation, :in_postgresql)
        assert Map.has_key?(validation, :in_meilisearch)
        assert Map.has_key?(validation, :status)

        assert validation.status in [:ok, :mismatch]
      end)
    end

    test "handles empty UUID list" do
      assert {:ok, results} = SyncValidator.validate_documents([])
      assert results == %{}
    end
  end

  describe "find_missing_in_meilisearch/1" do
    test "returns list of missing UUIDs" do
      assert {:ok, missing} = SyncValidator.find_missing_in_meilisearch()

      assert is_list(missing)
    end

    test "respects limit option" do
      assert {:ok, missing} = SyncValidator.find_missing_in_meilisearch(limit: 10)

      assert is_list(missing)
      assert length(missing) <= 10
    end
  end

  describe "repair_sync/1" do
    test "returns repair report in dry run mode" do
      assert {:ok, report} = SyncValidator.repair_sync(dry_run: true)

      assert Map.has_key?(report, :to_add_to_meilisearch)
      assert Map.has_key?(report, :to_remove_from_meilisearch)
      assert Map.has_key?(report, :dry_run)
      assert report.dry_run == true

      assert is_list(report.to_add_to_meilisearch)
      assert is_list(report.to_remove_from_meilisearch)
    end

    test "respects limit option" do
      assert {:ok, report} = SyncValidator.repair_sync(dry_run: true, limit: 5)

      assert length(report.to_add_to_meilisearch) <= 5
      assert length(report.to_remove_from_meilisearch) <= 5
    end
  end

  describe "validate_full_sync/1" do
    test "returns comprehensive validation report" do
      assert {:ok, report} = SyncValidator.validate_full_sync()

      # Check report structure
      assert Map.has_key?(report, :status)
      assert Map.has_key?(report, :postgresql)
      assert Map.has_key?(report, :meilisearch)
      assert Map.has_key?(report, :validation)
      assert Map.has_key?(report, :duration_ms)
      assert Map.has_key?(report, :timestamp)

      # Check status is valid
      assert report.status in [:ok, :warning, :error]

      # Check postgresql stats
      assert is_map(report.postgresql)
      assert Map.has_key?(report.postgresql, :count)

      # Check meilisearch stats
      assert is_map(report.meilisearch)
      assert Map.has_key?(report.meilisearch, :count)

      # Check validation results
      assert is_map(report.validation)
      assert Map.has_key?(report.validation, :matches)
      assert Map.has_key?(report.validation, :mismatches)
      assert Map.has_key?(report.validation, :missing_in_meilisearch)
      assert Map.has_key?(report.validation, :missing_in_postgresql)
      assert Map.has_key?(report.validation, :duplicates)

      # Check timing
      assert is_integer(report.duration_ms)
      assert report.duration_ms >= 0
    end

    test "respects sample_size option" do
      assert {:ok, report} = SyncValidator.validate_full_sync(sample_size: 50)

      # If there are samples, they should respect the limit
      if map_size(report.meilisearch) > 0 and Map.has_key?(report.meilisearch, :sample_ids) do
        assert length(report.meilisearch.sample_ids) <= 50
      end
    end

    test "supports detailed mode" do
      assert {:ok, detailed_report} = SyncValidator.validate_full_sync(detailed: true)
      assert {:ok, basic_report} = SyncValidator.validate_full_sync(detailed: false)

      # Both should have same basic structure
      assert Map.has_key?(detailed_report, :validation)
      assert Map.has_key?(basic_report, :validation)
    end
  end
end
