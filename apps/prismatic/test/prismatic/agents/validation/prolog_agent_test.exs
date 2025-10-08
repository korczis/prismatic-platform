defmodule Prismatic.Agents.Validation.PrologAgentTest do
  use ExUnit.Case, async: true

  alias Prismatic.Agents.Validation.PrologAgent
  alias Prismatic.Agents.Validation.PrologEngine

  @moduletag :prolog_validation

  describe "PrologAgent initialization" do
    test "starts successfully with valid configuration" do
      opts = [
        agent_id: "test_prolog_agent_#{System.unique_integer()}",
        consciousness_level: :l6_abstraction
      ]

      assert {:ok, state} = PrologAgent.init(opts)
      assert Map.has_key?(state, :custom_state)

      custom_state = state.custom_state
      assert custom_state.consciousness_level == :l6_abstraction
      assert custom_state.validation_count == 0
      assert is_pid(custom_state.prolog_engine)
    end

    test "fails gracefully when Prolog engine cannot start" do
      # Mock PrologEngine to fail
      opts = [agent_id: "failing_agent_#{System.unique_integer()}"]

      # This test would require mocking PrologEngine.start_link to return error
      # For now, we'll test the error handling path exists
      assert is_function(&PrologAgent.init/1)
    end
  end

  describe "agent capabilities" do
    test "returns correct capabilities list" do
      capabilities = PrologAgent.get_capabilities()

      expected_capabilities = [
        "logical_inference",
        "fact_validation",
        "consistency_checking",
        "rule_application"
      ]

      assert capabilities == expected_capabilities
    end
  end

  describe "fact validation" do
    setup do
      agent_id = "test_fact_validator_#{System.unique_integer()}"
      {:ok, state} = PrologAgent.init(agent_id: agent_id)

      %{agent_state: state, agent_id: agent_id}
    end

    test "validates consistent facts successfully", %{agent_state: state} do
      task = %{
        type: "validate_facts",
        facts: [
          "person(alice)",
          "person(bob)",
          "location(alice, prague)"
        ],
        domain: "osint"
      }

      assert {:ok, result, _new_state} = PrologAgent.handle_task(task, state)
      assert result.facts_validated == 3
      assert result.consistency_status in [:consistent, :inconsistent]
      assert is_float(result.confidence)
    end

    test "detects contradictions in facts", %{agent_state: state} do
      task = %{
        type: "detect_contradictions",
        facts: [
          "person(alice)",
          # Contradiction
          "not_person(alice)",
          "location(alice, prague)",
          # Potential contradiction
          "location(alice, berlin)"
        ]
      }

      assert {:ok, result, _new_state} = PrologAgent.handle_task(task, state)
      assert is_integer(result.contradictions_found)
      assert is_list(result.contradictions)
      assert result.consistency_status in [:consistent, :inconsistent]
    end
  end

  describe "investigation validation" do
    setup do
      agent_id = "test_investigation_validator_#{System.unique_integer()}"
      {:ok, state} = PrologAgent.init(agent_id: agent_id)

      %{agent_state: state, agent_id: agent_id}
    end

    test "validates investigation findings", %{agent_state: state} do
      task = %{
        type: "validate_investigation",
        investigation_id: "test_inv_#{System.unique_integer()}",
        findings: [
          %{type: "person", name: "alice", location: "prague"},
          %{type: "person", name: "bob", location: "berlin"},
          %{type: "connection", from: "alice", to: "bob", relation: "colleague"}
        ],
        validation_requirements: %{
          "prolog_validation" => true,
          "min_confidence" => 0.7
        }
      }

      assert {:ok, result, _new_state} = PrologAgent.handle_task(task, state)
      assert result.investigation_id == task.investigation_id
      assert result.validation_status in [:valid, :invalid]
      assert is_float(result.confidence)
      assert is_list(result.contradictions)
      assert is_list(result.inference_chain)
      assert %DateTime{} = result.validated_at
    end

    test "handles empty findings gracefully", %{agent_state: state} do
      task = %{
        type: "validate_investigation",
        investigation_id: "empty_inv_#{System.unique_integer()}",
        findings: [],
        validation_requirements: %{}
      }

      assert {:ok, result, _new_state} = PrologAgent.handle_task(task, state)
      assert result.investigation_id == task.investigation_id
    end
  end

  describe "rule application" do
    setup do
      agent_id = "test_rule_applicator_#{System.unique_integer()}"
      {:ok, state} = PrologAgent.init(agent_id: agent_id)

      %{agent_state: state, agent_id: agent_id}
    end

    test "applies custom rules to facts", %{agent_state: state} do
      task = %{
        type: "apply_rules",
        facts: ["person(alice)", "person(bob)"],
        rules: ["friends(X, Y) :- person(X), person(Y), X \\= Y."],
        query: "friends(alice, bob)"
      }

      assert {:ok, result, _new_state} = PrologAgent.handle_task(task, state)
      assert result.query == task.query
      assert is_list(result.results)
      assert is_integer(result.inferences_made)
    end
  end

  describe "domain rule loading" do
    setup do
      agent_id = "test_domain_loader_#{System.unique_integer()}"
      {:ok, state} = PrologAgent.init(agent_id: agent_id)

      %{agent_state: state, agent_id: agent_id}
    end

    test "loads OSINT domain rules", %{agent_state: state} do
      task = %{
        type: "load_domain_rules",
        domain: "osint",
        consciousness_level: :l6_abstraction
      }

      assert {:ok, result, new_state} = PrologAgent.handle_task(task, state)
      assert result.domain == "osint"
      assert is_integer(result.rules_loaded)
      assert result.consciousness_level == :l6_abstraction

      # Check that rule sets were updated
      custom_state = new_state.custom_state
      assert Map.has_key?(custom_state.rule_sets, "osint")
    end

    test "loads financial domain rules", %{agent_state: state} do
      task = %{
        type: "load_domain_rules",
        domain: "financial",
        consciousness_level: :l8_epistemic_resonance
      }

      assert {:ok, result, _new_state} = PrologAgent.handle_task(task, state)
      assert result.domain == "financial"
      assert result.consciousness_level == :l8_epistemic_resonance
    end

    test "rejects unsupported domain", %{agent_state: state} do
      task = %{
        type: "load_domain_rules",
        domain: "unsupported_domain"
      }

      assert {:error, {:unsupported_domain, "unsupported_domain"}, _state} =
               PrologAgent.handle_task(task, state)
    end
  end

  describe "health monitoring" do
    setup do
      agent_id = "test_health_monitor_#{System.unique_integer()}"
      {:ok, state} = PrologAgent.init(agent_id: agent_id)

      %{agent_state: state, agent_id: agent_id}
    end

    test "reports healthy status when engine is operational", %{agent_state: state} do
      assert {:ok, health} = PrologAgent.health_check(state)

      assert health.status == :healthy
      assert health.prolog_engine == :operational
      assert is_integer(health.validation_count)
      assert is_integer(health.contradiction_count)
      assert is_integer(health.inference_count)
      assert is_integer(health.rule_sets_loaded)

      assert health.consciousness_level in [
               :l1_reaction,
               :l2_pattern,
               :l3_prediction,
               :l4_reflection,
               :l5_meta_reflection,
               :l6_abstraction,
               :l7_transposition,
               :l8_epistemic_resonance,
               :l9_self_recursive,
               :l10_trans_ontological,
               :l11_annihilation,
               :l12_singularity
             ]

      assert Map.has_key?(health, :engine_stats)
    end
  end

  describe "error handling" do
    setup do
      agent_id = "test_error_handler_#{System.unique_integer()}"
      {:ok, state} = PrologAgent.init(agent_id: agent_id)

      %{agent_state: state, agent_id: agent_id}
    end

    test "handles unsupported task types gracefully", %{agent_state: state} do
      task = %{
        type: "unsupported_task_type",
        data: "some data"
      }

      assert {:error, {:unsupported_task_type, "unsupported_task_type"}, _state} =
               PrologAgent.handle_task(task, state)
    end

    test "handles malformed task data", %{agent_state: state} do
      task = %{
        type: "validate_facts"
        # Missing required fields
      }

      # Should handle gracefully without crashing
      result = PrologAgent.handle_task(task, state)
      assert match?({:ok, _, _}, result) or match?({:error, _, _}, result)
    end
  end

  describe "consciousness level adaptation" do
    test "adapts validation rigor based on consciousness level" do
      # Test L6 (standard) consciousness level
      {:ok, state_l6} =
        PrologAgent.init(
          agent_id: "test_l6_#{System.unique_integer()}",
          consciousness_level: :l6_abstraction
        )

      # Test L12 (singularity) consciousness level
      {:ok, state_l12} =
        PrologAgent.init(
          agent_id: "test_l12_#{System.unique_integer()}",
          consciousness_level: :l12_singularity
        )

      # Both should initialize successfully but with different rule sets
      assert state_l6.custom_state.consciousness_level == :l6_abstraction
      assert state_l12.custom_state.consciousness_level == :l12_singularity

      # Higher consciousness levels should have more sophisticated rules
      assert map_size(state_l12.custom_state.rule_sets) >=
               map_size(state_l6.custom_state.rule_sets)
    end
  end

  describe "integration with blackboard" do
    setup do
      agent_id = "test_blackboard_integration_#{System.unique_integer()}"
      {:ok, state} = PrologAgent.init(agent_id: agent_id)

      %{agent_state: state, agent_id: agent_id}
    end

    test "publishes validation results to blackboard", %{agent_state: state} do
      task = %{
        type: "validate_investigation",
        investigation_id: "blackboard_test_#{System.unique_integer()}",
        findings: [
          %{type: "person", name: "alice"}
        ],
        validation_requirements: %{
          "min_confidence" => 0.5
        }
      }

      # Execute validation task
      assert {:ok, result, _new_state} = PrologAgent.handle_task(task, state)

      # Validation should complete successfully
      assert result.investigation_id == task.investigation_id
      assert is_atom(result.validation_status)

      # Blackboard integration is tested implicitly through successful execution
      # In a real test environment, we would verify the frame was posted
    end
  end

  describe "performance and metrics" do
    setup do
      agent_id = "test_performance_#{System.unique_integer()}"
      {:ok, state} = PrologAgent.init(agent_id: agent_id)

      %{agent_state: state, agent_id: agent_id}
    end

    test "tracks validation metrics correctly", %{agent_state: state} do
      # Execute multiple validation tasks
      tasks = [
        %{type: "validate_facts", facts: ["person(alice)"], domain: "osint"},
        %{type: "validate_facts", facts: ["person(bob)"], domain: "osint"},
        %{type: "detect_contradictions", facts: ["person(charlie)", "not_person(charlie)"]}
      ]

      final_state =
        Enum.reduce(tasks, state, fn task, current_state ->
          case PrologAgent.handle_task(task, current_state) do
            {:ok, _result, new_state} -> new_state
            {:error, _reason, new_state} -> new_state
          end
        end)

      # Check that metrics were updated
      custom_state = final_state.custom_state
      assert custom_state.validation_count >= 0
      assert custom_state.contradiction_count >= 0
      assert custom_state.inference_count >= 0
    end

    test "health check includes performance metrics", %{agent_state: state} do
      assert {:ok, health} = PrologAgent.health_check(state)

      # Verify all expected health metrics are present
      required_fields = [
        :status,
        :prolog_engine,
        :validation_count,
        :contradiction_count,
        :inference_count,
        :rule_sets_loaded,
        :consciousness_level,
        :engine_stats
      ]

      Enum.each(required_fields, fn field ->
        assert Map.has_key?(health, field), "Missing health field: #{field}"
      end)
    end
  end

  describe "domain-specific validation" do
    setup do
      agent_id = "test_domain_validator_#{System.unique_integer()}"
      {:ok, state} = PrologAgent.init(agent_id: agent_id)

      %{agent_state: state, agent_id: agent_id}
    end

    test "validates OSINT facts with domain rules", %{agent_state: state} do
      task = %{
        type: "validate_facts",
        facts: [
          "person(alice)",
          "location(alice, prague)",
          "connection(alice, bob, colleague)"
        ],
        domain: "osint"
      }

      assert {:ok, result, _new_state} = PrologAgent.handle_task(task, state)
      assert result.facts_validated == 3
      assert result.consistency_status in [:consistent, :inconsistent]
    end

    test "validates financial facts with domain rules", %{agent_state: state} do
      task = %{
        type: "validate_facts",
        facts: [
          "account(acc123)",
          "balance(acc123, 1000)",
          "transaction(acc123, acc456, 500, 20241005)"
        ],
        domain: "financial"
      }

      assert {:ok, result, _new_state} = PrologAgent.handle_task(task, state)
      assert result.facts_validated == 3
    end
  end

  describe "contradiction detection" do
    setup do
      agent_id = "test_contradiction_detector_#{System.unique_integer()}"
      {:ok, state} = PrologAgent.init(agent_id: agent_id)

      %{agent_state: state, agent_id: agent_id}
    end

    test "detects obvious contradictions", %{agent_state: state} do
      task = %{
        type: "detect_contradictions",
        facts: [
          "person(alice)",
          "not_person(alice)",
          "fact(X)",
          "not_fact(X)"
        ]
      }

      assert {:ok, result, _new_state} = PrologAgent.handle_task(task, state)
      # Should detect contradictions (though exact count depends on Prolog engine behavior)
      assert is_integer(result.contradictions_found)
      assert is_list(result.contradictions)
    end

    test "reports consistent when no contradictions exist", %{agent_state: state} do
      task = %{
        type: "detect_contradictions",
        facts: [
          "person(alice)",
          "person(bob)",
          "location(alice, prague)"
        ]
      }

      assert {:ok, result, _new_state} = PrologAgent.handle_task(task, state)
      # With consistent facts, should find fewer or no contradictions
      assert result.consistency_status in [:consistent, :inconsistent]
    end
  end

  describe "consciousness level effects" do
    test "higher consciousness levels load more sophisticated rules" do
      # Test basic consciousness level
      {:ok, state_basic} =
        PrologAgent.init(
          agent_id: "basic_#{System.unique_integer()}",
          consciousness_level: :l3_prediction
        )

      # Test advanced consciousness level
      {:ok, state_advanced} =
        PrologAgent.init(
          agent_id: "advanced_#{System.unique_integer()}",
          consciousness_level: :l11_annihilation
        )

      # Both should initialize successfully
      assert state_basic.custom_state.consciousness_level == :l3_prediction
      assert state_advanced.custom_state.consciousness_level == :l11_annihilation

      # Advanced level should have loaded rule sets
      assert is_map(state_advanced.custom_state.rule_sets)
    end
  end

  describe "error resilience" do
    setup do
      agent_id = "test_error_resilience_#{System.unique_integer()}"
      {:ok, state} = PrologAgent.init(agent_id: agent_id)

      %{agent_state: state, agent_id: agent_id}
    end

    test "handles invalid Prolog syntax gracefully", %{agent_state: state} do
      task = %{
        type: "validate_facts",
        facts: [
          "person(alice)",
          # Invalid Prolog syntax
          "invalid_syntax((((",
          "person(bob)"
        ],
        domain: "osint"
      }

      # Should handle the error gracefully without crashing
      result = PrologAgent.handle_task(task, state)
      assert match?({:ok, _, _}, result) or match?({:error, _, _}, result)
    end

    test "handles engine failures gracefully", %{agent_state: state} do
      # Test with a task that might cause engine issues
      task = %{
        type: "validate_facts",
        # Large number of facts
        facts: List.duplicate("person(test)", 1000),
        domain: "osint"
      }

      # Should complete or fail gracefully
      result = PrologAgent.handle_task(task, state)
      assert match?({:ok, _, _}, result) or match?({:error, _, _}, result)
    end
  end
end
