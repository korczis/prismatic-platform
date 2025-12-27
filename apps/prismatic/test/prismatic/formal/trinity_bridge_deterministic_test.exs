defmodule Prismatic.Formal.TrinityBridgeDeterministicTest do
  @moduledoc """
  DETERMINISTIC TRINITY BRIDGE VERIFICATION TESTS
  ===============================================

  Tests that verify Trinity Bridge produces identical results for identical inputs,
  ensuring the inference pipeline is truly deterministic and meets ULTIMATE PROMPT requirements.

  Tests cover:
  1. Identical input → identical output (deterministic requirement)
  2. Full inference pipeline (KuzuDB → Prolog → Lean4 → Verdict)
  3. Epistemic IR generation and aggregation
  4. Trinity routing decisions
  """

  use ExUnit.Case, async: true

  alias Prismatic.Formal.TrinityBridge
  alias Prismatic.Formal.EpistemicIR
  alias Prismatic.Formal.TrinityRouter

  @moduletag :deterministic_test

  describe "deterministic inference pipeline" do
    test "identical inputs produce identical results" do
      # Prepare identical test data
      test_data = %{
        nodes: [
          %{
            id: "person:john",
            label: "Person",
            properties: %{name: "John", email: "john@example.com"}
          },
          %{id: "company:acme", label: "Company", properties: %{name: "ACME Corp"}}
        ],
        edges: [
          %{
            from: "person:john",
            to: "company:acme",
            type: "works_at",
            properties: %{since: "2024-01-01"}
          }
        ],
        constraints: [
          %{type: "required", property: "email"},
          %{type: "unique", property: "id"}
        ]
      }

      logic_rules = [
        "person(X) :- has_property(X, name, _)",
        "company(Y) :- has_property(Y, name, _)",
        "employment(X, Y) :- person(X), company(Y), works_at(X, Y)",
        "valid_employment(X, Y) :- employment(X, Y), has_property(X, email, _)"
      ]

      theorem_requirements = [
        "identity_verification_completeness",
        "relationship_transitivity"
      ]

      request = %{
        data: test_data,
        logic_rules: logic_rules,
        theorem_requirements: theorem_requirements,
        options: [timeout: 30_000, confidence_threshold: 0.8]
      }

      # Execute Trinity Bridge verification multiple times
      {:ok, bridge} = TrinityBridge.start_link()

      # First execution
      {:ok, result1} = TrinityBridge.verify_trinity(bridge, request)

      # Second execution with identical input
      {:ok, result2} = TrinityBridge.verify_trinity(bridge, request)

      # Third execution to be absolutely sure
      {:ok, result3} = TrinityBridge.verify_trinity(bridge, request)

      # Verify deterministic results
      assert result1.status == result2.status
      assert result1.status == result3.status

      assert result1.confidence_score == result2.confidence_score
      assert result1.confidence_score == result3.confidence_score

      # Verify KuzuDB validation consistency
      assert result1.kuzu_validation.nodes_valid == result2.kuzu_validation.nodes_valid
      assert result1.kuzu_validation.edges_valid == result2.kuzu_validation.edges_valid

      # Verify Prolog inference consistency
      assert result1.prolog_inference.inference_successful ==
               result2.prolog_inference.inference_successful

      assert result1.prolog_inference.solution_count == result2.prolog_inference.solution_count

      # Verify Lean4 proof consistency
      assert result1.lean4_proofs.proofs_generated == result2.lean4_proofs.proofs_generated

      assert result1.lean4_proofs.all_theorems_verified ==
               result2.lean4_proofs.all_theorems_verified

      GenServer.stop(bridge)
    end

    test "full inference loop produces valid epistemic IR" do
      # Test with employment verification claim
      claim_data = %{
        nodes: [
          %{
            id: "person:alice",
            label: "Person",
            properties: %{name: "Alice", email: "alice@tech.com"}
          },
          %{
            id: "company:tech",
            label: "Company",
            properties: %{name: "TechCorp", industry: "Technology"}
          }
        ],
        edges: [
          %{
            from: "person:alice",
            to: "company:tech",
            type: "works_at",
            properties: %{role: "Engineer", verified: true}
          }
        ]
      }

      logic_rules = [
        "verified_employment(X, Y) :- person(X), company(Y), works_at(X, Y, verified)",
        "has_technical_role(X) :- works_at(X, Y, engineer), company(Y, technology)"
      ]

      request = %{
        data: claim_data,
        logic_rules: logic_rules,
        theorem_requirements: ["identity_verification_completeness"],
        options: [confidence_threshold: 0.7]
      }

      {:ok, bridge} = TrinityBridge.start_link()
      {:ok, result} = TrinityBridge.verify_trinity(bridge, request)

      # Convert to Epistemic IR
      {:ok, ir_nodes} = EpistemicIR.from_trinity_result(result)

      # Verify IR structure
      # At least evidence + verdict
      assert length(ir_nodes) >= 2

      # Find verdict node
      verdict_node = Enum.find(ir_nodes, &(&1.type == :verdict))
      assert verdict_node != nil
      assert verdict_node.confidence >= 0.0
      assert verdict_node.confidence <= 1.0

      # Verify verdict has dependencies
      assert length(verdict_node.dependencies) > 0

      # Validate each IR node
      for ir_node <- ir_nodes do
        assert :ok = EpistemicIR.validate(ir_node)
      end

      # Test aggregation
      evidence_nodes = Enum.filter(ir_nodes, &(&1.type in [:evidence, :proof]))
      {:ok, aggregate_verdict} = EpistemicIR.aggregate_evidence(evidence_nodes)

      assert aggregate_verdict.type == :verdict
      assert aggregate_verdict.confidence >= 0.0
      assert aggregate_verdict.confidence <= 1.0

      GenServer.stop(bridge)
    end

    test "routing decisions are deterministic" do
      test_cases = [
        # Simple claim - should route to fast path
        {
          "Alice works at TechCorp",
          %{risk_level: :low, performance_required: true},
          :fast_path
        },

        # Security claim - should route to full path
        {
          "User has admin access to financial system",
          %{domain: :security, risk_level: :critical},
          :full_path
        },

        # Mathematical claim - should use Lean4
        {
          "Cryptographic signature verifies correctly",
          %{domain: :cryptography, mathematical_proof_required: true},
          :lean4_only
        },

        # High confidence Prolog result - might skip Lean4
        {
          "Employee record exists in database",
          %{prolog_confidence: 0.95, risk_level: :low},
          :skip_lean4
        }
      ]

      # Test each case multiple times for determinism
      for {claim_text, context, expected_decision} <- test_cases do
        # Execute routing decision 5 times
        decisions =
          for _i <- 1..5 do
            TrinityRouter.route_claim(claim_text, context)
          end

        # All decisions should be identical
        assert Enum.uniq(decisions) == [expected_decision],
               "Routing decision for '#{claim_text}' is not deterministic: #{inspect(decisions)}"

        # Verify phases are consistent
        phases = TrinityRouter.routing_to_phases(expected_decision)
        assert is_list(phases)
        assert length(phases) > 0

        # Verify explanation is consistent
        explanation1 = TrinityRouter.explain_routing(claim_text, context, expected_decision)
        explanation2 = TrinityRouter.explain_routing(claim_text, context, expected_decision)
        assert explanation1 == explanation2
      end
    end

    test "error handling is deterministic" do
      # Test with malformed data
      malformed_data = %{
        nodes: [
          # Invalid: nil id
          %{id: nil, label: "Person", properties: %{}}
        ],
        edges: [
          # Invalid: nonexistent nodes
          %{from: "person:1", to: "nonexistent:2", type: "invalid"}
        ]
      }

      request = %{
        data: malformed_data,
        logic_rules: [],
        theorem_requirements: [],
        options: []
      }

      {:ok, bridge} = TrinityBridge.start_link()

      # Execute multiple times - should consistently handle errors
      {:ok, result1} = TrinityBridge.verify_trinity(bridge, request)
      {:ok, result2} = TrinityBridge.verify_trinity(bridge, request)

      # Error results should be deterministic
      assert result1.status == result2.status
      assert result1.confidence_score == result2.confidence_score
      assert length(result1.error_details) == length(result2.error_details)

      GenServer.stop(bridge)
    end

    test "confidence scoring is deterministic and bounded" do
      # Test various confidence scenarios
      test_scenarios = [
        # All systems successful
        %{
          kuzu_validation: %{
            nodes_valid: true,
            edges_valid: true,
            constraints_satisfied: true,
            invariants_hold: true
          },
          prolog_inference: %{inference_successful: true, solutions: ["solution1", "solution2"]},
          lean4_proofs: %{proofs_generated: true, all_theorems_verified: true}
        },

        # Mixed results
        %{
          kuzu_validation: %{
            nodes_valid: true,
            edges_valid: false,
            constraints_satisfied: true,
            invariants_hold: true
          },
          prolog_inference: %{inference_successful: true, solutions: ["solution1"]},
          lean4_proofs: %{proofs_generated: false, all_theorems_verified: false}
        },

        # All systems failed
        %{
          kuzu_validation: %{
            nodes_valid: false,
            edges_valid: false,
            constraints_satisfied: false,
            invariants_hold: false
          },
          prolog_inference: %{inference_successful: false, solutions: []},
          lean4_proofs: %{proofs_generated: false, all_theorems_verified: false}
        }
      ]

      for scenario <- test_scenarios do
        # Convert each scenario to IR multiple times
        {:ok, ir_nodes1} =
          EpistemicIR.from_trinity_result(%{
            status: :success,
            kuzu_validation: scenario.kuzu_validation,
            prolog_inference: scenario.prolog_inference,
            lean4_proofs: scenario.lean4_proofs,
            # This will be recalculated
            confidence_score: 0.75
          })

        {:ok, ir_nodes2} =
          EpistemicIR.from_trinity_result(%{
            status: :success,
            kuzu_validation: scenario.kuzu_validation,
            prolog_inference: scenario.prolog_inference,
            lean4_proofs: scenario.lean4_proofs,
            confidence_score: 0.75
          })

        # Confidence scores should be identical
        verdict1 = Enum.find(ir_nodes1, &(&1.type == :verdict))
        verdict2 = Enum.find(ir_nodes2, &(&1.type == :verdict))

        assert verdict1.confidence == verdict2.confidence
        assert verdict1.confidence >= 0.0
        assert verdict1.confidence <= 1.0

        # Evidence nodes should have consistent confidence
        evidence1 = Enum.filter(ir_nodes1, &(&1.type in [:evidence, :proof]))
        evidence2 = Enum.filter(ir_nodes2, &(&1.type in [:evidence, :proof]))

        for {ev1, ev2} <- Enum.zip(evidence1, evidence2) do
          assert ev1.confidence == ev2.confidence
          assert ev1.confidence >= 0.0
          assert ev1.confidence <= 1.0
        end
      end
    end
  end

  describe "inference chain validation" do
    test "kuzu -> prolog -> lean4 data flow is correct" do
      # Test that data flows correctly through the inference chain
      test_data = %{
        nodes: [
          %{id: "user:bob", label: "User", properties: %{name: "Bob", role: "admin"}},
          %{id: "system:db", label: "System", properties: %{name: "Database", type: "financial"}}
        ],
        edges: [
          %{from: "user:bob", to: "system:db", type: "has_access", properties: %{level: "full"}}
        ]
      }

      # Prolog rules that depend on KuzuDB validation results
      logic_rules = [
        "admin_user(X) :- user(X), has_role(X, admin)",
        "financial_system(Y) :- system(Y), has_type(Y, financial)",
        "high_risk_access(X, Y) :- admin_user(X), financial_system(Y), has_access(X, Y)"
      ]

      # Lean4 theorems that depend on Prolog inference
      theorem_requirements = [
        "access_control_completeness",
        "financial_system_security"
      ]

      request = %{
        data: test_data,
        logic_rules: logic_rules,
        theorem_requirements: theorem_requirements,
        options: [confidence_threshold: 0.8]
      }

      {:ok, bridge} = TrinityBridge.start_link()
      {:ok, result} = TrinityBridge.verify_trinity(bridge, request)

      # Verify that each phase produces expected outputs
      assert is_map(result.kuzu_validation)
      assert is_boolean(result.kuzu_validation.nodes_valid)
      assert is_boolean(result.kuzu_validation.edges_valid)

      assert is_map(result.prolog_inference)
      assert is_boolean(result.prolog_inference.inference_successful)
      assert is_list(result.prolog_inference.solutions)

      assert is_map(result.lean4_proofs)
      assert is_boolean(result.lean4_proofs.proofs_generated)

      # Verify confidence calculation
      assert is_float(result.confidence_score)
      assert result.confidence_score >= 0.0
      assert result.confidence_score <= 1.0

      # Verify status consistency
      assert result.status in [:success, :failure, :partial]

      GenServer.stop(bridge)
    end

    test "verdict generation includes all required fields" do
      simple_request = %{
        data: %{
          nodes: [%{id: "test:1", label: "Test", properties: %{valid: true}}],
          edges: []
        },
        logic_rules: ["test_fact(test_1)"],
        theorem_requirements: ["simple_test_theorem"],
        options: [confidence_threshold: 0.5]
      }

      {:ok, bridge} = TrinityBridge.start_link()
      {:ok, result} = TrinityBridge.verify_trinity(bridge, simple_request)

      # Convert to IR and verify verdict structure
      {:ok, ir_nodes} = EpistemicIR.from_trinity_result(result)
      verdict = Enum.find(ir_nodes, &(&1.type == :verdict))

      assert verdict != nil
      assert verdict.id != nil
      assert verdict.type == :verdict
      assert verdict.status in [:pending, :validated, :refuted, :unknown]
      assert is_float(verdict.confidence)
      assert verdict.provenance == :trinity_bridge
      assert is_list(verdict.dependencies)
      assert length(verdict.dependencies) > 0
      assert %DateTime{} = verdict.timestamp
      assert verdict.version != nil

      # Verify verdict content
      assert is_map(verdict.content)
      assert Map.has_key?(verdict.content, :overall_status)
      assert Map.has_key?(verdict.content, :confidence_score)

      GenServer.stop(bridge)
    end
  end
end
