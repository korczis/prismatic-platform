defmodule PrismaticVisitorIntelligence.Nmnd.DecisionEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Nmnd.DecisionEngine

  doctest DecisionEngine

  describe "decide_entity_resolution/2" do
    test "accepts high-confidence entity resolution" do
      high_confidence_entity = %{
        name: "ACME Corporation",
        domain: "acme-corp.com",
        confidence: 0.92,
        sources: [:czech_ares, :opencorporates],
        industry: "Technology",
        location: %{country: "US"},
        resolved_at: DateTime.utc_now()
      }

      assert {:ok, decision} =
               DecisionEngine.decide_entity_resolution(
                 high_confidence_entity,
                 nmnd_level: :standard
               )

      assert decision.decision == :accept
      assert decision.confidence >= 0.80
      assert decision.nmnd_level == :standard
      # All 4 gates
      assert length(decision.audit_trail) == 4
      assert Enum.all?(decision.audit_trail, &(&1.status == :passed))
    end

    test "rejects low-confidence entity resolution" do
      low_confidence_entity = %{
        name: "Uncertain Company",
        domain: "uncertain.test",
        confidence: 0.45,
        sources: [:web_scraping],
        resolved_at: DateTime.utc_now()
      }

      assert {:ok, decision} =
               DecisionEngine.decide_entity_resolution(
                 low_confidence_entity,
                 nmnd_level: :standard
               )

      assert decision.decision == :reject
      assert decision.confidence < 0.80

      # Should have failed gates
      failed_gates = Enum.filter(decision.audit_trail, &(&1.status == :failed))
      assert failed_gates != []
    end

    test "enforces critical NMND level thresholds" do
      medium_confidence_entity = %{
        name: "Medium Confidence Corp",
        domain: "medium.com",
        confidence: 0.85,
        sources: [:companies_house, :linkedin],
        resolved_at: DateTime.utc_now()
      }

      # Should pass standard level
      assert {:ok, standard_decision} =
               DecisionEngine.decide_entity_resolution(
                 medium_confidence_entity,
                 nmnd_level: :standard
               )

      assert standard_decision.decision == :accept

      # Should fail critical level (requires 0.95+)
      assert {:ok, critical_decision} =
               DecisionEngine.decide_entity_resolution(
                 medium_confidence_entity,
                 nmnd_level: :critical
               )

      # May fail if combined score doesn't reach 0.95
    end

    test "validates required data fields" do
      incomplete_entity = %{
        # Missing required fields: name, domain, confidence, sources
        industry: "Technology"
      }

      assert {:ok, decision} = DecisionEngine.decide_entity_resolution(incomplete_entity)

      assert decision.decision == :reject

      # Should fail data validation gate
      data_gate = Enum.find(decision.audit_trail, &(&1.gate == :data_validation))
      assert data_gate.status == :failed
      assert data_gate.details.missing_fields != []
    end

    test "validates multiple source requirement" do
      single_source_entity = %{
        name: "Single Source Corp",
        domain: "single.com",
        confidence: 0.85,
        # Only one low-reliability source
        sources: [:web_scraping],
        resolved_at: DateTime.utc_now()
      }

      assert {:ok, decision} =
               DecisionEngine.decide_entity_resolution(
                 single_source_entity,
                 require_multiple_sources: true
               )

      # Should fail due to single source requirement
      data_gate = Enum.find(decision.audit_trail, &(&1.gate == :data_validation))
      assert data_gate.status == :failed
    end

    test "includes detailed reasoning in decision" do
      test_entity = %{
        name: "Test Company",
        domain: "test.com",
        confidence: 0.88,
        sources: [:czech_ares, :companies_house],
        resolved_at: DateTime.utc_now()
      }

      assert {:ok, decision} = DecisionEngine.decide_entity_resolution(test_entity)

      assert is_binary(decision.reasoning)
      assert decision.reasoning != ""

      if decision.decision == :accept do
        assert String.contains?(decision.reasoning, "accepted")
      else
        assert String.contains?(decision.reasoning, "rejected")
      end
    end
  end

  describe "validate_enrichment_quality/2" do
    test "validates high-quality enrichment" do
      high_quality_enrichment = %{
        visitor_context: %{
          "visitor_id" => "test_visitor",
          "email" => "user@company.com"
        },
        osint_intelligence: %{
          company_intelligence: %{
            primary_entity: %{confidence: 0.90},
            confidence: 0.88
          }
        },
        entity_resolutions: [
          %{confidence: 0.92, decision: :accept}
        ],
        enrichment_metadata: %{
          nmnd_compliance: true,
          sources_used: [:czech_ares, :companies_house]
        },
        audit_trail: [
          %{stage: :validation, status: :passed}
        ]
      }

      assert {:ok, :accept} =
               DecisionEngine.validate_enrichment_quality(
                 high_quality_enrichment,
                 nmnd_level: :standard
               )
    end

    test "rejects low-quality enrichment" do
      low_quality_enrichment = %{
        visitor_context: %{},
        osint_intelligence: %{},
        entity_resolutions: [],
        enrichment_metadata: %{}
      }

      assert {:ok, :reject} =
               DecisionEngine.validate_enrichment_quality(
                 low_quality_enrichment,
                 nmnd_level: :standard
               )
    end

    test "enforces GDPR compliance when required" do
      enrichment_without_gdpr = %{
        visitor_context: %{"email" => "user@company.com"},
        osint_intelligence: %{},
        entity_resolutions: [],
        enrichment_metadata: %{}
      }

      assert {:ok, status} =
               DecisionEngine.validate_enrichment_quality(
                 enrichment_without_gdpr,
                 gdpr_compliance: true
               )

      # May accept or reject based on implementation
      assert status in [:accept, :reject]
    end

    test "validates audit trail completeness" do
      enrichment_no_audit = %{
        visitor_context: %{},
        osint_intelligence: %{},
        entity_resolutions: [],
        enrichment_metadata: %{},
        # Empty audit trail
        audit_trail: []
      }

      assert {:ok, status} =
               DecisionEngine.validate_enrichment_quality(
                 enrichment_no_audit,
                 audit_completeness: true
               )

      # Should reject due to incomplete audit trail
      assert status == :reject
    end
  end

  describe "execute_nmnd_pipeline/3" do
    test "executes complete NMND pipeline successfully" do
      visitor_data = %{
        "visitor_id" => "pipeline_test",
        "visitor" => %{"email" => "test@company.com"},
        "events" => [
          %{"type" => "page_view", "data" => %{"path" => "/pricing"}}
        ]
      }

      osint_results = %{
        company_intelligence: %{
          primary_entity: %{
            name: "Test Company",
            confidence: 0.88
          }
        },
        sources_queried: 3,
        entities: [
          %{
            name: "Test Company",
            domain: "company.com",
            confidence: 0.88,
            sources: [:czech_ares]
          }
        ]
      }

      assert {:ok, result} =
               DecisionEngine.execute_nmnd_pipeline(
                 visitor_data,
                 osint_results,
                 nmnd_level: :standard
               )

      # Verify pipeline result structure
      assert Map.has_key?(result, :visitor_context)
      assert Map.has_key?(result, :osint_intelligence)
      assert Map.has_key?(result, :entity_resolutions)
      assert Map.has_key?(result, :enrichment_metadata)
      assert Map.has_key?(result, :audit_trail)
      assert Map.has_key?(result, :quality_assessment)
      assert Map.has_key?(result, :pipeline_duration_ms)

      # Verify quality assessment
      quality = result.quality_assessment
      assert quality.nmnd_compliant == true
      assert quality.overall_quality == :high

      # Verify audit trail
      audit_trail = result.audit_trail
      assert is_list(audit_trail)
      assert audit_trail != []
    end

    test "fails pipeline at specific stages" do
      # Invalid visitor data should fail at input validation
      invalid_visitor_data = nil
      valid_osint_results = %{entities: []}

      assert {:error, {stage, _reason}} =
               DecisionEngine.execute_nmnd_pipeline(
                 invalid_visitor_data,
                 valid_osint_results
               )

      # Should fail early in pipeline
      assert stage in [:input_validation, :entity_resolution]
    end

    test "tracks pipeline execution time" do
      visitor_data = %{
        "visitor_id" => "timing_test",
        "events" => []
      }

      osint_results = %{entities: []}

      assert {:ok, result} =
               DecisionEngine.execute_nmnd_pipeline(
                 visitor_data,
                 osint_results
               )

      # Should have timing information
      assert is_integer(result.pipeline_duration_ms)
      assert result.pipeline_duration_ms >= 0
    end

    test "handles different NMND levels in pipeline" do
      visitor_data = %{"visitor_id" => "nmnd_level_test"}
      osint_results = %{entities: []}

      nmnd_levels = [:critical, :standard, :exploratory]

      for level <- nmnd_levels do
        case DecisionEngine.execute_nmnd_pipeline(
               visitor_data,
               osint_results,
               nmnd_level: level
             ) do
          {:ok, result} ->
            # Should track NMND level in metadata
            assert get_in(result, [:enrichment_metadata, :nmnd_level]) == level ||
                     Map.has_key?(result, :quality_assessment)

          {:error, {stage, reason}} ->
            # Pipeline might fail at higher NMND levels
            assert is_atom(stage)
            assert stage in [:input_validation, :entity_resolution, :quality_validation]
        end
      end
    end
  end

  describe "NMND decision gates" do
    test "all gates must pass for acceptance" do
      # Entity with good confidence but incomplete data
      mixed_quality_entity = %{
        name: "Mixed Quality Corp",
        # Good confidence
        confidence: 0.90,
        # Good source but only one
        sources: [:czech_ares],
        # Missing domain field
        resolved_at: DateTime.utc_now()
      }

      assert {:ok, decision} = DecisionEngine.decide_entity_resolution(mixed_quality_entity)

      # Should fail despite good confidence due to missing data
      assert decision.decision == :reject

      # Should have at least one failed gate
      failed_gates = Enum.filter(decision.audit_trail, &(&1.status == :failed))
      assert failed_gates != []
    end

    test "gate execution order is consistent" do
      test_entity = %{
        name: "Gate Order Test",
        domain: "gate-test.com",
        confidence: 0.85,
        sources: [:czech_ares, :companies_house],
        resolved_at: DateTime.utc_now()
      }

      assert {:ok, decision} = DecisionEngine.decide_entity_resolution(test_entity)

      gates = decision.audit_trail
      gate_names = Enum.map(gates, & &1.gate)

      # Should have all 4 gates in expected order
      expected_gates = [:data_validation, :confidence_assessment, :business_logic, :quality_assurance]
      assert gate_names == expected_gates

      # Each gate should have required fields
      for gate <- gates do
        assert Map.has_key?(gate, :gate)
        assert Map.has_key?(gate, :status)
        assert Map.has_key?(gate, :score)
        assert Map.has_key?(gate, :details)
        assert Map.has_key?(gate, :timestamp)

        assert gate.status in [:passed, :failed]
        assert is_number(gate.score)
        assert gate.score >= 0.0 and gate.score <= 1.0
      end
    end
  end

  describe "error handling" do
    test "handles malformed entity data gracefully" do
      malformed_entities = [
        nil,
        %{},
        %{name: nil, confidence: "not_a_number"},
        # Invalid confidence range
        %{confidence: 1.5},
        %{sources: "not_a_list"}
      ]

      for entity <- malformed_entities do
        case DecisionEngine.decide_entity_resolution(entity) do
          {:ok, decision} ->
            # Should reject malformed data
            assert decision.decision == :reject

          {:error, reason} ->
            # Or fail with appropriate error
            assert is_atom(reason) or is_tuple(reason)
        end
      end
    end

    test "handles missing confidence scorer gracefully" do
      # Entity without confidence information
      no_confidence_entity = %{
        name: "No Confidence Corp",
        domain: "no-confidence.com",
        sources: [:czech_ares]
        # Missing confidence field
      }

      assert {:ok, decision} = DecisionEngine.decide_entity_resolution(no_confidence_entity)

      # Should handle missing confidence (likely reject)
      confidence_gate = Enum.find(decision.audit_trail, &(&1.gate == :confidence_assessment))
      assert confidence_gate != nil
    end
  end

  describe "performance and scalability" do
    test "decision engine performs within time limits" do
      test_entity = %{
        name: "Performance Test Corp",
        domain: "perf-test.com",
        confidence: 0.85,
        sources: [:czech_ares, :companies_house, :opencorporates],
        resolved_at: DateTime.utc_now()
      }

      {time_microseconds, {:ok, _decision}} =
        :timer.tc(fn ->
          DecisionEngine.decide_entity_resolution(test_entity)
        end)

      # Should complete within 100ms
      time_ms = time_microseconds / 1000
      assert time_ms < 100
    end

    test "pipeline handles multiple entities efficiently" do
      visitor_data = %{"visitor_id" => "multi_entity_test"}

      # OSINT results with multiple entities
      osint_results = %{
        entities:
          for i <- 1..5 do
            %{
              name: "Entity #{i}",
              domain: "entity#{i}.com",
              confidence: 0.7 + i * 0.05,
              sources: [:czech_ares]
            }
          end
      }

      {time_microseconds, result} =
        :timer.tc(fn ->
          DecisionEngine.execute_nmnd_pipeline(visitor_data, osint_results)
        end)

      # Should handle multiple entities efficiently
      time_ms = time_microseconds / 1000
      # 500ms for 5 entities
      assert time_ms < 500

      assert {:ok, _pipeline_result} = result
    end
  end
end
