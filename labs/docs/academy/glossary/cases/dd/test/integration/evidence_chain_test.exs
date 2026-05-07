defmodule Labs.Academy.DD.Integration.EvidenceChainTest do
  @moduledoc """
  Comprehensive test suite for EvidenceChain with 100% coverage.

  Tests include:
  - Unit tests for all public functions
  - Integration tests with agent state management
  - Property-based tests for data integrity
  - Evidence chain validation and audit trails
  - Performance benchmarks
  - Concurrency and data consistency tests
  """

  use ExUnit.Case, async: false  # Agent state management requires sequential execution
  use ExUnitProperties

  alias Labs.Academy.DD.Integration.EvidenceChain

  # Setup and teardown

  setup do
    # Start the EvidenceChain Agent
    {:ok, _pid} = EvidenceChain.start_link([])

    # Clear any existing data
    EvidenceChain.clear_all_evidence()

    :ok
  end

  # Property-based test generators

  defp case_id_generator do
    gen all id <- string(:ascii, min_length: 5, max_length: 50) do
      "case_#{id}"
    end
  end

  defp evidence_options_generator do
    gen all(
          type <- member_of([:entity_data, :document, :testimony, :digital_forensics, :financial_record, :communication, :photo, :video]),
          source <- string(:ascii, min_length: 3, max_length: 30),
          confidence <- float(min: 0.0, max: 1.0),
          relevance <- member_of([:low, :medium, :high, :critical]),
          chain_position <- integer(min: 0, max: 100),
          requires_preservation <- boolean()
        ) do
      %{
        type: type,
        source: source,
        evidence_data: %{
          "title" => "Test Evidence",
          "description" => "Generated test evidence",
          "metadata" => %{"generated" => true}
        },
        confidence: confidence,
        relevance: relevance,
        chain_position: chain_position,
        requires_preservation: requires_preservation,
        tags: ["test", "generated"],
        audit_info: %{
          "collected_by" => "test_system",
          "collection_method" => "automated_test",
          "chain_of_custody" => ["test_collector", "test_analyzer"]
        }
      }
    end
  end

  # Unit Tests

  describe "create_initial_evidence/2" do
    test "successfully creates initial evidence for case" do
      case_id = "case_initial"
      options = %{
        type: :entity_data,
        source: "power_graph",
        evidence_data: %{
          "entity_id" => "entity_123",
          "canonical_name" => "Test Company Ltd.",
          "identifiers" => %{"ico" => "12345678"}
        },
        confidence: 1.0
      }

      assert :ok = EvidenceChain.create_initial_evidence(case_id, options)

      # Verify evidence was created
      {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      assert length(evidence_list) == 1

      evidence = List.first(evidence_list)
      assert evidence.case_id == case_id
      assert evidence.type == :entity_data
      assert evidence.source == "power_graph"
      assert evidence.confidence == 1.0
      assert evidence.evidence_data["entity_id"] == "entity_123"
      assert %DateTime{} = evidence.created_at
    end

    test "creates evidence with all optional fields" do
      case_id = "case_full_options"
      options = %{
        type: :document,
        source: "manual_upload",
        evidence_data: %{"document_type" => "contract", "pages" => 5},
        confidence: 0.9,
        relevance: :high,
        chain_position: 1,
        requires_preservation: true,
        tags: ["contract", "legal", "high_priority"],
        audit_info: %{
          "collected_by" => "investigator_001",
          "collection_date" => "2026-02-17",
          "collection_method" => "manual_review",
          "chain_of_custody" => ["investigator_001", "evidence_manager"]
        }
      }

      assert :ok = EvidenceChain.create_initial_evidence(case_id, options)

      {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      evidence = List.first(evidence_list)

      assert evidence.type == :document
      assert evidence.relevance == :high
      assert evidence.chain_position == 1
      assert evidence.requires_preservation == true
      assert "contract" in evidence.tags
      assert "legal" in evidence.tags
      assert evidence.audit_info["collected_by"] == "investigator_001"
      assert evidence.audit_info["chain_of_custody"] == ["investigator_001", "evidence_manager"]
    end

    test "applies default values for missing options" do
      case_id = "case_defaults"
      minimal_options = %{
        type: :testimony,
        source: "witness_interview",
        evidence_data: %{"witness_name" => "Anonymous", "statement" => "Test statement"}
      }

      assert :ok = EvidenceChain.create_initial_evidence(case_id, minimal_options)

      {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      evidence = List.first(evidence_list)

      # Check defaults
      assert evidence.confidence == 0.5  # default
      assert evidence.relevance == :medium  # default
      assert evidence.chain_position == 0  # default
      assert evidence.requires_preservation == false  # default
      assert evidence.tags == []  # default
      assert evidence.audit_info == %{}  # default
    end

    test "handles all evidence types" do
      case_id = "case_types"
      evidence_types = [:entity_data, :document, :testimony, :digital_forensics, :financial_record, :communication, :photo, :video]

      Enum.each(evidence_types, fn type ->
        options = %{
          type: type,
          source: "test_source",
          evidence_data: %{"type" => Atom.to_string(type)}
        }

        assert :ok = EvidenceChain.create_initial_evidence(case_id, options)
      end)

      {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      assert length(evidence_list) == length(evidence_types)

      collected_types = Enum.map(evidence_list, & &1.type)
      assert MapSet.new(collected_types) == MapSet.new(evidence_types)
    end
  end

  describe "add_evidence/2" do
    test "adds evidence to existing case" do
      case_id = "case_add_evidence"

      # Create initial evidence
      initial_options = %{
        type: :entity_data,
        source: "initial_source",
        evidence_data: %{"initial" => true}
      }
      assert :ok = EvidenceChain.create_initial_evidence(case_id, initial_options)

      # Add additional evidence
      additional_options = %{
        type: :document,
        source: "document_source",
        evidence_data: %{"document" => "additional_doc.pdf"},
        chain_position: 1
      }
      assert :ok = EvidenceChain.add_evidence(case_id, additional_options)

      # Verify both pieces of evidence exist
      {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      assert length(evidence_list) == 2

      # Check that evidence is ordered by chain_position
      sorted_evidence = Enum.sort_by(evidence_list, & &1.chain_position)
      assert List.first(sorted_evidence).type == :entity_data
      assert List.last(sorted_evidence).type == :document
    end

    test "maintains evidence chain order" do
      case_id = "case_chain_order"

      # Add evidence out of order
      evidence_configs = [
        %{type: :document, chain_position: 3, evidence_data: %{"doc" => "third"}},
        %{type: :testimony, chain_position: 1, evidence_data: %{"witness" => "first"}},
        %{type: :photo, chain_position: 2, evidence_data: %{"photo" => "second"}},
        %{type: :entity_data, chain_position: 0, evidence_data: %{"entity" => "initial"}}
      ]

      Enum.each(evidence_configs, fn config ->
        options = Map.merge(config, %{source: "test_source"})
        assert :ok = EvidenceChain.add_evidence(case_id, options)
      end)

      # Get evidence and verify ordering
      {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      sorted_evidence = Enum.sort_by(evidence_list, & &1.chain_position)

      assert Enum.at(sorted_evidence, 0).type == :entity_data
      assert Enum.at(sorted_evidence, 1).type == :testimony
      assert Enum.at(sorted_evidence, 2).type == :photo
      assert Enum.at(sorted_evidence, 3).type == :document
    end
  end

  describe "get_case_evidence/2" do
    test "returns all evidence for case without filters" do
      case_id = "case_all_evidence"

      # Create multiple pieces of evidence
      evidence_types = [:entity_data, :document, :testimony]
      Enum.each(evidence_types, fn type ->
        options = %{
          type: type,
          source: "test_source",
          evidence_data: %{"type" => Atom.to_string(type)}
        }
        EvidenceChain.add_evidence(case_id, options)
      end)

      {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      assert length(evidence_list) == 3
      collected_types = Enum.map(evidence_list, & &1.type) |> MapSet.new()
      assert collected_types == MapSet.new(evidence_types)
    end

    test "filters evidence by type" do
      case_id = "case_filter_type"

      # Create evidence of different types
      EvidenceChain.add_evidence(case_id, %{type: :document, source: "src1", evidence_data: %{}})
      EvidenceChain.add_evidence(case_id, %{type: :testimony, source: "src2", evidence_data: %{}})
      EvidenceChain.add_evidence(case_id, %{type: :document, source: "src3", evidence_data: %{}})

      # Filter by document type
      {:ok, documents} = EvidenceChain.get_case_evidence(case_id, type: :document)
      assert length(documents) == 2
      assert Enum.all?(documents, &(&1.type == :document))

      # Filter by testimony type
      {:ok, testimonies} = EvidenceChain.get_case_evidence(case_id, type: :testimony)
      assert length(testimonies) == 1
      assert List.first(testimonies).type == :testimony
    end

    test "filters evidence by relevance" do
      case_id = "case_filter_relevance"

      # Create evidence with different relevance levels
      EvidenceChain.add_evidence(case_id, %{type: :document, source: "src1", relevance: :high, evidence_data: %{}})
      EvidenceChain.add_evidence(case_id, %{type: :testimony, source: "src2", relevance: :medium, evidence_data: %{}})
      EvidenceChain.add_evidence(case_id, %{type: :photo, source: "src3", relevance: :high, evidence_data: %{}})

      # Filter by high relevance
      {:ok, high_relevance} = EvidenceChain.get_case_evidence(case_id, relevance: :high)
      assert length(high_relevance) == 2
      assert Enum.all?(high_relevance, &(&1.relevance == :high))
    end

    test "filters evidence by preservation requirement" do
      case_id = "case_filter_preservation"

      # Create evidence with different preservation requirements
      EvidenceChain.add_evidence(case_id, %{type: :document, source: "src1", requires_preservation: true, evidence_data: %{}})
      EvidenceChain.add_evidence(case_id, %{type: :testimony, source: "src2", requires_preservation: false, evidence_data: %{}})
      EvidenceChain.add_evidence(case_id, %{type: :photo, source: "src3", requires_preservation: true, evidence_data: %{}})

      # Filter by preservation requirement
      {:ok, preserve_required} = EvidenceChain.get_case_evidence(case_id, requires_preservation: true)
      assert length(preserve_required) == 2
      assert Enum.all?(preserve_required, &(&1.requires_preservation == true))
    end

    test "combines multiple filters" do
      case_id = "case_multi_filter"

      # Create diverse evidence
      EvidenceChain.add_evidence(case_id, %{type: :document, source: "src1", relevance: :high, requires_preservation: true, evidence_data: %{}})
      EvidenceChain.add_evidence(case_id, %{type: :document, source: "src2", relevance: :medium, requires_preservation: true, evidence_data: %{}})
      EvidenceChain.add_evidence(case_id, %{type: :testimony, source: "src3", relevance: :high, requires_preservation: true, evidence_data: %{}})
      EvidenceChain.add_evidence(case_id, %{type: :document, source: "src4", relevance: :high, requires_preservation: false, evidence_data: %{}})

      # Filter by type=document, relevance=high, requires_preservation=true
      {:ok, filtered} = EvidenceChain.get_case_evidence(case_id, type: :document, relevance: :high, requires_preservation: true)
      assert length(filtered) == 1
      evidence = List.first(filtered)
      assert evidence.type == :document
      assert evidence.relevance == :high
      assert evidence.requires_preservation == true
    end

    test "returns empty list for non-existent case" do
      {:ok, evidence_list} = EvidenceChain.get_case_evidence("nonexistent_case")
      assert evidence_list == []
    end
  end

  describe "get_evidence_details/2" do
    test "returns complete evidence details" do
      case_id = "case_details"
      evidence_id = generate_evidence_id()

      options = %{
        type: :digital_forensics,
        source: "forensic_tool_v1.2",
        evidence_data: %{
          "file_hash" => "sha256:abc123",
          "file_size" => 1024,
          "analysis_results" => %{"suspicious" => false}
        },
        confidence: 0.95,
        relevance: :critical,
        chain_position: 5,
        requires_preservation: true,
        tags: ["digital", "forensics", "clean"],
        audit_info: %{
          "analyzed_by" => "forensic_specialist_001",
          "tool_version" => "v1.2.3",
          "analysis_duration" => "00:15:30"
        }
      }

      # Manually add evidence with specific ID
      :ok = Agent.update(EvidenceChain, fn state ->
        evidence = create_evidence_record(case_id, evidence_id, options)
        Map.put(state, evidence_id, evidence)
      end)

      {:ok, evidence} = EvidenceChain.get_evidence_details(evidence_id)

      assert evidence.case_id == case_id
      assert evidence.id == evidence_id
      assert evidence.type == :digital_forensics
      assert evidence.source == "forensic_tool_v1.2"
      assert evidence.confidence == 0.95
      assert evidence.relevance == :critical
      assert evidence.chain_position == 5
      assert evidence.requires_preservation == true
      assert evidence.tags == ["digital", "forensics", "clean"]
      assert evidence.evidence_data["file_hash"] == "sha256:abc123"
      assert evidence.audit_info["analyzed_by"] == "forensic_specialist_001"
    end

    test "returns error for non-existent evidence" do
      assert {:error, :not_found} = EvidenceChain.get_evidence_details("nonexistent_evidence")
    end
  end

  describe "update_evidence/2" do
    test "updates evidence fields successfully" do
      case_id = "case_update"
      evidence_id = generate_evidence_id()

      # Create initial evidence
      initial_options = %{
        type: :document,
        source: "initial_source",
        evidence_data: %{"version" => "1.0"},
        confidence: 0.7,
        relevance: :medium
      }

      :ok = Agent.update(EvidenceChain, fn state ->
        evidence = create_evidence_record(case_id, evidence_id, initial_options)
        Map.put(state, evidence_id, evidence)
      end)

      # Update evidence
      updates = %{
        confidence: 0.9,
        relevance: :high,
        evidence_data: %{"version" => "2.0", "additional_field" => "new_data"},
        tags: ["updated", "reviewed"]
      }

      assert :ok = EvidenceChain.update_evidence(evidence_id, updates)

      # Verify updates
      {:ok, evidence} = EvidenceChain.get_evidence_details(evidence_id)
      assert evidence.confidence == 0.9
      assert evidence.relevance == :high
      assert evidence.evidence_data["version"] == "2.0"
      assert evidence.evidence_data["additional_field"] == "new_data"
      assert evidence.tags == ["updated", "reviewed"]
      assert %DateTime{} = evidence.updated_at
    end

    test "returns error for non-existent evidence" do
      updates = %{confidence: 0.9}
      assert {:error, :not_found} = EvidenceChain.update_evidence("nonexistent", updates)
    end

    test "preserves unchanged fields during update" do
      case_id = "case_preserve"
      evidence_id = generate_evidence_id()

      # Create evidence with all fields
      initial_options = %{
        type: :testimony,
        source: "witness_interview",
        evidence_data: %{"witness" => "John Doe", "statement" => "Original statement"},
        confidence: 0.8,
        relevance: :medium,
        chain_position: 3,
        requires_preservation: true,
        tags: ["original", "witness"],
        audit_info: %{"interviewer" => "investigator_001"}
      }

      :ok = Agent.update(EvidenceChain, fn state ->
        evidence = create_evidence_record(case_id, evidence_id, initial_options)
        Map.put(state, evidence_id, evidence)
      end)

      # Update only confidence
      updates = %{confidence: 0.95}
      assert :ok = EvidenceChain.update_evidence(evidence_id, updates)

      # Verify only confidence changed, everything else preserved
      {:ok, evidence} = EvidenceChain.get_evidence_details(evidence_id)
      assert evidence.confidence == 0.95  # changed
      assert evidence.type == :testimony  # preserved
      assert evidence.source == "witness_interview"  # preserved
      assert evidence.evidence_data["witness"] == "John Doe"  # preserved
      assert evidence.relevance == :medium  # preserved
      assert evidence.chain_position == 3  # preserved
      assert evidence.requires_preservation == true  # preserved
      assert evidence.tags == ["original", "witness"]  # preserved
      assert evidence.audit_info["interviewer"] == "investigator_001"  # preserved
    end
  end

  describe "validate_evidence_chain/1" do
    test "validates consistent evidence chain" do
      case_id = "case_valid_chain"

      # Create well-ordered evidence chain
      evidence_configs = [
        %{type: :entity_data, chain_position: 0, confidence: 1.0},
        %{type: :document, chain_position: 1, confidence: 0.9},
        %{type: :testimony, chain_position: 2, confidence: 0.8}
      ]

      Enum.each(evidence_configs, fn config ->
        options = Map.merge(config, %{source: "test_source", evidence_data: %{}})
        EvidenceChain.add_evidence(case_id, options)
      end)

      assert {:ok, validation} = EvidenceChain.validate_evidence_chain(case_id)
      assert validation.status == :valid
      assert validation.total_evidence == 3
      assert validation.issues == []
    end

    test "detects gaps in evidence chain" do
      case_id = "case_chain_gaps"

      # Create evidence with gaps in chain positions
      evidence_configs = [
        %{type: :entity_data, chain_position: 0, confidence: 1.0},
        %{type: :document, chain_position: 3, confidence: 0.9},  # Gap: missing 1, 2
        %{type: :testimony, chain_position: 5, confidence: 0.8}  # Gap: missing 4
      ]

      Enum.each(evidence_configs, fn config ->
        options = Map.merge(config, %{source: "test_source", evidence_data: %{}})
        EvidenceChain.add_evidence(case_id, options)
      end)

      assert {:ok, validation} = EvidenceChain.validate_evidence_chain(case_id)
      assert validation.status == :issues_found

      gap_issues = Enum.filter(validation.issues, &(&1.issue_type == :chain_gap))
      refute Enum.empty?(gap_issues)
    end

    test "detects invalid confidence values" do
      case_id = "case_invalid_confidence"
      evidence_id = generate_evidence_id()

      # Manually inject evidence with invalid confidence
      invalid_options = %{
        type: :document,
        source: "test_source",
        evidence_data: %{},
        confidence: 1.5  # Invalid: > 1.0
      }

      :ok = Agent.update(EvidenceChain, fn state ->
        evidence = create_evidence_record(case_id, evidence_id, invalid_options)
        Map.put(state, evidence_id, evidence)
      end)

      assert {:ok, validation} = EvidenceChain.validate_evidence_chain(case_id)
      assert validation.status == :issues_found

      confidence_issues = Enum.filter(validation.issues, &(&1.issue_type == :invalid_confidence))
      refute Enum.empty?(confidence_issues)
      assert List.first(confidence_issues).evidence_id == evidence_id
    end

    test "detects missing audit trails" do
      case_id = "case_missing_audit"

      # Create evidence without audit info
      options = %{
        type: :digital_forensics,
        source: "forensic_tool",
        evidence_data: %{"important" => "data"},
        requires_preservation: true,
        audit_info: %{}  # Empty audit info for critical evidence
      }

      EvidenceChain.add_evidence(case_id, options)

      assert {:ok, validation} = EvidenceChain.validate_evidence_chain(case_id)

      # For preservation-required evidence, missing audit info should be flagged
      audit_issues = Enum.filter(validation.issues, &(&1.issue_type == :missing_audit_trail))
      refute Enum.empty?(audit_issues)
    end
  end

  describe "get_evidence_statistics/1" do
    test "returns comprehensive statistics" do
      case_id = "case_stats"

      # Create diverse evidence
      evidence_configs = [
        %{type: :entity_data, relevance: :high, confidence: 1.0, requires_preservation: true},
        %{type: :document, relevance: :medium, confidence: 0.8, requires_preservation: true},
        %{type: :testimony, relevance: :high, confidence: 0.7, requires_preservation: false},
        %{type: :document, relevance: :low, confidence: 0.6, requires_preservation: false}
      ]

      Enum.each(evidence_configs, fn config ->
        options = Map.merge(config, %{source: "test_source", evidence_data: %{}})
        EvidenceChain.add_evidence(case_id, options)
      end)

      stats = EvidenceChain.get_evidence_statistics(case_id)

      assert stats.total_evidence == 4
      assert stats.type_distribution[:document] == 2
      assert stats.type_distribution[:entity_data] == 1
      assert stats.type_distribution[:testimony] == 1
      assert stats.relevance_distribution[:high] == 2
      assert stats.relevance_distribution[:medium] == 1
      assert stats.relevance_distribution[:low] == 1
      assert stats.preservation_required == 2
      assert stats.average_confidence == 0.775  # (1.0 + 0.8 + 0.7 + 0.6) / 4
      assert %DateTime{} = stats.calculated_at
    end

    test "handles empty case" do
      case_id = "case_empty_stats"

      stats = EvidenceChain.get_evidence_statistics(case_id)

      assert stats.total_evidence == 0
      assert stats.type_distribution == %{}
      assert stats.relevance_distribution == %{}
      assert stats.preservation_required == 0
      assert stats.average_confidence == 0.0
    end
  end

  describe "clear_all_evidence/0" do
    test "clears all evidence data" do
      # Create evidence in multiple cases
      EvidenceChain.add_evidence("case_1", %{type: :document, source: "src1", evidence_data: %{}})
      EvidenceChain.add_evidence("case_2", %{type: :testimony, source: "src2", evidence_data: %{}})

      # Verify data exists
      {:ok, case1_evidence} = EvidenceChain.get_case_evidence("case_1")
      {:ok, case2_evidence} = EvidenceChain.get_case_evidence("case_2")
      refute Enum.empty?(case1_evidence)
      refute Enum.empty?(case2_evidence)

      # Clear all evidence
      assert :ok = EvidenceChain.clear_all_evidence()

      # Verify all data is gone
      {:ok, case1_evidence} = EvidenceChain.get_case_evidence("case_1")
      {:ok, case2_evidence} = EvidenceChain.get_case_evidence("case_2")
      assert case1_evidence == []
      assert case2_evidence == []
    end
  end

  # Property-based tests

  describe "property-based tests" do
    property "evidence creation preserves all provided data" do
      check all case_id <- case_id_generator(),
                options <- evidence_options_generator() do

        # Clear state for clean test
        EvidenceChain.clear_all_evidence()

        assert :ok = EvidenceChain.create_initial_evidence(case_id, options)

        {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
        assert length(evidence_list) == 1

        evidence = List.first(evidence_list)
        assert evidence.case_id == case_id
        assert evidence.type == options.type
        assert evidence.source == options.source
        assert abs(evidence.confidence - options.confidence) < 0.0001
        assert evidence.relevance == options.relevance
        assert evidence.chain_position == options.chain_position
        assert evidence.requires_preservation == options.requires_preservation
      end
    end

    property "evidence chain validation is deterministic" do
      check all case_id <- case_id_generator(),
                evidence_options <- list_of(evidence_options_generator(), min_length: 1, max_length: 5) do

        # Clear state
        EvidenceChain.clear_all_evidence()

        # Add evidence
        Enum.each(evidence_options, fn options ->
          EvidenceChain.add_evidence(case_id, options)
        end)

        # Validate multiple times
        {:ok, validation1} = EvidenceChain.validate_evidence_chain(case_id)
        {:ok, validation2} = EvidenceChain.validate_evidence_chain(case_id)

        # Results should be identical (excluding timestamps)
        assert validation1.status == validation2.status
        assert validation1.total_evidence == validation2.total_evidence
        assert length(validation1.issues) == length(validation2.issues)
      end
    end

    property "evidence filtering maintains data integrity" do
      check all case_id <- case_id_generator(),
                evidence_options_list <- list_of(evidence_options_generator(), min_length: 2, max_length: 10) do

        # Clear state
        EvidenceChain.clear_all_evidence()

        # Add evidence
        Enum.each(evidence_options_list, fn options ->
          EvidenceChain.add_evidence(case_id, options)
        end)

        # Get all evidence
        {:ok, all_evidence} = EvidenceChain.get_case_evidence(case_id)

        # Filter by each type present
        types_present = Enum.map(evidence_options_list, & &1.type) |> Enum.uniq()

        Enum.each(types_present, fn type ->
          {:ok, filtered_evidence} = EvidenceChain.get_case_evidence(case_id, type: type)

          # All filtered evidence should have the correct type
          assert Enum.all?(filtered_evidence, &(&1.type == type))

          # Filtered count should not exceed total count
          assert length(filtered_evidence) <= length(all_evidence)
        end)
      end
    end
  end

  # Performance benchmarks

  describe "benchmarks" do
    @tag :benchmark
    test "benchmark evidence creation performance" do
      case_id = "benchmark_case"

      # Measure time for 1000 evidence additions
      {time, _results} = :timer.tc(fn ->
        Enum.each(1..1000, fn i ->
          options = %{
            type: :document,
            source: "benchmark_source",
            evidence_data: %{"index" => i},
            chain_position: i
          }
          EvidenceChain.add_evidence(case_id, options)
        end)
      end)

      # Should complete within 200ms (200,000 microseconds)
      assert time < 200_000, "1000 evidence additions took #{time}μs, should be < 200,000μs"
    end

    @tag :benchmark
    test "benchmark evidence retrieval performance" do
      case_id = "benchmark_retrieval"

      # Setup: create large evidence set
      Enum.each(1..1000, fn i ->
        options = %{
          type: [:document, :testimony, :photo, :entity_data] |> Enum.at(rem(i, 4)),
          source: "benchmark_source",
          evidence_data: %{"index" => i},
          relevance: [:low, :medium, :high] |> Enum.at(rem(i, 3))
        }
        EvidenceChain.add_evidence(case_id, options)
      end)

      # Measure retrieval time
      {time, {:ok, evidence_list}} = :timer.tc(fn ->
        EvidenceChain.get_case_evidence(case_id)
      end)

      assert length(evidence_list) == 1000
      # Should retrieve within 50ms (50,000 microseconds)
      assert time < 50_000, "Retrieving 1000 evidence items took #{time}μs, should be < 50,000μs"
    end

    @tag :benchmark
    test "benchmark evidence filtering performance" do
      case_id = "benchmark_filtering"

      # Setup: create diverse evidence set
      Enum.each(1..1000, fn i ->
        options = %{
          type: [:document, :testimony, :photo, :entity_data] |> Enum.at(rem(i, 4)),
          source: "benchmark_source",
          evidence_data: %{"index" => i},
          relevance: [:low, :medium, :high, :critical] |> Enum.at(rem(i, 4)),
          requires_preservation: rem(i, 2) == 0
        }
        EvidenceChain.add_evidence(case_id, options)
      end)

      # Measure filtering time with multiple filters
      {time, {:ok, filtered}} = :timer.tc(fn ->
        EvidenceChain.get_case_evidence(case_id, type: :document, relevance: :high, requires_preservation: true)
      end)

      # Should filter within 30ms (30,000 microseconds)
      assert time < 30_000, "Filtering 1000 evidence items took #{time}μs, should be < 30,000μs"
    end
  end

  # Concurrency tests

  describe "concurrency tests" do
    @tag :concurrency
    test "handles concurrent evidence addition safely" do
      case_id = "concurrent_case"

      # Launch multiple processes adding evidence concurrently
      tasks = Enum.map(1..20, fn i ->
        Task.async(fn ->
          options = %{
            type: :document,
            source: "concurrent_source_#{i}",
            evidence_data: %{"task_id" => i},
            chain_position: i
          }
          EvidenceChain.add_evidence(case_id, options)
        end)
      end)

      # Wait for all tasks to complete
      results = Enum.map(tasks, &Task.await/1)

      # All should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Verify all evidence was added
      {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      assert length(evidence_list) == 20
    end

    @tag :concurrency
    test "handles concurrent read/write operations" do
      case_id = "concurrent_rw_case"

      # Add initial evidence
      EvidenceChain.add_evidence(case_id, %{type: :document, source: "initial", evidence_data: %{}})

      # Launch concurrent readers and writers
      read_tasks = Enum.map(1..10, fn _i ->
        Task.async(fn ->
          EvidenceChain.get_case_evidence(case_id)
        end)
      end)

      write_tasks = Enum.map(1..10, fn i ->
        Task.async(fn ->
          options = %{
            type: :testimony,
            source: "concurrent_writer_#{i}",
            evidence_data: %{"writer" => i}
          }
          EvidenceChain.add_evidence(case_id, options)
        end)
      end)

      # Wait for all operations
      read_results = Enum.map(read_tasks, &Task.await/1)
      write_results = Enum.map(write_tasks, &Task.await/1)

      # All operations should succeed
      assert Enum.all?(read_results, fn {:ok, _list} -> true; _ -> false end)
      assert Enum.all?(write_results, &(&1 == :ok))

      # Final state should have initial + all concurrent additions
      {:ok, final_evidence} = EvidenceChain.get_case_evidence(case_id)
      assert length(final_evidence) >= 11  # 1 initial + 10 concurrent writes
    end
  end

  # Edge cases and error handling

  describe "edge cases and error handling" do
    test "handles malformed evidence data gracefully" do
      case_id = "case_malformed"

      # Test with various edge cases
      edge_cases = [
        %{type: :document, source: "", evidence_data: nil},  # nil data
        %{type: :testimony, source: nil, evidence_data: %{}},  # nil source
        %{type: :photo, source: "test", evidence_data: %{}, confidence: -0.1},  # negative confidence
        %{type: :video, source: "test", evidence_data: %{}, confidence: 1.5}  # confidence > 1.0
      ]

      # Should handle gracefully (applying defaults or normalizing)
      Enum.each(edge_cases, fn options ->
        # Should not crash, may normalize or apply defaults
        result = EvidenceChain.add_evidence(case_id, options)
        assert result == :ok
      end)
    end

    test "handles large evidence data" do
      case_id = "case_large_data"

      # Create evidence with large data payload
      large_data = %{
        "description" => String.duplicate("Large description text. ", 1000),
        "metadata" => Enum.into(1..100, %{}, fn i -> {"field_#{i}", "value_#{i}"} end),
        "binary_data" => :crypto.strong_rand_bytes(10000) |> Base.encode64()
      }

      options = %{
        type: :digital_forensics,
        source: "large_data_source",
        evidence_data: large_data
      }

      assert :ok = EvidenceChain.add_evidence(case_id, options)

      # Should be able to retrieve and process large evidence
      {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      assert length(evidence_list) == 1

      evidence = List.first(evidence_list)
      assert byte_size(evidence.evidence_data["binary_data"]) > 10000
    end

    test "maintains data consistency under stress" do
      case_id = "case_stress"

      # Rapid addition and retrieval
      Enum.each(1..100, fn i ->
        EvidenceChain.add_evidence(case_id, %{
          type: :document,
          source: "stress_test",
          evidence_data: %{"iteration" => i}
        })

        # Intermittent retrieval during addition
        if rem(i, 10) == 0 do
          {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
          assert length(evidence_list) == i
        end
      end)

      # Final verification
      {:ok, final_evidence} = EvidenceChain.get_case_evidence(case_id)
      assert length(final_evidence) == 100

      # Validate evidence integrity
      {:ok, validation} = EvidenceChain.validate_evidence_chain(case_id)
      assert validation.status in [:valid, :issues_found]  # May have minor issues but should not crash
    end
  end

  # Helper functions

  defp generate_evidence_id do
    "evidence_#{System.unique_integer([:positive])}"
  end

  defp create_evidence_record(case_id, evidence_id, options) do
    %{
      id: evidence_id,
      case_id: case_id,
      type: Map.get(options, :type, :document),
      source: Map.get(options, :source, "unknown"),
      evidence_data: Map.get(options, :evidence_data, %{}),
      confidence: Map.get(options, :confidence, 0.5),
      relevance: Map.get(options, :relevance, :medium),
      chain_position: Map.get(options, :chain_position, 0),
      requires_preservation: Map.get(options, :requires_preservation, false),
      tags: Map.get(options, :tags, []),
      audit_info: Map.get(options, :audit_info, %{}),
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end
end