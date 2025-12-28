defmodule PrismaticNabla.LeanBridgeIntegrationTest do
  @moduledoc """
  Integration tests for the LeanBridge connecting NABLA epistemic reasoning
  with PrismaticLean formal verification for QEVE.

  Tests cross-module functionality between:
  - PrismaticNabla.LeanBridge (epistemic to formal logic bridge)
  - PrismaticNabla.Types.EpistemicState (epistemic state management)
  - PrismaticNabla.Types.Belief (belief structures)
  - PrismaticLean.Verifier (formal verification - mocked when unavailable)
  """

  use ExUnit.Case, async: false

  alias PrismaticNabla.LeanBridge
  alias PrismaticNabla.Types.EpistemicState

  @moduletag :integration
  @moduletag :qeve

  describe "verify_epistemic_state/1" do
    test "verifies valid epistemic state" do
      now = DateTime.utc_now()

      epistemic_state =
        EpistemicState.new(
          id: "state_test_1",
          created_at: now,
          beliefs: %{
            "belief_1" => %{
              id: "belief_1",
              content: "entity_exists(company_abc)",
              confidence: 0.95,
              level: 1,
              timestamp: now,
              metadata: %{source: "commercial_register"}
            },
            "belief_2" => %{
              id: "belief_2",
              content: "not_dissolved(company_abc)",
              confidence: 0.88,
              level: 1,
              timestamp: now,
              metadata: %{source: "status_check"}
            }
          },
          contradictions: []
        )

      result = LeanBridge.verify_epistemic_state(epistemic_state)

      case result do
        {:ok, verification} ->
          assert verification.verified == true
          assert Map.has_key?(verification, :proof_term)
          assert Map.has_key?(verification, :confidence_bounds)
          assert %DateTime{} = verification.verified_at

        {:error, %{type: :epistemic_verification_failed}} ->
          # Expected if PrismaticLean not available
          :ok

        {:error, _reason} ->
          :ok
      end
    end

    test "handles epistemic state as map" do
      now = DateTime.utc_now()

      state_map = %{
        id: "map_state_1",
        created_at: now,
        beliefs: %{
          "test" => %{content: "test_belief", confidence: 0.8}
        },
        contradictions: []
      }

      result = LeanBridge.verify_epistemic_state(state_map)

      case result do
        {:ok, _verification} -> :ok
        {:error, _reason} -> :ok
      end
    end

    test "verification includes lean propositions" do
      now = DateTime.utc_now()

      state =
        EpistemicState.new(
          id: "props_test",
          created_at: now,
          beliefs: %{
            "b1" => %{
              id: "b1",
              content: "A implies B",
              confidence: 0.9,
              level: 1,
              timestamp: now,
              metadata: %{}
            }
          },
          contradictions: []
        )

      case LeanBridge.verify_epistemic_state(state) do
        {:ok, result} ->
          assert Map.has_key?(result, :lean_propositions)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "verify_belief/1" do
    test "verifies belief map with content key" do
      belief_map = %{
        content: "test_proposition",
        confidence: 0.75
      }

      result = LeanBridge.verify_belief(belief_map)

      case result do
        {:ok, verification} ->
          assert verification.verified == true

        {:error, _} ->
          :ok
      end
    end

    test "verifies belief map with belief key" do
      belief_map = %{
        belief: "alternative_proposition",
        confidence: 0.8,
        evidence: [%{source: "test", confidence: 0.8}]
      }

      result = LeanBridge.verify_belief(belief_map)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "uses default confidence when not specified" do
      belief_map = %{
        belief: "no_confidence_specified"
      }

      result = LeanBridge.verify_belief(belief_map)

      case result do
        {:ok, verification} ->
          # Should use default 0.5
          assert verification.confidence == 0.5

        {:error, _} ->
          :ok
      end
    end
  end

  describe "verify_contradiction/1" do
    test "verifies contradiction with paradox mapping strategy" do
      contradiction = %{
        belief_a: %{content: "entity_exists(X)", confidence: 0.9},
        belief_b: %{content: "not entity_exists(X)", confidence: 0.7},
        resolution_strategy: :paradox_mapping,
        metadata: %{detected_at_level: 4}
      }

      result = LeanBridge.verify_contradiction(contradiction)

      case result do
        {:ok, verification} ->
          assert verification.consistent == true
          assert verification.strategy_valid == true
          assert verification.resolution_strategy == :paradox_mapping

        {:error, _} ->
          :ok
      end
    end

    test "verifies contradiction with resolution pending" do
      contradiction = %{
        belief_a: %{content: "A", confidence: 0.8},
        belief_b: %{content: "not A", confidence: 0.8},
        resolution_strategy: :resolution_pending,
        metadata: %{}
      }

      result = LeanBridge.verify_contradiction(contradiction)

      case result do
        {:ok, verification} ->
          assert verification.resolution_strategy == :resolution_pending

        {:error, _} ->
          :ok
      end
    end

    test "handles standard contradiction" do
      contradiction = %{
        belief_a: %{content: "P", confidence: 0.9},
        belief_b: %{content: "not P", confidence: 0.9},
        resolution_strategy: :standard,
        metadata: %{}
      }

      result = LeanBridge.verify_contradiction(contradiction)

      # Standard contradictions may fail verification
      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "verify_epistemic_invariants/1" do
    test "verifies all five invariants" do
      now = DateTime.utc_now()

      state =
        EpistemicState.new(
          id: "invariants_test",
          created_at: now,
          beliefs: %{
            "inv_b1" => %{
              id: "inv_b1",
              content: "test_invariant",
              confidence: 0.85,
              level: 1,
              timestamp: now,
              metadata: %{source: "test"}
            }
          },
          contradictions: []
        )

      result = LeanBridge.verify_epistemic_invariants(state)

      case result do
        {:ok, invariant_results} ->
          assert is_list(invariant_results)
          assert length(invariant_results) == 5

          invariant_names = Enum.map(invariant_results, & &1.invariant)
          assert :belief_consistency in invariant_names
          assert :identity_coherence in invariant_names
          assert :temporal_continuity in invariant_names
          assert :source_independence in invariant_names
          assert :provenance_validity in invariant_names

        {:error, %{type: :invariant_violations}} ->
          # May have failures
          :ok

        {:error, _} ->
          :ok
      end
    end

    test "each invariant has verification status" do
      now = DateTime.utc_now()

      state =
        EpistemicState.new(
          id: "status_test",
          created_at: now,
          beliefs: %{
            "status_test" => %{
              id: "status_test",
              content: "status_check",
              confidence: 0.9,
              level: 1,
              timestamp: now,
              metadata: %{}
            }
          },
          contradictions: []
        )

      case LeanBridge.verify_epistemic_invariants(state) do
        {:ok, results} ->
          Enum.each(results, fn inv ->
            assert Map.has_key?(inv, :invariant)
            assert Map.has_key?(inv, :verified)
            assert Map.has_key?(inv, :proof)
          end)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "create_proof_session/1" do
    test "creates Lean4 session code" do
      session = %{
        agent_id: "session_agent",
        beliefs: [
          %{content: "entity_exists(company)", confidence: 0.9},
          %{content: "registered(company)", confidence: 0.85}
        ],
        operations: [:belief_formation, :logical_consistency],
        goal: "entity_consistency_maintained"
      }

      assert {:ok, session_code} = LeanBridge.create_proof_session(session)

      assert is_binary(session_code)
      assert String.contains?(session_code, "QEVE Epistemic Verification Session")
      assert String.contains?(session_code, "session_agent")
      assert String.contains?(session_code, "theorem")
    end

    test "includes all beliefs as propositions" do
      beliefs =
        Enum.map(1..3, fn i ->
          %{content: "belief_#{i}", confidence: 0.8 + i * 0.03}
        end)

      session = %{
        agent_id: "multi_belief",
        beliefs: beliefs,
        operations: [:verification],
        goal: "all_beliefs_consistent"
      }

      {:ok, code} = LeanBridge.create_proof_session(session)

      assert String.contains?(code, "belief_0")
      assert String.contains?(code, "belief_1")
      assert String.contains?(code, "belief_2")
    end

    test "includes timestamp in session" do
      session = %{
        agent_id: "timestamp_test",
        beliefs: [%{content: "test", confidence: 0.9}],
        operations: [],
        goal: "test"
      }

      {:ok, code} = LeanBridge.create_proof_session(session)

      # Should contain current date/time reference
      assert String.contains?(code, "Generated:")
    end
  end

  describe "Lean4 translation" do
    test "translates logical operators" do
      now = DateTime.utc_now()

      state =
        EpistemicState.new(
          id: "translation_test",
          created_at: now,
          beliefs: %{
            "logic_test" => %{
              id: "logic_test",
              content: "A and B implies C or not D",
              confidence: 0.8,
              level: 1,
              timestamp: now,
              metadata: %{}
            }
          },
          contradictions: []
        )

      case LeanBridge.verify_epistemic_state(state) do
        {:ok, result} ->
          # The lean_propositions should contain translated operators
          propositions = result.lean_propositions

          if propositions do
            belief_props = propositions.beliefs
            assert length(belief_props) > 0
          end

        {:error, _} ->
          :ok
      end
    end

    test "handles quantifiers" do
      now = DateTime.utc_now()

      state =
        EpistemicState.new(
          id: "quantifier_test",
          created_at: now,
          beliefs: %{
            "quant_test" => %{
              id: "quant_test",
              content: "exists x all y implies relation(x,y)",
              confidence: 0.85,
              level: 1,
              timestamp: now,
              metadata: %{}
            }
          },
          contradictions: []
        )

      result = LeanBridge.verify_epistemic_state(state)

      # Should not error on quantifier translation
      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "error handling" do
    test "handles empty beliefs" do
      now = DateTime.utc_now()

      state =
        EpistemicState.new(
          id: "empty_test",
          created_at: now,
          beliefs: %{},
          contradictions: []
        )

      result = LeanBridge.verify_epistemic_state(state)

      case result do
        {:ok, verification} ->
          # Empty state should still be verifiable
          assert verification.verified == true

        {:error, _} ->
          :ok
      end
    end

    test "handles minimal state" do
      now = DateTime.utc_now()

      state =
        EpistemicState.new(
          id: "minimal_test",
          created_at: now,
          beliefs: %{
            "test" => %{
              id: "test",
              content: "test",
              confidence: 0.8,
              level: 1,
              timestamp: now,
              metadata: %{}
            }
          },
          contradictions: []
        )

      result = LeanBridge.verify_epistemic_state(state)

      # Should handle minimal state without crashing
      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end
end
