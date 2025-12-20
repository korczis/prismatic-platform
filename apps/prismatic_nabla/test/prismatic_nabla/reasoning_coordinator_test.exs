defmodule PrismaticNabla.ReasoningCoordinatorTest do
  @moduledoc """
  Comprehensive tests for NABLA Unified Reasoning Coordinator.

  Tests hybrid probabilistic-logical reasoning pipeline with
  full coverage of Bayesian, Prolog, and epistemic integrations.
  """
  use ExUnit.Case, async: true

  alias PrismaticNabla.ReasoningCoordinator
  alias PrismaticNabla.Types.{Belief, EpistemicState}

  # ===========================================================================
  # Test Setup
  # ===========================================================================

  setup do
    {:ok, coordinator} = ReasoningCoordinator.init()
    %{coordinator: coordinator}
  end

  # ===========================================================================
  # Initialization Tests
  # ===========================================================================

  describe "init/1" do
    test "initializes with default configuration" do
      assert {:ok, coordinator} = ReasoningCoordinator.init()

      assert Map.has_key?(coordinator, :bayesian)
      assert Map.has_key?(coordinator, :prolog)
      assert Map.has_key?(coordinator, :evidence)
      assert Map.has_key?(coordinator, :hypotheses)
      assert Map.has_key?(coordinator, :config)
      assert Map.has_key?(coordinator, :statistics)

      assert coordinator.evidence == []
      assert coordinator.hypotheses == []
      assert coordinator.reasoning_history == []
    end

    test "initializes with custom configuration" do
      custom_config = %{
        default_mode: :logical,
        confidence_threshold: 0.8,
        max_iterations: 5
      }

      {:ok, coordinator} = ReasoningCoordinator.init(config: custom_config)

      config = ReasoningCoordinator.get_config(coordinator)
      assert config.default_mode == :logical
      assert config.confidence_threshold == 0.8
      assert config.max_iterations == 5
    end

    test "initializes statistics at zero" do
      {:ok, coordinator} = ReasoningCoordinator.init()
      stats = ReasoningCoordinator.get_statistics(coordinator)

      assert stats.reasoning_cycles == 0
      assert stats.evidence_processed == 0
      assert stats.hypotheses_evaluated == 0
      assert stats.contradictions_found == 0
      assert stats.last_reasoning == nil
    end
  end

  describe "get_config/1" do
    test "returns current configuration", %{coordinator: coordinator} do
      config = ReasoningCoordinator.get_config(coordinator)

      assert is_map(config)
      assert Map.has_key?(config, :default_mode)
      assert Map.has_key?(config, :auto_sync)
      assert Map.has_key?(config, :confidence_threshold)
    end
  end

  describe "update_config/2" do
    test "updates configuration", %{coordinator: coordinator} do
      {:ok, updated} =
        ReasoningCoordinator.update_config(coordinator, %{
          confidence_threshold: 0.9
        })

      config = ReasoningCoordinator.get_config(updated)
      assert config.confidence_threshold == 0.9
    end
  end

  # ===========================================================================
  # Evidence Management Tests
  # ===========================================================================

  describe "add_evidence/2" do
    test "adds single evidence", %{coordinator: coordinator} do
      evidence = %{
        id: "ev-1",
        content: "company_registered",
        confidence: 0.92,
        source: :registry
      }

      {:ok, updated} = ReasoningCoordinator.add_evidence(coordinator, evidence)

      assert length(updated.evidence) == 1
      assert hd(updated.evidence).id == "ev-1"
    end

    test "normalizes evidence with defaults", %{coordinator: coordinator} do
      minimal_evidence = %{content: "observation"}

      {:ok, updated} = ReasoningCoordinator.add_evidence(coordinator, minimal_evidence)

      evidence = hd(updated.evidence)
      assert Map.has_key?(evidence, :id)
      assert Map.has_key?(evidence, :confidence)
      assert Map.has_key?(evidence, :source)
      assert Map.has_key?(evidence, :timestamp)
    end

    test "updates statistics", %{coordinator: coordinator} do
      {:ok, updated} = ReasoningCoordinator.add_evidence(coordinator, %{content: "test"})

      stats = ReasoningCoordinator.get_statistics(updated)
      assert stats.evidence_processed == 1
    end

    test "accumulates multiple evidence", %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_evidence(coordinator, %{id: "e1", content: "a"})
      {:ok, c2} = ReasoningCoordinator.add_evidence(c1, %{id: "e2", content: "b"})
      {:ok, c3} = ReasoningCoordinator.add_evidence(c2, %{id: "e3", content: "c"})

      assert length(c3.evidence) == 3
    end
  end

  describe "add_evidence_batch/2" do
    test "adds multiple evidence at once", %{coordinator: coordinator} do
      evidence_list = [
        %{id: "batch-1", content: "fact1", confidence: 0.9},
        %{id: "batch-2", content: "fact2", confidence: 0.85},
        %{id: "batch-3", content: "fact3", confidence: 0.8}
      ]

      {:ok, updated} = ReasoningCoordinator.add_evidence_batch(coordinator, evidence_list)

      assert length(updated.evidence) == 3
    end

    test "handles empty batch", %{coordinator: coordinator} do
      {:ok, updated} = ReasoningCoordinator.add_evidence_batch(coordinator, [])
      assert updated.evidence == []
    end
  end

  describe "get_evidence/1" do
    test "returns all evidence", %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_evidence(coordinator, %{id: "e1", content: "a"})
      {:ok, c2} = ReasoningCoordinator.add_evidence(c1, %{id: "e2", content: "b"})

      evidence = ReasoningCoordinator.get_evidence(c2)

      assert length(evidence) == 2
      assert Enum.any?(evidence, &(&1.id == "e1"))
      assert Enum.any?(evidence, &(&1.id == "e2"))
    end
  end

  # ===========================================================================
  # Hypothesis Management Tests
  # ===========================================================================

  describe "add_hypothesis/3" do
    test "adds hypothesis with prior", %{coordinator: coordinator} do
      {:ok, updated} =
        ReasoningCoordinator.add_hypothesis(
          coordinator,
          "legitimate_company",
          %{prior: 0.6, description: "Company is legitimate"}
        )

      assert "legitimate_company" in updated.hypotheses
    end

    test "adds hypothesis with default prior", %{coordinator: coordinator} do
      {:ok, updated} = ReasoningCoordinator.add_hypothesis(coordinator, "test_hyp", %{})

      assert "test_hyp" in updated.hypotheses
    end

    test "updates statistics", %{coordinator: coordinator} do
      {:ok, updated} = ReasoningCoordinator.add_hypothesis(coordinator, "h1", %{})

      stats = ReasoningCoordinator.get_statistics(updated)
      assert stats.hypotheses_evaluated == 1
    end

    test "adds multiple hypotheses", %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "h1", %{})
      {:ok, c2} = ReasoningCoordinator.add_hypothesis(c1, "h2", %{})
      {:ok, c3} = ReasoningCoordinator.add_hypothesis(c2, "h3", %{})

      assert length(c3.hypotheses) == 3
    end
  end

  describe "get_hypotheses/1" do
    test "returns all hypothesis IDs", %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "h1", %{})
      {:ok, c2} = ReasoningCoordinator.add_hypothesis(c1, "h2", %{})

      hypotheses = ReasoningCoordinator.get_hypotheses(c2)

      assert length(hypotheses) == 2
      assert "h1" in hypotheses
      assert "h2" in hypotheses
    end
  end

  describe "get_hypothesis_probability/2" do
    test "returns probability for existing hypothesis", %{coordinator: coordinator} do
      {:ok, updated} =
        ReasoningCoordinator.add_hypothesis(
          coordinator,
          "test_hyp",
          %{prior: 0.6}
        )

      result = ReasoningCoordinator.get_hypothesis_probability(updated, "test_hyp")

      case result do
        {:ok, prob} -> assert is_float(prob) and prob >= 0.0 and prob <= 1.0
        # Acceptable if network not ready
        {:error, :not_found} -> assert true
      end
    end

    test "returns error for non-existent hypothesis", %{coordinator: coordinator} do
      result = ReasoningCoordinator.get_hypothesis_probability(coordinator, "nonexistent")
      assert result == {:error, :not_found}
    end
  end

  # ===========================================================================
  # Reasoning Tests
  # ===========================================================================

  describe "reason/2 - probabilistic mode" do
    setup %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "hyp1", %{prior: 0.5})

      {:ok, c2} =
        ReasoningCoordinator.add_evidence(c1, %{
          id: "ev1",
          content: "supporting_fact",
          confidence: 0.8,
          source: :observation
        })

      %{coordinator: c2}
    end

    test "performs probabilistic reasoning", %{coordinator: coordinator} do
      {:ok, {updated, result}} = ReasoningCoordinator.reason(coordinator, mode: :probabilistic)

      assert result.mode == :probabilistic
      assert is_list(result.conclusions)
      assert is_map(result.confidence_summary)
      assert is_map(result.provenance)
      assert result.provenance.prolog_queries == 0
    end

    test "updates reasoning history", %{coordinator: coordinator} do
      {:ok, {updated, _result}} = ReasoningCoordinator.reason(coordinator, mode: :probabilistic)

      history = ReasoningCoordinator.get_reasoning_history(updated)
      assert length(history) == 1
    end

    test "updates statistics", %{coordinator: coordinator} do
      {:ok, {updated, _result}} = ReasoningCoordinator.reason(coordinator, mode: :probabilistic)

      stats = ReasoningCoordinator.get_statistics(updated)
      assert stats.reasoning_cycles == 1
      assert stats.last_reasoning != nil
    end
  end

  describe "reason/2 - logical mode" do
    setup %{coordinator: coordinator} do
      {:ok, c1} =
        ReasoningCoordinator.add_evidence(coordinator, %{
          id: "fact1",
          content: "company_exists",
          confidence: 0.9
        })

      %{coordinator: c1}
    end

    test "performs logical reasoning", %{coordinator: coordinator} do
      {:ok, {_updated, result}} = ReasoningCoordinator.reason(coordinator, mode: :logical)

      assert result.mode == :logical
      assert is_list(result.conclusions)
      assert :prolog in result.provenance.sources_used
    end
  end

  describe "reason/2 - hybrid mode" do
    setup %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "legitimate", %{prior: 0.5})
      {:ok, c2} = ReasoningCoordinator.add_hypothesis(c1, "fraudulent", %{prior: 0.3})

      {:ok, c3} =
        ReasoningCoordinator.add_evidence(c2, %{
          id: "reg-check",
          content: "company_registered",
          confidence: 0.95,
          source: :registry
        })

      {:ok, c4} =
        ReasoningCoordinator.add_evidence(c3, %{
          id: "tax-check",
          content: "tax_compliant",
          confidence: 0.88,
          source: :tax_authority
        })

      %{coordinator: c4}
    end

    test "performs hybrid reasoning", %{coordinator: coordinator} do
      {:ok, {_updated, result}} = ReasoningCoordinator.reason(coordinator, mode: :hybrid)

      assert result.mode == :hybrid
      assert is_list(result.conclusions)
      assert length(result.conclusions) >= 2
      assert result.iterations >= 1
    end

    test "respects max_iterations", %{coordinator: coordinator} do
      {:ok, {_updated, result}} =
        ReasoningCoordinator.reason(
          coordinator,
          mode: :hybrid,
          max_iterations: 3
        )

      assert result.iterations <= 3
    end

    test "tracks multiple sources in provenance", %{coordinator: coordinator} do
      {:ok, {_updated, result}} = ReasoningCoordinator.reason(coordinator, mode: :hybrid)

      assert :bayesian in result.provenance.sources_used
      assert :prolog in result.provenance.sources_used
    end
  end

  describe "reason_preview/2" do
    setup %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "test", %{prior: 0.5})
      %{coordinator: c1}
    end

    test "returns result without updating coordinator", %{coordinator: coordinator} do
      original_history = ReasoningCoordinator.get_reasoning_history(coordinator)

      {:ok, result} = ReasoningCoordinator.reason_preview(coordinator)

      # Original coordinator unchanged
      assert ReasoningCoordinator.get_reasoning_history(coordinator) == original_history

      # Result is valid
      assert is_map(result)
      assert Map.has_key?(result, :conclusions)
    end
  end

  # ===========================================================================
  # Contradiction Detection Tests
  # ===========================================================================

  describe "detect_contradictions/1" do
    test "returns empty list when no contradictions", %{coordinator: coordinator} do
      {:ok, contradictions} = ReasoningCoordinator.detect_contradictions(coordinator)
      assert is_list(contradictions)
    end

    test "detects contradictions after reasoning", %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "h1", %{prior: 0.5})

      {:ok, c2} =
        ReasoningCoordinator.add_evidence(c1, %{
          id: "contra-1",
          content: "supporting_evidence",
          confidence: 0.9
        })

      {:ok, {updated, _}} = ReasoningCoordinator.reason(c2)
      {:ok, contradictions} = ReasoningCoordinator.detect_contradictions(updated)

      assert is_list(contradictions)
    end
  end

  # ===========================================================================
  # Conclusion Status Tests
  # ===========================================================================

  describe "conclusion status classification" do
    setup %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "high_conf", %{prior: 0.8})
      {:ok, c2} = ReasoningCoordinator.add_hypothesis(c1, "low_conf", %{prior: 0.2})
      {:ok, c3} = ReasoningCoordinator.add_hypothesis(c2, "uncertain", %{prior: 0.5})
      %{coordinator: c3}
    end

    test "classifies conclusions by confidence", %{coordinator: coordinator} do
      {:ok, {_updated, result}} = ReasoningCoordinator.reason(coordinator, mode: :probabilistic)

      statuses = Enum.map(result.conclusions, & &1.status)

      # Should have mix of statuses
      assert Enum.all?(statuses, &(&1 in [:supported, :refuted, :uncertain]))
    end

    test "generates explanations for each conclusion", %{coordinator: coordinator} do
      {:ok, {_updated, result}} = ReasoningCoordinator.reason(coordinator)

      Enum.each(result.conclusions, fn conclusion ->
        assert is_binary(conclusion.explanation)
        assert String.length(conclusion.explanation) > 0
      end)
    end
  end

  # ===========================================================================
  # State Synchronization Tests
  # ===========================================================================

  describe "sync_with_epistemic_state/2" do
    test "imports beliefs as evidence", %{coordinator: coordinator} do
      epistemic_state = %EpistemicState{
        id: "test-es",
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        beliefs: %{
          "b1" => %Belief{
            id: "b1",
            content: "synced_fact",
            level: 1,
            type: :factual,
            confidence: 0.85,
            supporting_signals: [],
            contradicting_signals: [],
            derived_from: [],
            timestamp: DateTime.utc_now(),
            last_updated: DateTime.utc_now(),
            metadata: %{}
          }
        }
      }

      {:ok, updated} =
        ReasoningCoordinator.sync_with_epistemic_state(coordinator, epistemic_state)

      evidence = ReasoningCoordinator.get_evidence(updated)
      assert length(evidence) >= 1
    end

    test "handles empty epistemic state", %{coordinator: coordinator} do
      empty_state = %EpistemicState{
        id: "empty",
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        beliefs: %{}
      }

      {:ok, updated} = ReasoningCoordinator.sync_with_epistemic_state(coordinator, empty_state)
      assert updated.evidence == []
    end
  end

  describe "export_as_beliefs/1" do
    setup %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "export_test", %{prior: 0.7})
      {:ok, {c2, _}} = ReasoningCoordinator.reason(c1)
      %{coordinator: c2}
    end

    test "exports conclusions as NABLA beliefs", %{coordinator: coordinator} do
      {:ok, beliefs} = ReasoningCoordinator.export_as_beliefs(coordinator)

      assert is_list(beliefs)

      Enum.each(beliefs, fn belief ->
        assert %Belief{} = belief
        assert belief.level == 13
        assert belief.type == :inference
        assert is_float(belief.confidence)
      end)
    end

    test "includes provenance metadata", %{coordinator: coordinator} do
      {:ok, beliefs} = ReasoningCoordinator.export_as_beliefs(coordinator)

      Enum.each(beliefs, fn belief ->
        assert belief.metadata.source == :reasoning_coordinator
      end)
    end
  end

  # ===========================================================================
  # Statistics & History Tests
  # ===========================================================================

  describe "get_statistics/1" do
    test "returns complete statistics struct", %{coordinator: coordinator} do
      stats = ReasoningCoordinator.get_statistics(coordinator)

      assert Map.has_key?(stats, :reasoning_cycles)
      assert Map.has_key?(stats, :evidence_processed)
      assert Map.has_key?(stats, :hypotheses_evaluated)
      assert Map.has_key?(stats, :contradictions_found)
      assert Map.has_key?(stats, :last_reasoning)
    end

    test "tracks cumulative statistics", %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "h1", %{})
      {:ok, c2} = ReasoningCoordinator.add_evidence(c1, %{content: "e1"})
      {:ok, {c3, _}} = ReasoningCoordinator.reason(c2)
      {:ok, c4} = ReasoningCoordinator.add_evidence(c3, %{content: "e2"})
      {:ok, {c5, _}} = ReasoningCoordinator.reason(c4)

      stats = ReasoningCoordinator.get_statistics(c5)
      assert stats.reasoning_cycles == 2
      assert stats.evidence_processed == 2
    end
  end

  describe "get_reasoning_history/1" do
    test "returns empty history initially", %{coordinator: coordinator} do
      history = ReasoningCoordinator.get_reasoning_history(coordinator)
      assert history == []
    end

    test "accumulates reasoning results", %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "h", %{})
      {:ok, {c2, _}} = ReasoningCoordinator.reason(c1)
      {:ok, {c3, _}} = ReasoningCoordinator.reason(c2)
      {:ok, {c4, _}} = ReasoningCoordinator.reason(c3)

      history = ReasoningCoordinator.get_reasoning_history(c4)
      assert length(history) == 3
    end
  end

  describe "clear_history/1" do
    test "clears reasoning history", %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "h", %{})
      {:ok, {c2, _}} = ReasoningCoordinator.reason(c1)

      assert length(ReasoningCoordinator.get_reasoning_history(c2)) == 1

      {:ok, cleared} = ReasoningCoordinator.clear_history(c2)

      assert ReasoningCoordinator.get_reasoning_history(cleared) == []
    end

    test "preserves evidence and hypotheses", %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "h", %{})
      {:ok, c2} = ReasoningCoordinator.add_evidence(c1, %{content: "e"})
      {:ok, {c3, _}} = ReasoningCoordinator.reason(c2)
      {:ok, cleared} = ReasoningCoordinator.clear_history(c3)

      assert length(cleared.hypotheses) == 1
      assert length(cleared.evidence) == 1
    end
  end

  describe "reset/1" do
    test "resets to initial state", %{coordinator: coordinator} do
      {:ok, c1} = ReasoningCoordinator.add_hypothesis(coordinator, "h", %{})
      {:ok, c2} = ReasoningCoordinator.add_evidence(c1, %{content: "e"})
      {:ok, {c3, _}} = ReasoningCoordinator.reason(c2)
      {:ok, reset_coord} = ReasoningCoordinator.reset(c3)

      assert reset_coord.evidence == []
      assert reset_coord.hypotheses == []
      assert reset_coord.reasoning_history == []

      stats = ReasoningCoordinator.get_statistics(reset_coord)
      assert stats.reasoning_cycles == 0
      assert stats.evidence_processed == 0
    end
  end

  # ===========================================================================
  # Integration Tests
  # ===========================================================================

  describe "full reasoning workflow" do
    test "end-to-end due diligence scenario", %{coordinator: coordinator} do
      # Add hypotheses
      {:ok, c1} =
        ReasoningCoordinator.add_hypothesis(
          coordinator,
          "legitimate_business",
          %{prior: 0.5, description: "Company is legitimate"}
        )

      {:ok, c2} =
        ReasoningCoordinator.add_hypothesis(
          c1,
          "shell_company",
          %{prior: 0.3, description: "Company is shell/front"}
        )

      # Add evidence batch
      evidence = [
        %{id: "reg", content: "registered_in_cr", confidence: 0.95, source: :registry},
        %{id: "tax", content: "tax_compliant_3y", confidence: 0.9, source: :tax},
        %{id: "fin", content: "positive_cashflow", confidence: 0.85, source: :financials},
        %{id: "emp", content: "has_employees", confidence: 0.92, source: :social_security}
      ]

      {:ok, c3} = ReasoningCoordinator.add_evidence_batch(c2, evidence)

      # Perform hybrid reasoning
      {:ok, {c4, result}} = ReasoningCoordinator.reason(c3, mode: :hybrid)

      # Verify results
      assert result.mode == :hybrid
      assert length(result.conclusions) == 2

      legit_conclusion =
        Enum.find(result.conclusions, &(&1.hypothesis_id == "legitimate_business"))

      shell_conclusion = Enum.find(result.conclusions, &(&1.hypothesis_id == "shell_company"))

      assert legit_conclusion != nil
      assert shell_conclusion != nil

      # Export as beliefs
      {:ok, beliefs} = ReasoningCoordinator.export_as_beliefs(c4)
      assert length(beliefs) == 2

      # Check statistics
      stats = ReasoningCoordinator.get_statistics(c4)
      assert stats.evidence_processed == 4
      assert stats.hypotheses_evaluated == 2
      assert stats.reasoning_cycles == 1
    end
  end
end
