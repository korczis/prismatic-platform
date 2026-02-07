defmodule AppAiDrift.Governance.GovernanceIntegrationTest do
  @moduledoc """
  Comprehensive integration tests for AI Drift Governance Framework.
  Tests HRAiME compliance implementation end-to-end.
  """

  use AppAiDrift.DataCase, async: false
  alias AppAiDrift.Governance

  describe "Decision Registry Integration" do
    test "registers and retrieves decision systems" do
      # Register a system
      system_params = %{
        name: "HR Screening Model",
        description: "AI system for candidate screening",
        version: "v2.1",
        owner: "HR Team"
      }

      assert {:ok, system} =
               Governance.DecisionRegistry.register_system("test_tenant", system_params)

      assert system.name == "HR Screening Model"
      assert system.status == :active

      # Retrieve the system
      assert {:ok, retrieved} = Governance.DecisionRegistry.get_system(system.system_id)
      assert retrieved.system_id == system.system_id
    end

    test "lists systems for tenant" do
      # Register multiple systems
      {:ok, _sys1} =
        Governance.DecisionRegistry.register_system("test_tenant", %{
          name: "System 1",
          description: "Test",
          version: "v1",
          owner: "Owner1"
        })

      {:ok, _sys2} =
        Governance.DecisionRegistry.register_system("test_tenant", %{
          name: "System 2",
          description: "Test",
          version: "v1",
          owner: "Owner2"
        })

      # List systems
      assert {:ok, systems} = Governance.DecisionRegistry.list_systems("test_tenant")
      assert length(systems) >= 2
    end
  end

  describe "Intent Classification" do
    test "classifies intent with confidence" do
      # IntentClassifier expects atom-keyed maps with :timestamp for timing extraction
      drift_event = %{
        magnitude: 0.15,
        drift_type: :distribution_shift,
        confidence_delta: -0.05,
        timestamp: DateTime.utc_now(),
        temporal_pattern: :gradual
      }

      system_context = %{
        system_id: "hr_model",
        version: "v2.1",
        deployment_stage: :production
      }

      assert {:ok, classification} =
               Governance.IntentClassifier.classify_intent(drift_event, system_context)

      assert classification.category in [
               :routine_maintenance,
               :performance_optimization,
               :policy_change,
               :emergency_response,
               :regulatory_compliance,
               :data_distribution_shift,
               :unclassified
             ]

      assert is_float(classification.confidence)
    end
  end

  describe "Risk Accumulation" do
    test "accumulates risk for system" do
      system_id = "test_system_#{System.unique_integer([:positive])}"

      # First accumulate some risk data for the system
      risk_data = %{
        score: 0.65,
        source: "drift_detection",
        metadata: %{algorithm: :ks_test, magnitude: 0.3}
      }

      assert {:ok, _accumulator} =
               Governance.RiskAccumulation.accumulate_risk(system_id, risk_data)

      # Now retrieve accumulated risk
      assert {:ok, risk_metrics} = Governance.RiskAccumulation.get_accumulated_risk(system_id)
      assert Map.has_key?(risk_metrics, :window_1h)
      assert Map.has_key?(risk_metrics, :window_24h)
      assert Map.has_key?(risk_metrics, :window_7d)
      assert Map.has_key?(risk_metrics, :compound_score)
    end
  end

  describe "Narrative Generation" do
    test "generates executive narrative" do
      # NarrativeGenerator.generate_narrative(type, events, context)
      # events must be a list of event maps
      events = [
        %{
          system_id: "hr_model_v2",
          drift_score: 0.15,
          risk_level: "medium",
          timestamp: DateTime.utc_now(),
          type: :distribution_shift
        }
      ]

      assert {:ok, narrative} =
               Governance.NarrativeGenerator.generate_narrative(
                 :executive,
                 events,
                 %{}
               )

      assert narrative.type == :executive
      assert is_list(narrative.sections)
      assert is_binary(narrative.title)
    end
  end

  describe "Non-Conclusion Registry" do
    test "provides standard non-conclusions" do
      # Correct API is list_non_conclusions/0 (not get_all_non_conclusions/0)
      assert {:ok, non_conclusions} = Governance.NonConclusionRegistry.list_non_conclusions()
      assert is_list(non_conclusions)
      assert length(non_conclusions) > 0

      # Verify they contain expected disclaimers (non_conclusions are maps with :statement)
      statements = Enum.map(non_conclusions, & &1.statement)
      text_list = Enum.join(statements, " ")
      assert String.contains?(text_list, "does NOT analyze")
      assert String.contains?(text_list, "does NOT evaluate")
    end
  end

  describe "Alert Routing" do
    test "determines correct recipients for alerts" do
      # Correct API is route_alert/1 with a single alert_data map
      alert_data = %{
        type: :drift_detected,
        severity: :high,
        system_id: "hr_model",
        title: "High severity drift detected",
        content: "Model hr_model shows significant drift (risk 0.8)",
        metadata: %{risk_level: 0.8, classification: :unclassified}
      }

      assert {:ok, routing} = Governance.AlertRouter.route_alert(alert_data)
      assert is_binary(routing.alert_id)
      assert is_list(routing.routed_to)
    end
  end
end
