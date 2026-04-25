defmodule AiDrift.Enterprise.AuditTrailTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias AiDrift.Enterprise.{AuditTrail, CostModel, RegulatoryConstraints}

  describe "record_engine_creation/1" do
    setup do
      engine = create_sample_engine()
      %{engine: engine}
    end

    test "records engine creation successfully", %{engine: engine} do
      # Clear any existing audit cache
      Process.delete({:audit_cache, "eng_123"})

      assert :ok = AuditTrail.record_engine_creation(engine)

      # Should log the event
      log_output =
        capture_log(fn ->
          AuditTrail.record_engine_creation(engine)
        end)

      assert log_output =~ "AUDIT_EVENT"
      assert log_output =~ "engine_creation"
      assert log_output =~ engine.id
    end

    test "stores audit event with correct structure", %{engine: engine} do
      assert :ok = AuditTrail.record_engine_creation(engine)

      # The event should be stored in process cache
      events = get_all_cached_events()
      creation_event = Enum.find(events, &(&1.event_type == :engine_creation))

      assert creation_event != nil
      assert creation_event.engine_id == engine.id
      assert creation_event.event_data.framework == :sox
      assert creation_event.event_data.cost_model.cost_fn == 175_000.0
      assert creation_event.event_data.cost_model.cost_fp == 8_000.0

      # Should include business impact (sanitized)
      assert creation_event.event_data.business_impact.false_negative_categories != nil
      assert creation_event.event_data.business_impact.false_positive_categories != nil
      assert creation_event.event_data.business_impact.cost_structure_present == true

      # Should include regulatory markers
      assert :sox_compliance in creation_event.regulatory_markers
      assert :financial_reporting in creation_event.regulatory_markers
      assert creation_event.retention_class == :financial_records
    end

    test "includes proper context information", %{engine: engine} do
      assert :ok = AuditTrail.record_engine_creation(engine)

      events = get_all_cached_events()
      creation_event = Enum.find(events, &(&1.event_type == :engine_creation))

      assert creation_event.context.action == "cost_model_engine_creation"
      assert creation_event.context.framework == :sox
      assert is_binary(creation_event.context.system_version)
      assert creation_event.context.compliance_level in [:standard, :high, :highest]
    end

    test "generates unique event IDs", %{engine: engine} do
      AuditTrail.record_engine_creation(engine)
      AuditTrail.record_engine_creation(engine)

      events = get_all_cached_events()
      creation_events = Enum.filter(events, &(&1.event_type == :engine_creation))

      # Should have unique IDs
      ids = Enum.map(creation_events, & &1.id)
      assert length(Enum.uniq(ids)) == length(ids)
    end
  end

  describe "record_threshold_derivation/2" do
    setup do
      engine = create_sample_engine()
      derivation_result = create_sample_derivation_result(engine)
      %{engine: engine, derivation_result: derivation_result}
    end

    test "records threshold derivation with complete provenance", %{
      engine: engine,
      derivation_result: derivation_result
    } do
      assert :ok = AuditTrail.record_threshold_derivation(engine, derivation_result)

      events = get_all_cached_events()
      derivation_event = Enum.find(events, &(&1.event_type == :threshold_derivation))

      assert derivation_event != nil
      assert derivation_event.engine_id == engine.id
      assert derivation_event.event_data.calculation_method == "bayes_with_regulatory_constraints"

      # Should include mathematical proof
      proof = derivation_event.event_data.mathematical_proof
      assert proof.formula == "threshold* = cost_fp / (cost_fp + cost_fn)"
      assert proof.inputs_verified == true
      assert is_boolean(proof.regulatory_compliance)

      # Should include cost inputs
      inputs = derivation_event.event_data.input_costs
      assert inputs.cost_fn == 175_000.0
      assert inputs.cost_fp == 8_000.0
    end

    test "includes threshold calculation details", %{engine: engine, derivation_result: derivation_result} do
      assert :ok = AuditTrail.record_threshold_derivation(engine, derivation_result)

      events = get_all_cached_events()
      derivation_event = Enum.find(events, &(&1.event_type == :threshold_derivation))

      # Should include all threshold values
      assert derivation_event.event_data.bayes_threshold == derivation_result.optimal_threshold
      assert derivation_event.event_data.regulatory_floor == derivation_result.regulatory_floor
      assert derivation_event.event_data.final_threshold == derivation_result.final_threshold

      # Should include cost breakdown
      assert is_map(derivation_event.event_data.cost_breakdown)
    end

    test "generates calculation ID for tracking", %{engine: engine, derivation_result: derivation_result} do
      assert :ok = AuditTrail.record_threshold_derivation(engine, derivation_result)

      events = get_all_cached_events()
      derivation_event = Enum.find(events, &(&1.event_type == :threshold_derivation))

      assert is_binary(derivation_event.context.calculation_id)
      # 8 bytes hex encoded
      assert String.length(derivation_event.context.calculation_id) == 16
    end
  end

  describe "record_decision/2" do
    setup do
      engine = create_sample_engine()
      decision_result = create_sample_decision_result(engine)
      %{engine: engine, decision_result: decision_result}
    end

    test "records decision with complete context", %{engine: engine, decision_result: decision_result} do
      assert :ok = AuditTrail.record_decision(engine, decision_result)

      events = get_all_cached_events()
      decision_event = Enum.find(events, &(&1.event_type == :decision))

      assert decision_event != nil
      assert decision_event.engine_id == engine.id

      # Should include decision inputs
      inputs = decision_event.event_data.decision_inputs
      assert inputs.probability == 0.89
      assert inputs.threshold == 0.95

      # Should include decision output
      output = decision_event.event_data.decision_output
      # Below threshold
      assert output.decision == false
      assert output.confidence_level == 0.89

      # Should include cost assessment
      cost = decision_event.event_data.cost_assessment
      assert is_number(cost.expected_cost)
      assert cost.risk_type == :false_negative_risk
      assert is_number(cost.cost_efficiency)
    end

    test "includes regulatory compliance information", %{engine: engine, decision_result: decision_result} do
      assert :ok = AuditTrail.record_decision(engine, decision_result)

      events = get_all_cached_events()
      decision_event = Enum.find(events, &(&1.event_type == :decision))

      compliance = decision_event.event_data.regulatory_compliance
      assert is_boolean(compliance.meets_minimum_threshold)
      assert is_list(compliance.regulatory_notes)
      assert is_boolean(compliance.framework_compliant)
    end

    test "sanitizes sensitive case metadata", %{engine: engine, decision_result: decision_result} do
      # Add sensitive data to decision result
      sensitive_decision_result = %{
        decision_result
        | decision_metadata: %{
            decision_result.decision_metadata
            | case_metadata: %{
                case_id: "CASE_001",
                timestamp: DateTime.utc_now(),
                # Sensitive data
                customer_ssn: "123-45-6789",
                # Sensitive data
                customer_name: "John Doe",
                case_type: "financial_risk"
              }
          }
      }

      assert :ok = AuditTrail.record_decision(engine, sensitive_decision_result)

      events = get_all_cached_events()
      decision_event = Enum.find(events, &(&1.event_type == :decision))

      # Case context should be sanitized
      case_context = decision_event.context.case_context
      assert case_context.case_id == "CASE_001"
      assert case_context.case_type == "financial_risk"
      assert case_context.sanitized == true
      # Sensitive fields should not be present
      refute Map.has_key?(case_context, :customer_ssn)
      refute Map.has_key?(case_context, :customer_name)
    end

    test "generates unique decision IDs", %{engine: engine, decision_result: decision_result} do
      AuditTrail.record_decision(engine, decision_result)
      AuditTrail.record_decision(engine, decision_result)

      events = get_all_cached_events()
      decision_events = Enum.filter(events, &(&1.event_type == :decision))

      # Should have unique decision IDs
      decision_ids = Enum.map(decision_events, & &1.context.decision_id)
      assert length(Enum.uniq(decision_ids)) == length(decision_ids)
    end
  end

  describe "record_engine_update/2" do
    setup do
      old_engine = create_sample_engine()

      # Create updated engine with different costs
      new_business_impact = %{
        false_negative: %{
          # Increased
          financial_loss: 200_000,
          # Increased
          regulatory_fine: 150_000,
          # Increased
          reputation_damage: 50_000
        },
        false_positive: %{
          # Increased
          operational_cost: 10_000,
          # Increased
          investigation_cost: 4_000,
          # Increased
          resource_allocation: 2_000
        }
      }

      {:ok, new_cost_model} = CostModel.from_business_impact(new_business_impact)
      new_engine = %{old_engine | cost_model: new_cost_model, business_impact: new_business_impact}

      %{old_engine: old_engine, new_engine: new_engine}
    end

    test "records engine configuration changes", %{old_engine: old_engine, new_engine: new_engine} do
      assert :ok = AuditTrail.record_engine_update(old_engine, new_engine)

      events = get_all_cached_events()
      update_event = Enum.find(events, &(&1.event_type == :engine_update))

      assert update_event != nil
      assert update_event.engine_id == old_engine.id

      # Should track configuration changes
      changes = update_event.event_data.changes
      assert is_list(changes)

      # Should include old and new configurations
      old_config = update_event.event_data.old_configuration
      new_config = update_event.event_data.new_configuration

      assert old_config.cost_fn == 175_000.0
      assert new_config.cost_fn == 400_000.0
      assert old_config.cost_fp == 8_000.0
      assert new_config.cost_fp == 16_000.0
    end

    test "identifies specific changes made", %{old_engine: old_engine, new_engine: new_engine} do
      assert :ok = AuditTrail.record_engine_update(old_engine, new_engine)

      events = get_all_cached_events()
      update_event = Enum.find(events, &(&1.event_type == :engine_update))

      changes = update_event.event_data.changes

      # Should list specific cost changes
      cost_fn_change = Enum.find(changes, &String.contains?(&1, "cost_fn"))
      cost_fp_change = Enum.find(changes, &String.contains?(&1, "cost_fp"))

      assert cost_fn_change != nil
      assert cost_fp_change != nil
      assert String.contains?(cost_fn_change, "175000.0 -> 400000.0")
      assert String.contains?(cost_fp_change, "8000.0 -> 16000.0")
    end

    test "includes approval requirement assessment", %{old_engine: old_engine, new_engine: new_engine} do
      assert :ok = AuditTrail.record_engine_update(old_engine, new_engine)

      events = get_all_cached_events()
      update_event = Enum.find(events, &(&1.event_type == :engine_update))

      # Should indicate whether approval is required for changes
      assert is_boolean(update_event.context.approval_required)
      assert update_event.context.change_reason == "business_impact_update"
    end
  end

  describe "query/1" do
    setup do
      # Create some test events
      engine = create_sample_engine()

      AuditTrail.record_engine_creation(engine)

      derivation_result = create_sample_derivation_result(engine)
      AuditTrail.record_threshold_derivation(engine, derivation_result)

      decision_result = create_sample_decision_result(engine)
      AuditTrail.record_decision(engine, decision_result)

      %{engine: engine}
    end

    test "queries all events without filters", %{engine: _engine} do
      assert {:ok, events} = AuditTrail.query(%{})

      # Should return events from setup plus any example events
      assert length(events) >= 3
      assert is_list(events)

      # Each event should have required structure
      for event <- events do
        assert is_binary(event.id)
        assert event.event_type in [:engine_creation, :threshold_derivation, :decision]
        assert %DateTime{} = event.timestamp
        assert is_binary(event.engine_id)
        assert is_map(event.event_data)
        assert is_map(event.context)
      end
    end

    test "filters events by engine ID", %{engine: engine} do
      params = %{engine_id: engine.id}
      assert {:ok, events} = AuditTrail.query(params)

      # Should only return events for this engine
      for event <- events do
        assert event.engine_id == engine.id
      end

      # Query with non-existent engine ID
      params = %{engine_id: "nonexistent"}
      assert {:ok, events} = AuditTrail.query(params)
      assert events == []
    end

    test "filters events by event type", %{engine: _engine} do
      params = %{event_type: :decision}
      assert {:ok, events} = AuditTrail.query(params)

      # Should only return decision events
      for event <- events do
        assert event.event_type == :decision
      end
    end

    test "filters events by date range", %{engine: _engine} do
      now = DateTime.utc_now()
      one_hour_ago = DateTime.add(now, -3600, :second)
      one_hour_from_now = DateTime.add(now, 3600, :second)

      params = %{date_range: {one_hour_ago, one_hour_from_now}}
      assert {:ok, events} = AuditTrail.query(params)

      # Should only return events within the date range
      for event <- events do
        assert DateTime.compare(event.timestamp, one_hour_ago) != :lt
        assert DateTime.compare(event.timestamp, one_hour_from_now) != :gt
      end
    end

    test "filters events by regulatory framework", %{engine: _engine} do
      params = %{regulatory_framework: :sox}
      assert {:ok, events} = AuditTrail.query(params)

      # Should only return events with SOX regulatory markers
      for event <- events do
        assert :sox_compliance in event.regulatory_markers or :sox in event.regulatory_markers
      end
    end

    test "applies pagination limits", %{engine: _engine} do
      params = %{limit: 2}
      assert {:ok, events} = AuditTrail.query(params)

      assert length(events) <= 2
    end

    test "applies pagination offset", %{engine: _engine} do
      # Get all events first
      {:ok, all_events} = AuditTrail.query(%{})
      total_count = length(all_events)

      if total_count > 1 do
        params = %{offset: 1, limit: 1}
        assert {:ok, offset_events} = AuditTrail.query(params)

        assert length(offset_events) == 1
        # Event should be different from the first one
        assert offset_events != [Enum.at(all_events, 0)]
      end
    end

    test "combines multiple filters", %{engine: engine} do
      params = %{
        engine_id: engine.id,
        event_type: :decision,
        limit: 10
      }

      assert {:ok, events} = AuditTrail.query(params)

      # Should satisfy all filters
      for event <- events do
        assert event.engine_id == engine.id
        assert event.event_type == :decision
      end

      assert length(events) <= 10
    end
  end

  describe "export_compliance_report/1" do
    setup do
      engine = create_sample_engine()
      AuditTrail.record_engine_creation(engine)

      decision_result = create_sample_decision_result(engine)
      AuditTrail.record_decision(engine, decision_result)

      %{engine: engine}
    end

    test "exports JSON compliance report", %{engine: engine} do
      params = %{
        framework: :sox,
        engine_id: engine.id,
        format: :json
      }

      assert {:ok, report} = AuditTrail.export_compliance_report(params)

      # Should be valid JSON
      assert {:ok, parsed} = Jason.decode(report)
      assert parsed["framework"] == "sox"
      assert is_integer(parsed["event_count"])
      assert is_list(parsed["events"])
      assert {:ok, %DateTime{}, _offset} = DateTime.from_iso8601(parsed["generated_at"])
    end

    test "exports PDF compliance report", %{engine: engine} do
      params = %{
        framework: :sox,
        engine_id: engine.id,
        format: :pdf
      }

      assert {:ok, report} = AuditTrail.export_compliance_report(params)

      # Should return PDF content (placeholder in test)
      assert is_binary(report)
      assert String.contains?(report, "PDF report content")
    end

    test "sanitizes events for export", %{engine: engine} do
      params = %{
        framework: :sox,
        engine_id: engine.id,
        format: :json
      }

      assert {:ok, report} = AuditTrail.export_compliance_report(params)

      {:ok, parsed} = Jason.decode(report)
      events = parsed["events"]

      # Events should be sanitized
      for event <- events do
        # Should not contain integrity hash (sensitive)
        refute Map.has_key?(event, "integrity_hash")

        # Should indicate sanitization
        if Map.has_key?(event, "event_data") do
          event_data = event["event_data"]
          assert Map.get(event_data, "data_sanitized") == true
        end
      end
    end

    test "fails with unsupported format", %{engine: engine} do
      params = %{
        framework: :sox,
        engine_id: engine.id,
        # Unsupported
        format: :xml
      }

      assert {:error, reason} = AuditTrail.export_compliance_report(params)
      assert reason =~ "Unsupported format: xml"
    end
  end

  describe "verify_integrity/0" do
    test "verifies audit trail integrity" do
      assert {:ok, integrity_result} = AuditTrail.verify_integrity()

      assert is_integer(integrity_result.total_events)
      assert is_integer(integrity_result.verified_events)
      assert is_integer(integrity_result.integrity_violations)
      assert %DateTime{} = integrity_result.last_verified
      assert is_boolean(integrity_result.hash_chain_valid)

      # In a properly functioning system, these should be true
      assert integrity_result.verified_events <= integrity_result.total_events
      assert integrity_result.integrity_violations >= 0
    end

    test "integrity result includes health metrics" do
      {:ok, integrity_result} = AuditTrail.verify_integrity()

      # Should provide enough information for health monitoring
      assert Map.has_key?(integrity_result, :total_events)
      assert Map.has_key?(integrity_result, :verified_events)
      assert Map.has_key?(integrity_result, :integrity_violations)
      assert Map.has_key?(integrity_result, :hash_chain_valid)
    end
  end

  # Helper functions for test setup

  defp create_sample_engine do
    business_impact = %{
      false_negative: %{
        financial_loss: 100_000,
        regulatory_fine: 50_000,
        reputation_damage: 25_000
      },
      false_positive: %{
        operational_cost: 5_000,
        investigation_cost: 2_000,
        resource_allocation: 1_000
      }
    }

    confidence_requirements = %{
      minimum_threshold: 0.95,
      uncertainty_tolerance: 0.02,
      confidence_level: 0.99
    }

    {:ok, cost_model} = CostModel.from_business_impact(business_impact)
    {:ok, regulatory_constraints} = RegulatoryConstraints.for_framework(:sox, confidence_requirements)

    %{
      id: "eng_123",
      framework: :sox,
      cost_model: cost_model,
      regulatory_constraints: regulatory_constraints,
      business_impact: business_impact,
      confidence_requirements: confidence_requirements,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      metadata: %{}
    }
  end

  defp create_sample_derivation_result(engine) do
    %{
      # Based on cost ratio
      optimal_threshold: 0.0437,
      regulatory_floor: 0.95,
      uncertainty_adjustment: 0.002,
      final_threshold: 0.95,
      cost_breakdown: %{
        expected_cost: 12_500,
        false_positive_cost: 8_000,
        false_negative_cost: 45_000,
        threshold_sensitivity: 0.05
      },
      derivation_metadata: %{
        framework: engine.framework,
        derivation_method: "bayes_with_regulatory_constraints",
        timestamp: DateTime.utc_now(),
        engine_id: engine.id
      }
    }
  end

  defp create_sample_decision_result(engine) do
    %{
      # Below threshold
      decision: false,
      probability: 0.89,
      threshold: 0.95,
      cost_assessment: %{
        # 0.89 * 175_000
        expected_cost: 155_750,
        risk_type: :false_negative_risk,
        cost_efficiency: 0.11,
        confidence_level: 0.89,
        cost_breakdown: %{
          # (1-0.89) * 8_000
          false_positive_exposure: 880,
          # 0.89 * 175_000
          false_negative_exposure: 155_750
        }
      },
      confidence_assessment: %{
        probability: 0.89,
        # Below 0.95
        meets_minimum: false,
        confidence_level: 0.99,
        uncertainty_within_tolerance: true
      },
      regulatory_notes: ["Below sox minimum threshold of 0.95"],
      framework: engine.framework,
      decision_metadata: %{
        engine_id: engine.id,
        timestamp: DateTime.utc_now(),
        case_metadata: %{
          case_id: "CASE_001",
          timestamp: DateTime.utc_now(),
          case_type: "financial_risk"
        }
      }
    }
  end

  defp get_all_cached_events do
    # Get all audit events from process cache
    keys =
      Process.get()
      |> Enum.filter(fn {key, _value} ->
        match?({:audit_cache, _id}, key)
      end)
      |> Enum.map(fn {key, _value} -> key end)

    Enum.map(keys, fn key -> Process.get(key) end)
    |> Enum.reject(&is_nil/1)
  end
end
