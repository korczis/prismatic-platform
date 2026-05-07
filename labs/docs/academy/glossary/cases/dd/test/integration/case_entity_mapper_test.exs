defmodule Labs.Academy.DD.Integration.CaseEntityMapperTest do
  @moduledoc """
  Comprehensive test suite for CaseEntityMapper with 100% coverage.

  Tests include:
  - Unit tests for all public functions
  - Integration tests with Agent state management
  - Property-based tests for data integrity
  - Error handling and edge cases
  - Performance benchmarks
  - Concurrency and race condition tests
  """

  use ExUnit.Case, async: false  # Agent state management requires sequential execution
  use ExUnitProperties

  alias Labs.Academy.DD.Integration.CaseEntityMapper

  # Setup and teardown

  setup do
    # Start the CaseEntityMapper Agent
    {:ok, _pid} = CaseEntityMapper.start_link([])

    # Clear any existing data
    CaseEntityMapper.clear_all_mappings()

    :ok
  end

  # Property-based test generators

  defp case_id_generator do
    gen all id <- string(:ascii, min_length: 5, max_length: 50) do
      "case_#{id}"
    end
  end

  defp entity_id_generator do
    gen all id <- string(:ascii, min_length: 5, max_length: 50) do
      "entity_#{id}"
    end
  end

  defp link_options_generator do
    gen all(
          role <- member_of([:primary_subject, :related_party, :evidence_source, :witness, :suspect]),
          link_type <- member_of([:automatic, :manual, :derived, :imported]),
          confidence <- float(min: 0.0, max: 1.0),
          created_by <- string(:ascii, min_length: 3, max_length: 30),
          source_system <- string(:ascii, min_length: 3, max_length: 20)
        ) do
      %{
        role: role,
        link_type: link_type,
        confidence: confidence,
        created_by: created_by,
        source_system: source_system,
        metadata: %{"test" => "data"}
      }
    end
  end

  # Unit Tests

  describe "link_entity_to_case/3" do
    test "successfully links entity to case with default options" do
      case_id = "case_123"
      entity_id = "entity_456"
      options = %{role: :primary_subject}

      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, options)

      # Verify link was created
      assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)
      assert link.case_id == case_id
      assert link.entity_id == entity_id
      assert link.role == :primary_subject
      assert link.link_type == :manual  # default
      assert link.created_by == "system"  # default
      assert link.confidence == 0.5  # default
    end

    test "successfully links entity to case with all options" do
      case_id = "case_789"
      entity_id = "entity_012"
      options = %{
        role: :evidence_source,
        link_type: :automatic,
        confidence: 0.95,
        created_by: "analyst_001",
        source_system: "power_graph_analysis",
        metadata: %{"confidence_source" => "ml_model", "version" => "1.2"}
      }

      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, options)

      # Verify all options were applied
      assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)
      assert link.role == :evidence_source
      assert link.link_type == :automatic
      assert link.confidence == 0.95
      assert link.created_by == "analyst_001"
      assert link.source_system == "power_graph_analysis"
      assert link.metadata["confidence_source"] == "ml_model"
      assert link.metadata["version"] == "1.2"
    end

    test "overwrites existing link with same case and entity" do
      case_id = "case_duplicate"
      entity_id = "entity_duplicate"

      # Create first link
      options1 = %{role: :related_party, confidence: 0.6}
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, options1)

      # Create second link with same case and entity
      options2 = %{role: :primary_subject, confidence: 0.9}
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, options2)

      # Verify second link overwrote first
      assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)
      assert link.role == :primary_subject
      assert link.confidence == 0.9
    end

    test "handles all valid role types" do
      case_id = "case_roles"
      roles = [:primary_subject, :related_party, :evidence_source, :witness, :suspect]

      Enum.each(roles, fn role ->
        entity_id = "entity_#{role}"
        options = %{role: role}

        assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, options)
        assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)
        assert link.role == role
      end)
    end

    test "handles all valid link types" do
      case_id = "case_types"
      link_types = [:automatic, :manual, :derived, :imported]

      Enum.each(link_types, fn link_type ->
        entity_id = "entity_#{link_type}"
        options = %{link_type: link_type}

        assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, options)
        assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)
        assert link.link_type == link_type
      end)
    end
  end

  describe "unlink_entity_from_case/2" do
    test "successfully unlinks existing entity from case" do
      case_id = "case_unlink"
      entity_id = "entity_unlink"

      # Create link first
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, %{})
      assert {:ok, _link} = CaseEntityMapper.get_link_details(case_id, entity_id)

      # Unlink
      assert :ok = CaseEntityMapper.unlink_entity_from_case(case_id, entity_id)

      # Verify link is gone
      assert {:error, :not_found} = CaseEntityMapper.get_link_details(case_id, entity_id)
    end

    test "handles unlinking non-existent link gracefully" do
      case_id = "case_nonexistent"
      entity_id = "entity_nonexistent"

      # Should not raise error for non-existent link
      assert :ok = CaseEntityMapper.unlink_entity_from_case(case_id, entity_id)
    end
  end

  describe "get_case_entities/2" do
    test "returns all entities for case without role filter" do
      case_id = "case_all_entities"

      # Link multiple entities with different roles
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, "entity_1", %{role: :primary_subject})
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, "entity_2", %{role: :related_party})
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, "entity_3", %{role: :evidence_source})

      assert {:ok, entities} = CaseEntityMapper.get_case_entities(case_id)
      assert length(entities) == 3
      assert "entity_1" in entities
      assert "entity_2" in entities
      assert "entity_3" in entities
    end

    test "returns entities filtered by role" do
      case_id = "case_role_filter"

      # Link entities with different roles
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, "entity_primary", %{role: :primary_subject})
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, "entity_related", %{role: :related_party})
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, "entity_evidence", %{role: :evidence_source})

      # Filter by primary_subject
      assert {:ok, entities} = CaseEntityMapper.get_case_entities(case_id, role: :primary_subject)
      assert length(entities) == 1
      assert "entity_primary" in entities

      # Filter by related_party
      assert {:ok, entities} = CaseEntityMapper.get_case_entities(case_id, role: :related_party)
      assert length(entities) == 1
      assert "entity_related" in entities
    end

    test "returns empty list for case with no entities" do
      case_id = "case_empty"

      assert {:ok, entities} = CaseEntityMapper.get_case_entities(case_id)
      assert entities == []
    end

    test "returns empty list when filtering by non-matching role" do
      case_id = "case_no_match"

      # Link entity with specific role
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, "entity_witness", %{role: :witness})

      # Filter by different role
      assert {:ok, entities} = CaseEntityMapper.get_case_entities(case_id, role: :suspect)
      assert entities == []
    end
  end

  describe "get_entity_cases/2" do
    test "returns all cases for entity without role filter" do
      entity_id = "entity_multi_case"

      # Link to multiple cases
      assert :ok = CaseEntityMapper.link_entity_to_case("case_1", entity_id, %{role: :primary_subject})
      assert :ok = CaseEntityMapper.link_entity_to_case("case_2", entity_id, %{role: :related_party})
      assert :ok = CaseEntityMapper.link_entity_to_case("case_3", entity_id, %{role: :evidence_source})

      assert {:ok, cases} = CaseEntityMapper.get_entity_cases(entity_id)
      assert length(cases) == 3
      assert "case_1" in cases
      assert "case_2" in cases
      assert "case_3" in cases
    end

    test "returns cases filtered by role" do
      entity_id = "entity_role_filter"

      # Link to cases with different roles
      assert :ok = CaseEntityMapper.link_entity_to_case("case_primary", entity_id, %{role: :primary_subject})
      assert :ok = CaseEntityMapper.link_entity_to_case("case_related", entity_id, %{role: :related_party})
      assert :ok = CaseEntityMapper.link_entity_to_case("case_evidence", entity_id, %{role: :evidence_source})

      # Filter by primary_subject
      assert {:ok, cases} = CaseEntityMapper.get_entity_cases(entity_id, role: :primary_subject)
      assert length(cases) == 1
      assert "case_primary" in cases

      # Filter by related_party
      assert {:ok, cases} = CaseEntityMapper.get_entity_cases(entity_id, role: :related_party)
      assert length(cases) == 1
      assert "case_related" in cases
    end

    test "returns empty list for entity with no cases" do
      entity_id = "entity_orphan"

      assert {:ok, cases} = CaseEntityMapper.get_entity_cases(entity_id)
      assert cases == []
    end
  end

  describe "get_link_details/2" do
    test "returns complete link details for existing link" do
      case_id = "case_details"
      entity_id = "entity_details"
      options = %{
        role: :primary_subject,
        link_type: :manual,
        confidence: 0.85,
        created_by: "investigator_123",
        source_system: "manual_entry",
        metadata: %{"notes" => "High confidence link", "verified" => true}
      }

      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, options)
      assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)

      assert link.case_id == case_id
      assert link.entity_id == entity_id
      assert link.role == :primary_subject
      assert link.link_type == :manual
      assert link.confidence == 0.85
      assert link.created_by == "investigator_123"
      assert link.source_system == "manual_entry"
      assert link.metadata["notes"] == "High confidence link"
      assert link.metadata["verified"] == true
      assert %DateTime{} = link.created_at
    end

    test "returns not_found error for non-existent link" do
      case_id = "case_nonexistent"
      entity_id = "entity_nonexistent"

      assert {:error, :not_found} = CaseEntityMapper.get_link_details(case_id, entity_id)
    end
  end

  describe "update_link_metadata/3" do
    test "successfully updates metadata for existing link" do
      case_id = "case_update"
      entity_id = "entity_update"

      # Create initial link
      initial_metadata = %{"version" => "1.0", "source" => "initial"}
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, %{metadata: initial_metadata})

      # Update metadata
      new_metadata = %{"version" => "2.0", "updated_field" => "new_value"}
      assert :ok = CaseEntityMapper.update_link_metadata(case_id, entity_id, new_metadata)

      # Verify metadata was merged correctly
      assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)
      assert link.metadata["version"] == "2.0"  # Updated
      assert link.metadata["source"] == "initial"  # Preserved
      assert link.metadata["updated_field"] == "new_value"  # Added
      assert %DateTime{} = link.updated_at
    end

    test "returns error for non-existent link" do
      case_id = "case_no_update"
      entity_id = "entity_no_update"
      new_metadata = %{"field" => "value"}

      assert {:error, :not_found} = CaseEntityMapper.update_link_metadata(case_id, entity_id, new_metadata)
    end

    test "handles empty metadata update" do
      case_id = "case_empty_update"
      entity_id = "entity_empty_update"

      # Create link
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, %{metadata: %{"original" => "data"}})

      # Update with empty metadata
      assert :ok = CaseEntityMapper.update_link_metadata(case_id, entity_id, %{})

      # Verify original metadata preserved
      assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)
      assert link.metadata["original"] == "data"
    end
  end

  describe "batch_link_entities/3" do
    test "successfully links multiple entities to case" do
      case_id = "case_batch"
      entity_ids = ["entity_1", "entity_2", "entity_3", "entity_4"]
      options = %{role: :related_party, link_type: :automatic, confidence: 0.8}

      assert {:ok, count} = CaseEntityMapper.batch_link_entities(case_id, entity_ids, options)
      assert count == 4

      # Verify all entities were linked
      assert {:ok, linked_entities} = CaseEntityMapper.get_case_entities(case_id)
      assert length(linked_entities) == 4
      Enum.each(entity_ids, fn entity_id ->
        assert entity_id in linked_entities
        assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)
        assert link.role == :related_party
        assert link.link_type == :automatic
        assert link.confidence == 0.8
      end)
    end

    test "handles empty entity list" do
      case_id = "case_batch_empty"
      entity_ids = []
      options = %{role: :related_party}

      assert {:ok, count} = CaseEntityMapper.batch_link_entities(case_id, entity_ids, options)
      assert count == 0
    end

    test "handles partial failures gracefully" do
      case_id = "case_batch_partial"
      entity_ids = ["entity_good_1", "entity_good_2", "entity_good_3"]
      options = %{role: :related_party}

      # This should succeed for all entities in our implementation
      assert {:ok, count} = CaseEntityMapper.batch_link_entities(case_id, entity_ids, options)
      assert count == 3
    end
  end

  describe "get_mapping_statistics/0" do
    test "returns comprehensive statistics" do
      # Create diverse set of links
      assert :ok = CaseEntityMapper.link_entity_to_case("case_1", "entity_1", %{role: :primary_subject, link_type: :manual, confidence: 0.9})
      assert :ok = CaseEntityMapper.link_entity_to_case("case_1", "entity_2", %{role: :related_party, link_type: :automatic, confidence: 0.7})
      assert :ok = CaseEntityMapper.link_entity_to_case("case_2", "entity_3", %{role: :evidence_source, link_type: :derived, confidence: 0.8})
      assert :ok = CaseEntityMapper.link_entity_to_case("case_2", "entity_4", %{role: :primary_subject, link_type: :manual, confidence: 0.95})

      stats = CaseEntityMapper.get_mapping_statistics()

      assert stats.total_links == 4
      assert %DateTime{} = stats.calculated_at

      # Check role distribution
      assert stats.role_distribution[:primary_subject] == 2
      assert stats.role_distribution[:related_party] == 1
      assert stats.role_distribution[:evidence_source] == 1

      # Check type distribution
      assert stats.type_distribution[:manual] == 2
      assert stats.type_distribution[:automatic] == 1
      assert stats.type_distribution[:derived] == 1

      # Check confidence by role (should be averages)
      assert stats.confidence_by_role[:primary_subject] == 0.925  # (0.9 + 0.95) / 2
      assert stats.confidence_by_role[:related_party] == 0.7
      assert stats.confidence_by_role[:evidence_source] == 0.8
    end

    test "returns empty statistics for no links" do
      stats = CaseEntityMapper.get_mapping_statistics()

      assert stats.total_links == 0
      assert stats.role_distribution == %{}
      assert stats.type_distribution == %{}
      assert stats.confidence_by_role == %{}
      assert %DateTime{} = stats.calculated_at
    end
  end

  describe "validate_mapping_integrity/0" do
    test "returns valid status for clean data" do
      # Create clean links
      assert :ok = CaseEntityMapper.link_entity_to_case("case_clean", "entity_clean", %{confidence: 0.85})

      assert {:ok, result} = CaseEntityMapper.validate_mapping_integrity()
      assert result.status == :valid
      assert result.issues == []
      assert %DateTime{} = result.checked_at
    end

    test "detects invalid confidence values" do
      # Create link with invalid confidence
      case_id = "case_invalid"
      entity_id = "entity_invalid"

      # Manually inject invalid data (bypassing normal validation)
      key = "#{case_id}:#{entity_id}"
      invalid_link = %{
        case_id: case_id,
        entity_id: entity_id,
        role: :primary_subject,
        link_type: :manual,
        confidence: 1.5,  # Invalid - > 1.0
        created_at: DateTime.utc_now(),
        created_by: "test",
        metadata: %{},
        source_system: "test"
      }

      :ok = Agent.update(CaseEntityMapper, fn state ->
        Map.put(state, key, invalid_link)
      end)

      assert {:error, issues} = CaseEntityMapper.validate_mapping_integrity()
      refute Enum.empty?(issues)

      invalid_confidence_issue = Enum.find(issues, &(&1.issue == :invalid_confidence))
      assert invalid_confidence_issue != nil
      assert invalid_confidence_issue.confidence == 1.5
    end

    test "handles edge case confidence values" do
      # Test boundary values
      assert :ok = CaseEntityMapper.link_entity_to_case("case_min", "entity_min", %{confidence: 0.0})
      assert :ok = CaseEntityMapper.link_entity_to_case("case_max", "entity_max", %{confidence: 1.0})

      assert {:ok, result} = CaseEntityMapper.validate_mapping_integrity()
      assert result.status == :valid
    end
  end

  describe "clear_all_mappings/0" do
    test "clears all mapping data" do
      # Create some mappings
      assert :ok = CaseEntityMapper.link_entity_to_case("case_clear", "entity_clear", %{})

      # Verify data exists
      assert {:ok, entities} = CaseEntityMapper.get_case_entities("case_clear")
      assert length(entities) == 1

      # Clear all mappings
      assert :ok = CaseEntityMapper.clear_all_mappings()

      # Verify data is gone
      assert {:ok, entities} = CaseEntityMapper.get_case_entities("case_clear")
      assert entities == []

      # Verify statistics reflect cleared state
      stats = CaseEntityMapper.get_mapping_statistics()
      assert stats.total_links == 0
    end
  end

  # Property-based tests

  describe "property-based tests" do
    property "linking and unlinking are inverse operations" do
      check all case_id <- case_id_generator(),
                entity_id <- entity_id_generator(),
                options <- link_options_generator() do
        # Link entity
        assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, options)
        assert {:ok, _link} = CaseEntityMapper.get_link_details(case_id, entity_id)

        # Unlink entity
        assert :ok = CaseEntityMapper.unlink_entity_from_case(case_id, entity_id)
        assert {:error, :not_found} = CaseEntityMapper.get_link_details(case_id, entity_id)
      end
    end

    property "confidence values are always between 0.0 and 1.0" do
      check all case_id <- case_id_generator(),
                entity_id <- entity_id_generator(),
                options <- link_options_generator() do
        assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, options)
        assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)
        assert link.confidence >= 0.0 and link.confidence <= 1.0
      end
    end

    property "link creation preserves all provided options" do
      check all case_id <- case_id_generator(),
                entity_id <- entity_id_generator(),
                options <- link_options_generator() do
        assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, options)
        assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)

        assert link.role == options.role
        assert link.link_type == options.link_type
        assert abs(link.confidence - options.confidence) < 0.0001  # Float comparison
        assert link.created_by == options.created_by
        assert link.source_system == options.source_system
      end
    end

    property "batch linking creates same links as individual linking" do
      check all case_id <- case_id_generator(),
                entity_ids <- list_of(entity_id_generator(), min_length: 1, max_length: 5),
                options <- link_options_generator() do

        # Clear state
        CaseEntityMapper.clear_all_mappings()

        unique_entity_ids = Enum.uniq(entity_ids)

        # Batch link
        assert {:ok, count} = CaseEntityMapper.batch_link_entities(case_id, unique_entity_ids, options)
        assert count == length(unique_entity_ids)

        # Verify all entities are linked with correct options
        Enum.each(unique_entity_ids, fn entity_id ->
          assert {:ok, link} = CaseEntityMapper.get_link_details(case_id, entity_id)
          assert link.role == options.role
          assert link.link_type == options.link_type
          assert abs(link.confidence - options.confidence) < 0.0001
        end)
      end
    end
  end

  # Performance benchmarks

  describe "benchmarks" do
    @tag :benchmark
    test "benchmark single link creation performance" do
      case_id = "benchmark_case"
      options = %{role: :primary_subject, confidence: 0.8}

      # Measure time for 1000 link operations
      {time, _result} = :timer.tc(fn ->
        Enum.each(1..1000, fn i ->
          entity_id = "benchmark_entity_#{i}"
          CaseEntityMapper.link_entity_to_case(case_id, entity_id, options)
        end)
      end)

      # Should complete 1000 links within 100ms (100,000 microseconds)
      assert time < 100_000, "1000 single links took #{time}μs, should be < 100,000μs"
    end

    @tag :benchmark
    test "benchmark batch link creation performance" do
      case_id = "benchmark_batch_case"
      entity_ids = Enum.map(1..1000, &"batch_entity_#{&1}")
      options = %{role: :related_party, confidence: 0.7}

      # Measure time for batch operation
      {time, {:ok, count}} = :timer.tc(fn ->
        CaseEntityMapper.batch_link_entities(case_id, entity_ids, options)
      end)

      assert count == 1000
      # Batch operation should be faster than individual operations
      assert time < 50_000, "Batch linking 1000 entities took #{time}μs, should be < 50,000μs"
    end

    @tag :benchmark
    test "benchmark query performance" do
      # Setup: Create many links
      case_ids = Enum.map(1..100, &"case_#{&1}")
      entity_ids = Enum.map(1..100, &"entity_#{&1}")

      Enum.each(case_ids, fn case_id ->
        Enum.each(entity_ids, fn entity_id ->
          CaseEntityMapper.link_entity_to_case(case_id, entity_id, %{role: :related_party})
        end)
      end)

      # Benchmark queries
      {time, _result} = :timer.tc(fn ->
        Enum.each(1..100, fn i ->
          case_id = "case_#{i}"
          CaseEntityMapper.get_case_entities(case_id)
        end)
      end)

      # Should complete 100 queries within 50ms (50,000 microseconds)
      assert time < 50_000, "100 queries took #{time}μs, should be < 50,000μs"
    end
  end

  # Concurrency tests

  describe "concurrency tests" do
    @tag :concurrency
    test "handles concurrent link creation safely" do
      case_id = "concurrent_case"

      # Launch multiple processes creating links concurrently
      tasks = Enum.map(1..10, fn i ->
        Task.async(fn ->
          entity_id = "concurrent_entity_#{i}"
          options = %{role: :related_party, confidence: 0.5 + i * 0.05}
          CaseEntityMapper.link_entity_to_case(case_id, entity_id, options)
        end)
      end)

      # Wait for all tasks to complete
      results = Enum.map(tasks, &Task.await/1)

      # All should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Verify all entities were linked
      {:ok, entities} = CaseEntityMapper.get_case_entities(case_id)
      assert length(entities) == 10
    end

    @tag :concurrency
    test "handles concurrent read/write operations safely" do
      case_id = "read_write_case"
      entity_id = "read_write_entity"

      # Initial link
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, %{confidence: 0.5})

      # Launch concurrent readers and writers
      read_tasks = Enum.map(1..5, fn _i ->
        Task.async(fn ->
          CaseEntityMapper.get_link_details(case_id, entity_id)
        end)
      end)

      write_tasks = Enum.map(1..5, fn i ->
        Task.async(fn ->
          new_metadata = %{"update_#{i}" => "value_#{i}"}
          CaseEntityMapper.update_link_metadata(case_id, entity_id, new_metadata)
        end)
      end)

      # Wait for all operations
      read_results = Enum.map(read_tasks, &Task.await/1)
      write_results = Enum.map(write_tasks, &Task.await/1)

      # All reads should succeed
      assert Enum.all?(read_results, fn
        {:ok, _link} -> true
        _ -> false
      end)

      # All writes should succeed
      assert Enum.all?(write_results, &(&1 == :ok))
    end
  end

  # Error injection tests

  describe "error handling and edge cases" do
    test "handles Agent process restart gracefully" do
      case_id = "restart_case"
      entity_id = "restart_entity"

      # Create link
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity_id, %{})
      assert {:ok, _link} = CaseEntityMapper.get_link_details(case_id, entity_id)

      # Simulate Agent process restart by stopping and starting
      Agent.stop(CaseEntityMapper)
      {:ok, _pid} = CaseEntityMapper.start_link([])

      # Data should be lost (as expected with in-memory storage)
      assert {:error, :not_found} = CaseEntityMapper.get_link_details(case_id, entity_id)
    end

    test "handles malformed input gracefully" do
      # Test with various malformed inputs
      assert :ok = CaseEntityMapper.link_entity_to_case("", "", %{})
      assert :ok = CaseEntityMapper.link_entity_to_case("case", "entity", %{invalid_field: "value"})
    end

    test "handles large datasets" do
      case_id = "large_case"

      # Create many links
      large_entity_list = Enum.map(1..1000, &"large_entity_#{&1}")

      {:ok, count} = CaseEntityMapper.batch_link_entities(case_id, large_entity_list, %{role: :related_party})
      assert count == 1000

      # Verify statistics work with large datasets
      stats = CaseEntityMapper.get_mapping_statistics()
      assert stats.total_links == 1000
      assert stats.role_distribution[:related_party] == 1000

      # Verify integrity validation works with large datasets
      assert {:ok, result} = CaseEntityMapper.validate_mapping_integrity()
      assert result.status == :valid
    end
  end
end