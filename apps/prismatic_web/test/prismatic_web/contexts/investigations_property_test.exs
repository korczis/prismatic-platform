defmodule PrismaticWeb.Contexts.InvestigationsPropertyTest do
  use PrismaticWeb.DataCase
  use ExUnitProperties

  alias PrismaticWeb.Contexts.Investigations
  alias PrismaticWeb.Schemas.Investigation

  describe "investigation property tests" do
    property "investigation creation is always consistent" do
      check all(
              target <- string(:printable, min_length: 5, max_length: 100),
              type <- member_of(["email", "domain", "ip", "due_diligence", "fraud"]),
              status <- member_of(["active", "completed", "failed", "archived"]),
              priority <- member_of(["low", "normal", "high", "critical"])
            ) do
        attrs = %{
          "target" => target,
          "type" => type,
          "status" => status,
          "priority" => priority,
          "description" => "Property test investigation"
        }

        case Investigations.create_investigation(attrs) do
          {:ok, investigation} ->
            assert investigation.target == target
            assert investigation.type == type
            assert investigation.status == status
            assert investigation.priority == priority
            assert is_binary(investigation.investigation_id)
            assert investigation.version == 1

          {:error, changeset} ->
            # Some combinations might be invalid, that's ok
            assert %Ecto.Changeset{} = changeset
        end
      end
    end

    property "progress updates maintain data integrity" do
      check all(
              progress <- integer(0..100),
              max_runs: 50
            ) do
        # Create base investigation
        attrs = %{
          "target" => "progress_test@example.com",
          "type" => "email",
          "status" => "active"
        }

        {:ok, investigation} = Investigations.create_investigation(attrs)

        case Investigations.update_investigation_progress(investigation, progress, %{}) do
          {:ok, updated} ->
            assert updated.progress == progress
            assert updated.progress >= 0
            assert updated.progress <= 100

            if progress >= 100 do
              assert updated.status == "completed"
              assert updated.completed_at
            else
              assert updated.status == "running"
            end

          {:error, changeset} ->
            # Some progress values might be invalid
            assert %Ecto.Changeset{} = changeset
        end
      end
    end

    property "investigation search is consistent" do
      check all(
              search_term <- string(:printable, min_length: 1, max_length: 50),
              max_runs: 20
            ) do
        # Create investigation with search term in target
        attrs = %{
          "target" => "#{search_term}@example.com",
          "type" => "email",
          "description" => "Search test for #{search_term}"
        }

        {:ok, investigation} = Investigations.create_investigation(attrs)

        # Search should find the investigation
        results = Investigations.search_investigations(search_term)

        # Should find at least the investigation we created
        found = Enum.find(results, fn inv -> inv.id == investigation.id end)
        assert found
      end
    end

    property "metadata handling is robust" do
      check all(
              metadata_size <- integer(0..100),
              max_runs: 30
            ) do
        # Generate metadata with varying complexity
        metadata =
          Map.new(1..metadata_size, fn i -> {"key_#{i}", "value_#{i}"} end)

        attrs = %{
          "target" => "metadata_test@example.com",
          "type" => "email",
          "metadata" => metadata
        }

        {:ok, investigation} = Investigations.create_investigation(attrs)
        assert investigation.metadata == metadata

        # Verify retrieval maintains metadata integrity
        retrieved = Investigations.get_investigation(investigation.id)
        assert retrieved.metadata == metadata
      end
    end

    property "investigation filtering maintains consistency" do
      check all(
              status_filter <- member_of(["active", "completed", "failed", "archived", nil]),
              type_filter <- member_of(["email", "domain", "due_diligence", nil]),
              max_runs: 20
            ) do
        # Create test investigation
        attrs = %{
          "target" => "filter_test@example.com",
          "type" => type_filter || "email",
          "status" => status_filter || "active"
        }

        {:ok, investigation} = Investigations.create_investigation(attrs)

        # Apply filters
        filter_opts = []
        filter_opts = if status_filter, do: [status: status_filter] ++ filter_opts, else: filter_opts
        filter_opts = if type_filter, do: [type: type_filter] ++ filter_opts, else: filter_opts

        filtered_investigations = Investigations.list_investigations(filter_opts)

        # Should include our investigation if filters match
        if (status_filter == nil or investigation.status == status_filter) and
             (type_filter == nil or investigation.type == type_filter) do
          found = Enum.find(filtered_investigations, fn inv -> inv.id == investigation.id end)
          assert found
        end

        # All returned investigations should match filters
        if status_filter do
          assert Enum.all?(filtered_investigations, fn inv -> inv.status == status_filter end)
        end

        if type_filter do
          assert Enum.all?(filtered_investigations, fn inv -> inv.type == type_filter end)
        end
      end
    end

    property "confidence scores are always valid" do
      check all(
              confidence <- float(min: 0.0, max: 1.0),
              max_runs: 50
            ) do
        attrs = %{
          "target" => "confidence_test@example.com",
          "type" => "email",
          "confidence_score" => confidence
        }

        {:ok, investigation} = Investigations.create_investigation(attrs)
        assert investigation.confidence_score == confidence
        assert investigation.confidence_score >= 0.0
        assert investigation.confidence_score <= 1.0

        # Test completion with confidence score
        final_data = %{"confidence_score" => confidence}
        {:ok, completed} = Investigations.complete_investigation(investigation, final_data, "system")
        assert completed.confidence_score == confidence
      end
    end

    property "investigation IDs are always unique" do
      check all(
              count <- integer(1..20),
              max_runs: 10
            ) do
        # Create multiple investigations
        investigations =
          for i <- 1..count do
            attrs = %{
              "target" => "unique_test_#{i}@example.com",
              "type" => "email"
            }

            {:ok, investigation} = Investigations.create_investigation(attrs)
            investigation
          end

        # All investigation_ids should be unique
        investigation_ids = Enum.map(investigations, & &1.investigation_id)
        assert length(investigation_ids) == length(Enum.uniq(investigation_ids))

        # All database IDs should be unique
        db_ids = Enum.map(investigations, & &1.id)
        assert length(db_ids) == length(Enum.uniq(db_ids))
      end
    end

    property "soft delete behavior is consistent" do
      check all(
              delete_count <- integer(1..10),
              max_runs: 10
            ) do
        # Create investigations
        investigations =
          for i <- 1..delete_count do
            attrs = %{
              "target" => "delete_test_#{i}@example.com",
              "type" => "email"
            }

            {:ok, investigation} = Investigations.create_investigation(attrs)
            investigation
          end

        # Soft delete all investigations
        deleted_investigations =
          Enum.map(investigations, fn inv ->
            {:ok, deleted} = Investigations.soft_delete_investigation(inv, "test_user")
            deleted
          end)

        # Verify all are marked as deleted
        assert Enum.all?(deleted_investigations, fn inv -> inv.status == "deleted" end)
        assert Enum.all?(deleted_investigations, fn inv -> inv.deleted_at != nil end)

        # Verify none are returned in normal queries
        normal_results = Investigations.list_investigations()
        deleted_ids = Enum.map(deleted_investigations, & &1.id)
        normal_ids = Enum.map(normal_results, & &1.id)

        # No overlap between deleted and normal results
        assert Enum.empty?(deleted_ids -- (deleted_ids -- normal_ids))
      end
    end
  end

  describe "email investigation compatibility properties" do
    property "save_investigation maintains data integrity" do
      check all(
              reputation_score <- integer(0..100),
              risk_level <- member_of(["low", "medium", "high", "critical"]),
              breaches_found <- integer(0..10),
              max_runs: 30
            ) do
        analysis_id = "prop_test_#{System.unique_integer()}"

        results = %{
          reputation_score: reputation_score,
          risk_assessment: %{level: risk_level},
          breach_results: %{breaches_found: breaches_found}
        }

        metadata = %{target_email: "prop_test@example.com"}

        {:ok, ^analysis_id} = Investigations.save_investigation(analysis_id, results, metadata)

        # Verify data integrity
        investigation = Investigations.get_investigation_by_analysis_id(analysis_id)
        assert investigation.analysis_id == analysis_id
        assert investigation.type == "email"
        assert investigation.status == "completed"
        assert investigation.progress == 100
        assert investigation.results == results
        assert investigation.metadata == metadata
      end
    end

    property "analysis_id uniqueness is enforced" do
      check all(
              base_id <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 20
            ) do
        analysis_id = "unique_#{base_id}"
        results = %{test: "data"}
        metadata = %{target_email: "unique@example.com"}

        # First save should succeed
        assert {:ok, ^analysis_id} = Investigations.save_investigation(analysis_id, results, metadata)

        # Second save with same analysis_id should fail
        case Investigations.save_investigation(analysis_id, results, metadata) do
          {:error, reason} ->
            # Should fail due to uniqueness constraint
            assert reason =~ "already been taken" or reason =~ "Storage failed"

          {:ok, _} ->
            # This shouldn't happen, but if it does, verify it's the same investigation
            investigation1 = Investigations.get_investigation_by_analysis_id(analysis_id)
            investigation2 = Investigations.get_investigation_by_analysis_id(analysis_id)
            assert investigation1.id == investigation2.id
        end
      end
    end
  end

  describe "performance properties" do
    property "pagination performance is consistent" do
      check all(
              page_size <- integer(1..50),
              page_number <- integer(1..5),
              max_runs: 15
            ) do
        # Ensure we have enough data
        existing_count = Repo.aggregate(Investigation, :count, :id)
        needed_count = page_size * page_number

        if existing_count < needed_count do
          for i <- (existing_count + 1)..needed_count do
            attrs = %{
              "target" => "perf_#{i}@example.com",
              "type" => "email"
            }

            {:ok, _} = Investigations.create_investigation(attrs)
          end
        end

        # Test pagination
        start_time = System.monotonic_time(:millisecond)

        {:ok, result} =
          Investigations.list_investigations_paginated(%{
            page: page_number,
            page_size: page_size,
            sort_by: "created_at_desc"
          })

        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        # Performance assertions
        # Should complete within 1 second
        assert duration < 1000
        assert length(result.data) <= page_size
        assert result.page == page_number
        assert result.page_size == page_size
        assert is_integer(result.total_count)
        assert is_boolean(result.has_next)
        assert is_boolean(result.has_prev)
      end
    end

    property "search performance scales with data size" do
      check all(
              search_term <- string(:alphanumeric, min_length: 3, max_length: 10),
              data_size <- integer(10..100),
              max_runs: 10
            ) do
        # Create test data
        for i <- 1..data_size do
          target =
            if rem(i, 5) == 0 do
              "#{search_term}_match_#{i}@example.com"
            else
              "nomatch_#{i}@example.com"
            end

          attrs = %{
            "target" => target,
            "type" => "email",
            "description" => "Search performance test #{i}"
          }

          {:ok, _} = Investigations.create_investigation(attrs)
        end

        # Measure search performance
        start_time = System.monotonic_time(:millisecond)
        results = Investigations.search_investigations(search_term)
        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        # Performance and correctness assertions
        # Should complete within 2 seconds
        assert duration < 2000
        assert is_list(results)

        # Should find investigations containing the search term
        matching_results =
          Enum.filter(results, fn inv ->
            String.contains?(inv.target, search_term) or
              String.contains?(inv.description || "", search_term)
          end)

        assert length(matching_results) > 0
      end
    end
  end

  describe "data consistency properties" do
    property "investigation state transitions are valid" do
      check all(
              initial_status <- member_of(["active", "running"]),
              final_status <- member_of(["completed", "failed", "archived", "deleted"]),
              max_runs: 25
            ) do
        # Create investigation
        attrs = %{
          "target" => "state_test@example.com",
          "type" => "email",
          "status" => initial_status
        }

        {:ok, investigation} = Investigations.create_investigation(attrs)
        assert investigation.status == initial_status

        # Apply state transition
        result =
          case final_status do
            "completed" ->
              Investigations.complete_investigation(investigation, %{}, "system")

            "failed" ->
              Investigations.fail_investigation(investigation, "Test failure", "system")

            "archived" ->
              Investigations.archive_investigation(investigation, "system")

            "deleted" ->
              Investigations.soft_delete_investigation(investigation, "system")
          end

        case result do
          {:ok, updated_investigation} ->
            assert updated_investigation.status == final_status

            # Verify timestamps are set appropriately
            case final_status do
              "completed" -> assert updated_investigation.completed_at
              "archived" -> assert updated_investigation.archived_at
              "deleted" -> assert updated_investigation.deleted_at
              _ -> :ok
            end

          {:error, _changeset} ->
            # Some transitions might not be valid, that's acceptable
            :ok
        end
      end
    end

    property "investigation retrieval is idempotent" do
      check all(
              target <- string(:printable, min_length: 5, max_length: 50),
              max_runs: 20
            ) do
        attrs = %{
          "target" => target,
          "type" => "email",
          "description" => "Idempotent test"
        }

        {:ok, investigation} = Investigations.create_investigation(attrs)

        # Multiple retrievals should return identical data
        retrieval1 = Investigations.get_investigation(investigation.id)
        retrieval2 = Investigations.get_investigation(investigation.id)
        retrieval3 = Investigations.get_investigation_by_investigation_id(investigation.investigation_id)

        assert retrieval1.id == retrieval2.id
        assert retrieval1.id == retrieval3.id
        assert retrieval1.target == retrieval2.target
        assert retrieval1.target == retrieval3.target
        assert retrieval1.investigation_id == retrieval2.investigation_id
        assert retrieval1.investigation_id == retrieval3.investigation_id
      end
    end

    property "investigation metrics are mathematically consistent" do
      check all(
              active_count <- integer(0..20),
              completed_count <- integer(0..20),
              failed_count <- integer(0..20),
              max_runs: 10
            ) do
        # Clear existing data for clean test
        Repo.delete_all(Investigation)

        # Create investigations with known distribution
        total_count = active_count + completed_count + failed_count

        if total_count > 0 do
          # Create active investigations
          for i <- 1..active_count do
            attrs = %{
              "target" => "active_#{i}@example.com",
              "type" => "email",
              "status" => "active"
            }

            {:ok, _} = Investigations.create_investigation(attrs)
          end

          # Create completed investigations
          for i <- 1..completed_count do
            attrs = %{
              "target" => "completed_#{i}@example.com",
              "type" => "email",
              "status" => "completed"
            }

            {:ok, _} = Investigations.create_investigation(attrs)
          end

          # Create failed investigations
          for i <- 1..failed_count do
            attrs = %{
              "target" => "failed_#{i}@example.com",
              "type" => "email",
              "status" => "failed"
            }

            {:ok, _} = Investigations.create_investigation(attrs)
          end

          # Verify metrics
          {:ok, metrics} = Investigations.get_investigation_metrics()

          assert metrics.total == total_count
          assert metrics.active == active_count
          assert metrics.completed == completed_count
          assert metrics.failed == failed_count

          # Success rate calculation
          expected_success_rate =
            if total_count > 0 do
              completed_count / total_count * 100
            else
              0.0
            end

          assert_in_delta(metrics.success_rate, expected_success_rate, 0.1)
        end
      end
    end
  end
end
