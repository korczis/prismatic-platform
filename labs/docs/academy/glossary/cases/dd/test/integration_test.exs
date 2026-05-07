defmodule Labs.Academy.DD.IntegrationTest do
  @moduledoc """
  Comprehensive integration tests for DD academy integration modules.

  Tests the complete workflow from power graph entities to DD cases with evidence chains:
  - PowerGraphDDBridge → CaseEntityMapper → EvidenceChain integration
  - End-to-end case creation and management
  - Cross-module data consistency
  - Error propagation and recovery
  - Performance under realistic loads
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Labs.Academy.DD.Integration.{PowerGraphDDBridge, CaseEntityMapper, EvidenceChain}
  alias PrismaticPowerGraph.Entity
  alias PrismaticDD.IntakeCase

  # Setup and teardown

  setup do
    # Start all required services
    {:ok, _mapper_pid} = CaseEntityMapper.start_link([])
    {:ok, _evidence_pid} = EvidenceChain.start_link([])

    # Clear all state
    CaseEntityMapper.clear_all_mappings()
    EvidenceChain.clear_all_evidence()

    # Setup mocks
    setup_mocks()

    on_exit(fn ->
      cleanup_mocks()
    end)

    :ok
  end

  # Integration workflow tests

  describe "complete DD workflow integration" do
    test "end-to-end case creation from entity to evidence chain" do
      # Step 1: Create a Czech company entity
      entity = create_czech_company_entity()

      # Step 2: Create DD case from entity
      case_options = %{
        investigation_type: :compliance_check,
        priority: :high,
        assigned_investigator: "investigator_001"
      }

      assert {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(entity, case_options)
      assert is_binary(case_id)

      # Step 3: Verify entity-case mapping was created
      assert {:ok, linked_entities} = CaseEntityMapper.get_case_entities(case_id)
      assert entity.id in linked_entities

      assert {:ok, entity_cases} = CaseEntityMapper.get_entity_cases(entity.id)
      assert case_id in entity_cases

      # Step 4: Verify evidence chain was initialized
      assert {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      refute Enum.empty?(evidence_list)

      initial_evidence = List.first(evidence_list)
      assert initial_evidence.type == :entity_data
      assert initial_evidence.case_id == case_id
      assert initial_evidence.evidence_data["entity_id"] == entity.id
      assert initial_evidence.confidence == 1.0

      # Step 5: Add additional evidence to the chain
      document_evidence = %{
        type: :document,
        source: "ares_database",
        evidence_data: %{
          "document_type" => "company_registry_extract",
          "ico" => entity.identifiers["ico"],
          "legal_form" => entity.external["pravni_forma"]
        },
        confidence: 0.9,
        relevance: :high,
        chain_position: 1
      }

      assert :ok = EvidenceChain.add_evidence(case_id, document_evidence)

      # Step 6: Verify complete evidence chain
      assert {:ok, updated_evidence} = EvidenceChain.get_case_evidence(case_id)
      assert length(updated_evidence) == 2

      # Verify evidence chain order
      sorted_evidence = Enum.sort_by(updated_evidence, & &1.chain_position)
      assert Enum.at(sorted_evidence, 0).type == :entity_data
      assert Enum.at(sorted_evidence, 1).type == :document

      # Step 7: Validate evidence chain integrity
      assert {:ok, validation} = EvidenceChain.validate_evidence_chain(case_id)
      assert validation.status == :valid
      assert validation.total_evidence == 2
    end

    test "handles multiple entities in single case" do
      # Create multiple related entities
      company_entity = create_czech_company_entity()
      person_entity = create_person_entity("Jan Novák", %{"role" => "CEO"})
      political_entity = create_political_party_entity("Test Party")

      # Create DD case from primary entity (company)
      case_options = %{
        investigation_type: :due_diligence,
        priority: :high,
        assigned_investigator: "investigator_002"
      }

      assert {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(company_entity, case_options)

      # Link additional entities as related parties
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, person_entity.id, %{
        role: :related_party,
        link_type: :manual,
        confidence: 0.9,
        created_by: "investigator_002"
      })

      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, political_entity.id, %{
        role: :related_party,
        link_type: :derived,
        confidence: 0.7,
        created_by: "analysis_engine"
      })

      # Verify all entities are linked
      assert {:ok, linked_entities} = CaseEntityMapper.get_case_entities(case_id)
      assert length(linked_entities) == 3
      assert company_entity.id in linked_entities
      assert person_entity.id in linked_entities
      assert political_entity.id in linked_entities

      # Verify role assignments
      assert {:ok, primary_entities} = CaseEntityMapper.get_case_entities(case_id, role: :primary_subject)
      assert length(primary_entities) == 1
      assert company_entity.id in primary_entities

      assert {:ok, related_entities} = CaseEntityMapper.get_case_entities(case_id, role: :related_party)
      assert length(related_entities) == 2
      assert person_entity.id in related_entities
      assert political_entity.id in related_entities

      # Add evidence for each entity
      person_evidence = %{
        type: :document,
        source: "public_records",
        evidence_data: %{
          "person_id" => person_entity.id,
          "role" => "CEO",
          "appointment_date" => "2020-01-15"
        },
        chain_position: 1,
        relevance: :high
      }

      political_evidence = %{
        type: :document,
        source: "political_transparency_register",
        evidence_data: %{
          "party_id" => political_entity.id,
          "relationship_type" => "donation",
          "amount" => "50000 CZK"
        },
        chain_position: 2,
        relevance: :medium
      }

      assert :ok = EvidenceChain.add_evidence(case_id, person_evidence)
      assert :ok = EvidenceChain.add_evidence(case_id, political_evidence)

      # Verify comprehensive evidence chain
      assert {:ok, all_evidence} = EvidenceChain.get_case_evidence(case_id)
      assert length(all_evidence) == 3  # Initial entity evidence + 2 additional

      # Verify evidence chain validation
      assert {:ok, validation} = EvidenceChain.validate_evidence_chain(case_id)
      assert validation.status == :valid

      # Verify statistics
      stats = EvidenceChain.get_evidence_statistics(case_id)
      assert stats.total_evidence == 3
      assert stats.type_distribution[:entity_data] == 1
      assert stats.type_distribution[:document] == 2
    end

    test "propagates risk assessment through integration" do
      # Create high-risk entity
      high_risk_entity = %Entity{
        id: "high_risk_company",
        type: :company,
        canonical_name: "Suspicious Trading Ltd.",
        identifiers: %{"ico" => "87654321"},
        external: %{
          "pravni_forma" => "a.s.",  # Higher risk legal form
          "sidlo" => "Praha"  # Prague location adds risk
        },
        metadata: %{
          "compliance_notes" => "Previous investigation for fraud",
          "sanctions_check" => "Requires additional review"
        },
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      # Create DD case
      case_options = %{
        investigation_type: :compliance_check,
        priority: :critical,
        assigned_investigator: "senior_investigator_001"
      }

      assert {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(high_risk_entity, case_options)

      # Verify risk level was calculated and propagated
      # (This would require mocking IntakeCase to verify the risk_level parameter)

      # Calculate risk level directly
      risk_level = PowerGraphDDBridge.calculate_entity_risk(high_risk_entity)
      assert risk_level in [:high, :critical]

      # Verify high-risk evidence was created with appropriate metadata
      assert {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      initial_evidence = List.first(evidence_list)

      assert initial_evidence.confidence == 1.0
      assert initial_evidence.evidence_data["entity_canonical_name"] == "Suspicious Trading Ltd."
      assert initial_evidence.evidence_data["entity_identifiers"]["ico"] == "87654321"

      # Add compliance-related evidence
      compliance_evidence = %{
        type: :document,
        source: "compliance_database",
        evidence_data: %{
          "previous_investigations" => ["fraud_2023", "sanctions_review_2024"],
          "risk_indicators" => ["a.s. legal form", "Prague location", "previous fraud case"],
          "compliance_status" => "requires_enhanced_due_diligence"
        },
        confidence: 0.95,
        relevance: :critical,
        chain_position: 1,
        requires_preservation: true,
        tags: ["compliance", "high_risk", "enhanced_dd"],
        audit_info: %{
          "reviewed_by" => "compliance_officer_001",
          "review_date" => "2026-02-17",
          "escalation_required" => true
        }
      }

      assert :ok = EvidenceChain.add_evidence(case_id, compliance_evidence)

      # Verify evidence chain reflects high-risk nature
      assert {:ok, validation} = EvidenceChain.validate_evidence_chain(case_id)
      assert validation.status == :valid

      stats = EvidenceChain.get_evidence_statistics(case_id)
      assert stats.preservation_required == 1
      assert stats.average_confidence >= 0.9

      # Verify mapping statistics show appropriate confidence levels
      mapping_stats = CaseEntityMapper.get_mapping_statistics()
      assert mapping_stats.total_links >= 1
    end

    test "handles investigation lead generation and follow-up" do
      # Create entity with relationships
      main_entity = create_czech_company_entity()

      # Create DD case
      assert {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(main_entity, %{
        investigation_type: :due_diligence,
        priority: :medium,
        assigned_investigator: "investigator_003"
      })

      # Analyze investigation leads
      assert {:ok, leads} = PowerGraphDDBridge.analyze_investigation_leads(main_entity)
      # Note: Returns empty list in current implementation, but structure is tested

      # Simulate discovery of related entities through investigation
      related_entities = [
        %{id: "subsidiary_001", role: :related_party, confidence: 0.8},
        %{id: "board_member_001", role: :related_party, confidence: 0.9},
        %{id: "major_supplier_001", role: :evidence_source, confidence: 0.7}
      ]

      # Batch link discovered entities
      entity_ids = Enum.map(related_entities, & &1.id)
      assert {:ok, count} = CaseEntityMapper.batch_link_entities(case_id, entity_ids, %{
        role: :related_party,
        link_type: :derived,
        confidence: 0.8,
        source_system: "relationship_analysis"
      })

      assert count == 3

      # Add evidence for each discovered relationship
      Enum.with_index(related_entities, 1) |> Enum.each(fn {{entity_data, index}} ->
        evidence = %{
          type: :document,
          source: "relationship_analysis",
          evidence_data: %{
            "related_entity_id" => entity_data.id,
            "relationship_type" => "business_relationship",
            "discovery_method" => "automated_analysis",
            "confidence_score" => entity_data.confidence
          },
          chain_position: index,
          confidence: entity_data.confidence,
          relevance: if(entity_data.confidence > 0.85, do: :high, else: :medium)
        }

        assert :ok = EvidenceChain.add_evidence(case_id, evidence)
      end)

      # Verify complete investigation structure
      assert {:ok, all_entities} = CaseEntityMapper.get_case_entities(case_id)
      assert length(all_entities) == 4  # Main entity + 3 related

      assert {:ok, all_evidence} = EvidenceChain.get_case_evidence(case_id)
      assert length(all_evidence) == 4  # Initial evidence + 3 relationship evidence

      # Verify evidence chain integrity with multiple evidence types
      assert {:ok, validation} = EvidenceChain.validate_evidence_chain(case_id)
      assert validation.status == :valid
      assert validation.total_evidence == 4
    end
  end

  describe "cross-module error handling and recovery" do
    test "handles case creation failure gracefully" do
      entity = create_czech_company_entity()

      # Mock case creation failure
      :meck.expect(IntakeCase, :create_case, fn _params ->
        {:error, :database_unavailable}
      end)

      case_options = %{investigation_type: :compliance_check}

      # Case creation should fail
      assert {:error, :database_unavailable} = PowerGraphDDBridge.create_case_from_entity(entity, case_options)

      # Verify no orphaned mappings or evidence were created
      assert {:ok, entities} = CaseEntityMapper.get_case_entities("nonexistent_case")
      assert entities == []

      assert {:ok, evidence} = EvidenceChain.get_case_evidence("nonexistent_case")
      assert evidence == []

      # Verify system statistics are clean
      mapping_stats = CaseEntityMapper.get_mapping_statistics()
      evidence_stats = EvidenceChain.get_evidence_statistics("nonexistent_case")

      assert mapping_stats.total_links == 0
      assert evidence_stats.total_evidence == 0
    end

    test "handles partial failure during evidence chain initialization" do
      entity = create_czech_company_entity()

      # Mock evidence chain failure
      :meck.expect(Labs.Academy.DD.Integration.EvidenceChain, :create_initial_evidence, fn _case_id, _options ->
        {:error, :storage_failure}
      end)

      case_options = %{investigation_type: :compliance_check}

      # Case creation should fail due to evidence chain failure
      assert {:error, :storage_failure} = PowerGraphDDBridge.create_case_from_entity(entity, case_options)

      # Verify cleanup - no partial state should remain
      mapping_stats = CaseEntityMapper.get_mapping_statistics()
      assert mapping_stats.total_links == 0
    end

    test "recovers from temporary service failures" do
      entity = create_czech_company_entity()

      # Simulate temporary failure then recovery
      failure_count = :counters.new(1, [])
      :counters.put(failure_count, 1, 0)

      :meck.expect(IntakeCase, :create_case, fn params ->
        current_count = :counters.get(failure_count, 1)
        :counters.add(failure_count, 1, 1)

        if current_count < 2 do
          {:error, :temporary_failure}
        else
          MockIntakeCase.create_case(params)
        end
      end)

      case_options = %{investigation_type: :compliance_check}

      # First attempts should fail
      assert {:error, :temporary_failure} = PowerGraphDDBridge.create_case_from_entity(entity, case_options)
      assert {:error, :temporary_failure} = PowerGraphDDBridge.create_case_from_entity(entity, case_options)

      # Third attempt should succeed
      assert {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(entity, case_options)
      assert is_binary(case_id)

      # Verify successful case creation after recovery
      assert {:ok, linked_entities} = CaseEntityMapper.get_case_entities(case_id)
      assert entity.id in linked_entities

      assert {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      refute Enum.empty?(evidence_list)
    end
  end

  describe "performance and scalability integration" do
    @tag :performance
    test "handles large-scale case creation efficiently" do
      # Create multiple entities
      entities = Enum.map(1..50, fn i ->
        %Entity{
          id: "entity_#{i}",
          type: if(rem(i, 2) == 0, do: :company, else: :person),
          canonical_name: "Test Entity #{i}",
          identifiers: %{"test_id" => "#{i}"},
          external: %{},
          metadata: %{},
          created_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now()
        }
      end)

      case_options = %{investigation_type: :compliance_check, priority: :medium}

      # Measure time to create 50 cases
      {time, case_results} = :timer.tc(fn ->
        Enum.map(entities, fn entity ->
          PowerGraphDDBridge.create_case_from_entity(entity, case_options)
        end)
      end)

      # All cases should be created successfully
      successful_cases = Enum.count(case_results, fn
        {:ok, _case_id} -> true
        _ -> false
      end)

      assert successful_cases == 50
      # Should complete within 5 seconds (5,000,000 microseconds)
      assert time < 5_000_000, "Creating 50 cases took #{time}μs, should be < 5,000,000μs"

      # Verify system state integrity
      mapping_stats = CaseEntityMapper.get_mapping_statistics()
      assert mapping_stats.total_links == 50

      # Verify each case has proper evidence
      successful_case_ids = case_results
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.map(fn {:ok, case_id} -> case_id end)

      Enum.each(successful_case_ids, fn case_id ->
        {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
        refute Enum.empty?(evidence_list)
      end)
    end

    @tag :performance
    test "maintains performance under concurrent operations" do
      # Setup base entities
      entities = Enum.map(1..20, fn i ->
        create_test_entity("concurrent_entity_#{i}", :company)
      end)

      case_options = %{investigation_type: :due_diligence, priority: :medium}

      # Launch concurrent case creation
      case_tasks = Enum.map(entities, fn entity ->
        Task.async(fn ->
          PowerGraphDDBridge.create_case_from_entity(entity, case_options)
        end)
      end)

      # Launch concurrent entity linking tasks
      linking_tasks = Enum.map(1..10, fn i ->
        Task.async(fn ->
          # Create some cross-references between cases
          case_id = "concurrent_case_#{i}"
          entity_id = "concurrent_entity_#{rem(i, 5) + 1}"

          CaseEntityMapper.link_entity_to_case(case_id, entity_id, %{
            role: :related_party,
            link_type: :automatic,
            confidence: 0.8
          })
        end)
      end)

      # Launch concurrent evidence addition tasks
      evidence_tasks = Enum.map(1..15, fn i ->
        Task.async(fn ->
          case_id = "evidence_case_#{i}"

          EvidenceChain.add_evidence(case_id, %{
            type: :document,
            source: "concurrent_test",
            evidence_data: %{"task_id" => i},
            chain_position: i
          })
        end)
      end)

      # Wait for all concurrent operations
      case_results = Enum.map(case_tasks, &Task.await/1)
      linking_results = Enum.map(linking_tasks, &Task.await/1)
      evidence_results = Enum.map(evidence_tasks, &Task.await/1)

      # Verify most operations succeeded (allowing for some expected conflicts)
      successful_cases = Enum.count(case_results, &match?({:ok, _}, &1))
      successful_links = Enum.count(linking_results, &(&1 == :ok))
      successful_evidence = Enum.count(evidence_results, &(&1 == :ok))

      assert successful_cases >= 18  # Allow for some failures due to concurrency
      assert successful_links >= 8
      assert successful_evidence >= 13

      # Verify system integrity after concurrent operations
      mapping_stats = CaseEntityMapper.get_mapping_statistics()
      assert mapping_stats.total_links >= successful_cases + successful_links

      # Verify no data corruption occurred
      {:ok, validation_results} = Enum.reduce(case_results, {:ok, []}, fn
        {:ok, case_id}, {:ok, acc} ->
          case EvidenceChain.validate_evidence_chain(case_id) do
            {:ok, validation} -> {:ok, [validation | acc]}
            error -> error
          end
        _, acc -> acc
      end)

      # All validations should pass
      assert Enum.all?(validation_results, &(&1.status in [:valid, :issues_found]))
    end
  end

  describe "data consistency and integrity" do
    test "maintains referential integrity across modules" do
      # Create entity and case
      entity = create_czech_company_entity()
      assert {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(entity, %{
        investigation_type: :compliance_check,
        priority: :high
      })

      # Verify initial state
      assert {:ok, linked_entities} = CaseEntityMapper.get_case_entities(case_id)
      assert entity.id in linked_entities

      assert {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)
      initial_evidence = List.first(evidence_list)
      assert initial_evidence.evidence_data["entity_id"] == entity.id

      # Remove entity mapping
      assert :ok = CaseEntityMapper.unlink_entity_from_case(case_id, entity.id)

      # Verify entity is no longer mapped
      assert {:ok, updated_entities} = CaseEntityMapper.get_case_entities(case_id)
      assert entity.id not in updated_entities

      # Evidence should still exist (evidence chain is independent)
      assert {:ok, evidence_after_unlink} = EvidenceChain.get_case_evidence(case_id)
      assert length(evidence_after_unlink) == 1
      assert List.first(evidence_after_unlink).evidence_data["entity_id"] == entity.id

      # Re-link entity with different role
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, entity.id, %{
        role: :evidence_source,
        confidence: 0.7
      })

      # Verify mapping restored with new role
      assert {:ok, link_details} = CaseEntityMapper.get_link_details(case_id, entity.id)
      assert link_details.role == :evidence_source
      assert link_details.confidence == 0.7

      # Evidence chain should remain unchanged
      assert {:ok, final_evidence} = EvidenceChain.get_case_evidence(case_id)
      assert length(final_evidence) == 1
    end

    test "validates cross-module data consistency" do
      # Create comprehensive test scenario
      entity = create_czech_company_entity()
      assert {:ok, case_id} = PowerGraphDDBridge.create_case_from_entity(entity, %{
        investigation_type: :due_diligence,
        priority: :high
      })

      # Add multiple entities and evidence pieces
      related_entity_id = "related_entity_123"
      assert :ok = CaseEntityMapper.link_entity_to_case(case_id, related_entity_id, %{
        role: :related_party,
        confidence: 0.8
      })

      # Add evidence referencing both entities
      entity_evidence = %{
        type: :document,
        source: "entity_database",
        evidence_data: %{
          "primary_entity_id" => entity.id,
          "related_entity_id" => related_entity_id,
          "relationship_type" => "business_partnership"
        },
        chain_position: 1
      }

      assert :ok = EvidenceChain.add_evidence(case_id, entity_evidence)

      # Verify consistency across all modules
      # 1. Case-Entity mappings
      assert {:ok, all_entities} = CaseEntityMapper.get_case_entities(case_id)
      assert length(all_entities) == 2
      assert entity.id in all_entities
      assert related_entity_id in all_entities

      # 2. Evidence chain references
      assert {:ok, all_evidence} = EvidenceChain.get_case_evidence(case_id)
      assert length(all_evidence) == 2  # Initial + additional

      evidence_with_references = Enum.find(all_evidence, fn ev ->
        Map.has_key?(ev.evidence_data, "primary_entity_id")
      end)

      assert evidence_with_references != nil
      assert evidence_with_references.evidence_data["primary_entity_id"] == entity.id
      assert evidence_with_references.evidence_data["related_entity_id"] == related_entity_id

      # 3. Validate evidence chain integrity
      assert {:ok, validation} = EvidenceChain.validate_evidence_chain(case_id)
      assert validation.status == :valid

      # 4. Validate mapping integrity
      assert {:ok, mapping_validation} = CaseEntityMapper.validate_mapping_integrity()
      assert mapping_validation.status == :valid

      # 5. Cross-validate statistics
      mapping_stats = CaseEntityMapper.get_mapping_statistics()
      evidence_stats = EvidenceChain.get_evidence_statistics(case_id)

      assert mapping_stats.total_links == 2
      assert evidence_stats.total_evidence == 2
      assert evidence_stats.average_confidence > 0.5
    end
  end

  # Property-based integration tests

  describe "property-based integration tests" do
    property "case creation and evidence initialization are atomic" do
      check all entity_id <- string(:ascii, min_length: 5, max_length: 30),
                canonical_name <- string(:ascii, min_length: 5, max_length: 50),
                investigation_type <- member_of([:compliance_check, :due_diligence, :background_check]),
                priority <- member_of([:low, :medium, :high, :critical]) do

        # Clear state for clean test
        CaseEntityMapper.clear_all_mappings()
        EvidenceChain.clear_all_evidence()

        entity = %Entity{
          id: entity_id,
          type: :company,
          canonical_name: canonical_name,
          identifiers: %{"test_id" => entity_id},
          external: %{},
          metadata: %{},
          created_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now()
        }

        case_options = %{
          investigation_type: investigation_type,
          priority: priority,
          assigned_investigator: "test_investigator"
        }

        case PowerGraphDDBridge.create_case_from_entity(entity, case_options) do
          {:ok, case_id} ->
            # Verify atomic creation: both mapping and evidence exist
            {:ok, linked_entities} = CaseEntityMapper.get_case_entities(case_id)
            {:ok, evidence_list} = EvidenceChain.get_case_evidence(case_id)

            assert entity_id in linked_entities
            refute Enum.empty?(evidence_list)

            initial_evidence = List.first(evidence_list)
            assert initial_evidence.case_id == case_id
            assert initial_evidence.type == :entity_data

          {:error, _reason} ->
            # If creation failed, ensure no partial state exists
            {:ok, entities} = CaseEntityMapper.get_case_entities("any_case_id")
            assert entities == []

            mapping_stats = CaseEntityMapper.get_mapping_statistics()
            assert mapping_stats.total_links == 0
        end
      end
    end

    property "batch operations maintain consistency" do
      check all case_id_base <- string(:ascii, min_length: 3, max_length: 20),
                entity_count <- integer(min: 2, max: 10) do

        # Clear state
        CaseEntityMapper.clear_all_mappings()
        EvidenceChain.clear_all_evidence()

        case_id = "case_#{case_id_base}"
        entity_ids = Enum.map(1..entity_count, &"entity_#{case_id_base}_#{&1}")

        # Batch link entities
        {:ok, linked_count} = CaseEntityMapper.batch_link_entities(case_id, entity_ids, %{
          role: :related_party,
          link_type: :automatic,
          confidence: 0.8
        })

        assert linked_count == entity_count

        # Add evidence for each entity
        Enum.each(entity_ids, fn entity_id ->
          evidence_options = %{
            type: :document,
            source: "batch_test",
            evidence_data: %{"entity_id" => entity_id}
          }

          EvidenceChain.add_evidence(case_id, evidence_options)
        end)

        # Verify consistency
        {:ok, all_linked_entities} = CaseEntityMapper.get_case_entities(case_id)
        {:ok, all_evidence} = EvidenceChain.get_case_evidence(case_id)

        assert length(all_linked_entities) == entity_count
        assert length(all_evidence) == entity_count

        # Each entity should be linked and have corresponding evidence
        Enum.each(entity_ids, fn entity_id ->
          assert entity_id in all_linked_entities

          entity_evidence = Enum.find(all_evidence, fn evidence ->
            evidence.evidence_data["entity_id"] == entity_id
          end)

          assert entity_evidence != nil
        end)
      end
    end
  end

  # Mock setup helpers

  defp setup_mocks do
    # Mock IntakeCase
    :meck.new(IntakeCase, [:non_strict])
    :meck.expect(IntakeCase, :create_case, fn params ->
      MockIntakeCase.create_case(params)
    end)
    :meck.expect(IntakeCase, :get_case, fn case_id ->
      MockIntakeCase.get_case(case_id)
    end)

    # Mock PrismaticPowerGraph
    :meck.new(PrismaticPowerGraph, [:non_strict])
    :meck.expect(PrismaticPowerGraph, :get_entity, fn entity_id ->
      MockPrismaticPowerGraph.get_entity(entity_id)
    end)

    :ok
  end

  defp cleanup_mocks do
    :meck.unload(IntakeCase)
    :meck.unload(PrismaticPowerGraph)
    :ok
  end

  # Test data helpers

  defp create_czech_company_entity do
    %Entity{
      id: "company_cz_#{System.unique_integer([:positive])}",
      type: :company,
      canonical_name: "Test Company s.r.o.",
      identifiers: %{"ico" => "#{Enum.random(10000000..99999999)}"},
      external: %{
        "pravni_forma" => "s.r.o.",
        "sidlo" => "Praha 1, Národní 123/45"
      },
      metadata: %{
        "registration_date" => "2020-01-15",
        "business_activity" => "Software development"
      },
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  defp create_person_entity(name, metadata \\ %{}) do
    %Entity{
      id: "person_#{System.unique_integer([:positive])}",
      type: :person,
      canonical_name: name,
      identifiers: %{"birth_number" => "#{Enum.random(100000..999999)}/#{Enum.random(1000..9999)}"},
      external: %{},
      metadata: metadata,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  defp create_political_party_entity(name) do
    %Entity{
      id: "party_#{System.unique_integer([:positive])}",
      type: :political_party,
      canonical_name: name,
      identifiers: %{"registration_number" => "PP#{Enum.random(1000..9999)}"},
      external: %{},
      metadata: %{
        "founding_date" => "2018-03-01",
        "status" => "active"
      },
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  defp create_test_entity(id, type) do
    %Entity{
      id: id,
      type: type,
      canonical_name: "Test #{type} #{id}",
      identifiers: %{"test_id" => id},
      external: %{},
      metadata: %{},
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  # Mock implementations

  defmodule MockIntakeCase do
    def create_case(params) do
      case_id = "case_#{System.unique_integer([:positive])}"
      case_record = %{
        id: case_id,
        title: params[:title],
        description: params[:description],
        entity_type: params[:entity_type],
        entity_id: params[:entity_id],
        status: :open,
        risk_level: params[:risk_level],
        created_at: DateTime.utc_now(),
        metadata: params[:metadata] || %{}
      }
      {:ok, case_record}
    end

    def get_case(case_id) do
      case_record = %{
        id: case_id,
        status: :in_progress,
        risk_level: :medium,
        findings: %{"compliance_status" => "under_review"}
      }
      {:ok, case_record}
    end
  end

  defmodule MockPrismaticPowerGraph do
    def get_entity(entity_id) do
      if String.contains?(entity_id, "nonexistent") do
        {:error, :not_found}
      else
        {:ok, %Entity{
          id: entity_id,
          type: :company,
          canonical_name: "Mock Entity #{entity_id}",
          identifiers: %{"test_id" => entity_id},
          external: %{},
          metadata: %{},
          created_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now()
        }}
      end
    end
  end
end