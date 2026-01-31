defmodule AiDrift.Governance.GovernanceIntegrationTest do
  @moduledoc """
  Comprehensive integration tests for AI Drift Governance Framework.
  Tests HRAiME compliance implementation end-to-end.
  """

  use AiDrift.DataCase, async: false
  alias AiDrift.Governance

  describe "Decision Registry Integration" do
    test "registers and retrieves decision systems" do
      # Register a system
      system_params = %{
        name: "HR Screening Model",
        description: "AI system for candidate screening",
        version: "v2.1",
        owner: "HR Team"
      }

      assert {:ok, system} = Governance.DecisionRegistry.register_system("test_tenant", system_params)
      assert system.name == "HR Screening Model"
      assert system.status == :active

      # Retrieve the system
      assert {:ok, retrieved} = Governance.DecisionRegistry.get_system(system.system_id)
      assert retrieved.system_id == system.system_id
    end

    test "lists systems for tenant" do
      # Register multiple systems
      {:ok, _sys1} = Governance.DecisionRegistry.register_system("test_tenant", %{
        name: "System 1", description: "Test", version: "v1", owner: "Owner1"
      })
      {:ok, _sys2} = Governance.DecisionRegistry.register_system("test_tenant", %{
        name: "System 2", description: "Test", version: "v1", owner: "Owner2"
      })

      # List systems
      assert {:ok, systems} = Governance.DecisionRegistry.list_systems("test_tenant")
      assert length(systems) >= 2
    end
  end

  describe "Intent Classification" do
    test "classifies intent with confidence" do
      event_data = %{
        "change_type" => "model_update",
        "scheduled" => true,
        "approval_id" => "APR123"
      }

      assert {:ok, classification} = Governance.IntentClassifier.classify_intent(event_data, %{})
      assert classification.intent in [:routine_maintenance, :performance_optimization, :policy_change]
      assert is_float(classification.confidence)
    end
  end

  describe "Risk Accumulation" do
    test "accumulates risk for system" do
      system_id = "test_system_123"

      assert {:ok, risk_metrics} = Governance.RiskAccumulation.get_accumulated_risk(system_id)
      assert Map.has_key?(risk_metrics, :short)
      assert Map.has_key?(risk_metrics, :medium)
      assert Map.has_key?(risk_metrics, :long)
    end
  end

  describe "Narrative Generation" do
    test "generates executive narrative" do
      event_data = %{
        "system_id" => "hr_model_v2",
        "drift_score" => 0.15,
        "risk_level" => "medium"
      }

      assert {:ok, narrative} = Governance.NarrativeGenerator.generate_narrative(
        event_data, :executive, %{}
      )
      assert narrative.type == :executive
      assert is_binary(narrative.content)
    end
  end

  describe "Non-Conclusion Registry" do
    test "provides standard non-conclusions" do
      assert {:ok, non_conclusions} = Governance.NonConclusionRegistry.get_all_non_conclusions()
      assert is_list(non_conclusions)
      assert length(non_conclusions) > 0

      # Verify they contain expected disclaimers
      text_list = Enum.join(non_conclusions, " ")
      assert String.contains?(text_list, "does not analyze individual behavior")
      assert String.contains?(text_list, "does not evaluate performance")
    end
  end

  describe "Alert Routing" do
    test "determines correct recipients for alerts" do
      drift_event = %{
        severity: :high,
        system_id: "hr_model",
        risk_level: 0.8
      }

      classification = %{intent: :unclassified, confidence: 0.9}

      assert {:ok, routing} = Governance.AlertRouter.route(drift_event, classification)
      assert is_list(routing.recipients)
      assert is_list(routing.channels)
      assert Map.has_key?(routing, :escalation)
    end
  end
end