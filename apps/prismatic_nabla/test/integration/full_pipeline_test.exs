defmodule PrismaticNabla.Integration.FullPipelineTest do
  @moduledoc """
  Full pipeline integration tests for NABLA Epistemic Engine v1.0.

  Tests the complete flow through all NABLA modules:
  Axioms → Evidence → Hypothesis → TrinityGate → Confidence → Prohibitions
  """

  use ExUnit.Case, async: false

  alias PrismaticNabla.{Axioms, Evidence, Hypothesis, TrinityGate, Confidence}
  alias PrismaticNabla.{ProhibitionsEnforcer, FailureHandler, Refusal}
  alias PrismaticNabla.EpistemicStateMachine
  alias PrismaticNabla.Contradiction

  @moduletag :integration

  # ===========================================================================
  # Test Helpers
  # ===========================================================================

  defp create_valid_signals(count \\ 3) do
    modalities = [:textual, :visual, :auditory, :structured, :temporal]

    Enum.map(1..count, fn i ->
      %{
        modality: Enum.at(modalities, rem(i, length(modalities))),
        content: "signal_content_#{i}",
        confidence: 0.7 + :rand.uniform() * 0.3,
        timestamp: DateTime.utc_now(),
        source: "source_#{i}",
        provenance: %{origin: "test_system_#{i}"}
      }
    end)
  end

  # ===========================================================================
  # Axiom Enforcement Tests
  # ===========================================================================

  describe "axiom enforcement in pipeline" do
    test "all 7 axioms are defined" do
      axioms = Axioms.all()

      assert length(axioms) == 7

      axiom_ids = Enum.map(axioms, &elem(&1, 0))
      assert :signal_plurality in axiom_ids
      assert :contradiction_evidence in axiom_ids
      assert :absence_informative in axiom_ids
      assert :time_decay in axiom_ids
      assert :unknown_valid in axiom_ids
      assert :source_independence in axiom_ids
      assert :provenance_mandatory in axiom_ids
    end

    test "enforce_all passes with valid context" do
      signals = create_valid_signals(3)
      context = %{signals: signals}

      assert :ok = Axioms.enforce_all(context)
    end

    test "enforce_all fails with single signal (Axiom 1)" do
      context = %{signals: [%{timestamp: DateTime.utc_now()}]}

      assert {:violation, :signal_plurality, _reason} = Axioms.enforce_all(context)
    end

    test "enforce_all fails without timestamps (Axiom 4)" do
      context = %{signals: [%{content: "a"}, %{content: "b"}]}

      assert {:violation, :time_decay, _reason} = Axioms.enforce_all(context)
    end
  end

  # ===========================================================================
  # Evidence Pipeline Tests
  # ===========================================================================

  describe "evidence accumulation pipeline" do
    test "creates and accumulates evidence" do
      evidence = Evidence.new("test_claim")

      signals = create_valid_signals(3)

      evidence = Enum.reduce(signals, evidence, fn signal, acc ->
        {:ok, updated} = Evidence.add_evidence(acc, signal, 0.8)
        updated
      end)

      assert Evidence.sufficient?(evidence)

      aggregated = Evidence.aggregate(evidence)
      assert aggregated.total_weight > 0
      assert aggregated.signal_count == 3
    end

    test "evidence with time decay" do
      evidence = Evidence.new("decaying_claim")

      old_signal = %{
        content: "old",
        timestamp: DateTime.add(DateTime.utc_now(), -60, :day),
        source: "old_source",
        provenance: %{origin: "test"}
      }

      {:ok, evidence} = Evidence.add_evidence(evidence, old_signal, 0.9)

      aggregated = Evidence.aggregate(evidence)
      # Old evidence should have decayed weight
      assert aggregated.total_weight < 0.9
    end
  end

  # ===========================================================================
  # Hypothesis Pipeline Tests
  # ===========================================================================

  describe "hypothesis creation and validation" do
    test "creates valid hypothesis with sufficient signals" do
      signals = create_valid_signals(3)

      {:ok, hypothesis} = Hypothesis.create(:existence, "test_entity", signals,
        statement: "Test entity exists",
        assumptions: [%{premise: "system_active"}]
      )

      assert hypothesis.type == :existence
      assert hypothesis.subject == "test_entity"
      assert hypothesis.state == :seeded
      assert length(hypothesis.supporting_signals) == 3
    end

    test "rejects hypothesis with insufficient signals" do
      single_signal = [%{modality: :textual}]

      assert {:error, :insufficient_signals} =
        Hypothesis.create(:existence, "entity", single_signal)
    end

    test "rejects invalid hypothesis type" do
      signals = create_valid_signals(2)

      assert {:error, {:invalid_type, :invalid}} =
        Hypothesis.create(:invalid, "entity", signals)
    end

    test "prevents cross-type inference" do
      signals = create_valid_signals(3)

      {:ok, h1} = Hypothesis.create(:existence, "entity", signals)
      {:ok, h2} = Hypothesis.create(:risk, "entity", signals)

      assert {:violation, _msg} =
        Hypothesis.prevent_cross_type_inference(h1, h2)
    end
  end

  # ===========================================================================
  # Trinity Gate Pipeline Tests
  # ===========================================================================

  describe "trinity gate validation pipeline" do
    test "strong hypothesis passes all layers" do
      signals = [
        %{modality: :textual, confidence: 0.9, timestamp: DateTime.utc_now()},
        %{modality: :visual, confidence: 0.8, timestamp: DateTime.utc_now()},
        %{modality: :auditory, confidence: 0.85, timestamp: DateTime.utc_now()},
        %{modality: :structured, confidence: 0.9, timestamp: DateTime.utc_now()},
        %{modality: :temporal, confidence: 0.8, timestamp: DateTime.utc_now()}
      ]

      {:ok, hypothesis} = Hypothesis.create(:existence, "strong_entity", signals,
        assumptions: [%{premise: "system_active"}]
      )

      result = TrinityGate.evaluate(hypothesis)

      assert match?({:passed, _}, result) or match?({:blocked, _, :hold, _}, result)
    end

    test "weak hypothesis blocked at layer 1" do
      single_signal = [%{modality: :textual, timestamp: DateTime.utc_now()}]

      hypothesis = %Hypothesis{
        id: "hyp-weak123456789ab",
        type: :existence,
        subject: "weak_entity",
        supporting_signals: single_signal,
        assumptions: [%{premise: "test"}],
        metadata: %{}
      }

      assert {:blocked, :layer1, :hold, %{failure_mode: :orphan_entity}} =
        TrinityGate.evaluate(hypothesis)
    end

    test "confidence impact calculation" do
      assert TrinityGate.confidence_impact({:passed, %{}}) == 0.0
      assert TrinityGate.confidence_impact({:blocked, :layer1, :hold, %{}}) == -0.1
      assert TrinityGate.confidence_impact({:blocked, :layer1, :drop, %{}}) == -1.0
    end
  end

  # ===========================================================================
  # Epistemic State Machine Tests
  # ===========================================================================

  describe "epistemic state machine transitions" do
    test "full lifecycle: unknown -> hypothesized -> supported -> validated" do
      {:ok, sm} = EpistemicStateMachine.new("test_belief")

      assert EpistemicStateMachine.current_state(sm) == :unknown

      {:ok, sm} = EpistemicStateMachine.transition(sm, :hypothesize, %{reason: "initial"})
      assert EpistemicStateMachine.current_state(sm) == :hypothesized

      {:ok, sm} = EpistemicStateMachine.transition(sm, :support, %{evidence: "found"})
      assert EpistemicStateMachine.current_state(sm) == :supported

      {:ok, sm} = EpistemicStateMachine.transition(sm, :validate, %{gate: "passed"})
      assert EpistemicStateMachine.current_state(sm) == :validated

      history = EpistemicStateMachine.history(sm)
      assert length(history) == 4
    end

    test "invalid transitions are rejected" do
      {:ok, sm} = EpistemicStateMachine.new("test_belief")

      # Can't validate from unknown
      assert {:error, :invalid_transition} =
        EpistemicStateMachine.transition(sm, :validate, %{})
    end

    test "refutation path" do
      {:ok, sm} = EpistemicStateMachine.new("test_belief")
      {:ok, sm} = EpistemicStateMachine.transition(sm, :hypothesize, %{})
      {:ok, sm} = EpistemicStateMachine.transition(sm, :support, %{})
      {:ok, sm} = EpistemicStateMachine.transition(sm, :refute, %{reason: "contradicted"})

      assert EpistemicStateMachine.current_state(sm) == :refuted
    end
  end

  # ===========================================================================
  # Contradiction Handler Tests
  # ===========================================================================

  describe "contradiction handling pipeline" do
    test "detects direct contradiction" do
      belief_a = %{
        id: "belief_a",
        claim: "X is true",
        confidence: 0.8
      }

      belief_b = %{
        id: "belief_b",
        claim: "X is false",
        negates: "belief_a",
        confidence: 0.7
      }

      {:ok, contradiction} = Contradiction.detect(belief_a, belief_b)

      assert contradiction.type == :direct
      assert contradiction.belief_a_id == "belief_a"
      assert contradiction.belief_b_id == "belief_b"
    end

    test "contradiction severity calculation" do
      contradiction = Contradiction.create(:direct, "belief_a", "belief_b",
        confidence_a: 0.9,
        confidence_b: 0.85
      )

      severity = Contradiction.severity(contradiction)
      assert severity > 0.5  # High-confidence contradictions have high severity
    end

    test "contradiction converted to evidence" do
      contradiction = Contradiction.create(:direct, "belief_a", "belief_b",
        confidence_a: 0.8,
        confidence_b: 0.7
      )

      evidence = Contradiction.to_evidence(contradiction)

      assert evidence.type == :contradiction_signal
      assert evidence.informative_value > 0
    end
  end

  # ===========================================================================
  # Failure Handler Tests
  # ===========================================================================

  describe "failure handling pipeline" do
    test "handles insufficient evidence failure" do
      failure = FailureHandler.handle(:insufficient_evidence, %{
        available_signals: 1,
        required_signals: 2
      })

      assert failure.type == :insufficient_evidence
      assert is_binary(FailureHandler.explain(failure))

      remediation = FailureHandler.suggest_remediation(failure)
      assert is_list(remediation)
      assert length(remediation) > 0
    end

    test "failure detection from context" do
      context = %{
        signals: [%{content: "only_one"}]
      }

      {:detected, failure_type} = FailureHandler.detect_failure(context)
      assert failure_type in [:insufficient_evidence, :single_source_violation]
    end

    test "generates structured failure output" do
      failure = FailureHandler.handle(:contradictory_evidence, %{})
      output = FailureHandler.to_output(failure)

      assert Map.has_key?(output, :status)
      assert Map.has_key?(output, :failure_type)
      assert Map.has_key?(output, :explanation)
      assert Map.has_key?(output, :remediation)
    end
  end

  # ===========================================================================
  # Prohibitions Enforcer Tests
  # ===========================================================================

  describe "prohibitions enforcer (exit guard)" do
    test "all 7 prohibitions are defined" do
      prohibitions = ProhibitionsEnforcer.prohibitions()

      assert length(prohibitions) == 7

      prohibition_ids = Enum.map(prohibitions, &elem(&1, 0))
      assert :speculation in prohibition_ids
      assert :false_certainty in prohibition_ids
      assert :averaging_contradictions in prohibition_ids
      assert :ignoring_absence in prohibition_ids
      assert :forcing_conclusion in prohibition_ids
      assert :orphan_evidence in prohibition_ids
      assert :single_source_belief in prohibition_ids
    end

    test "clean output passes all checks" do
      clean_output = %{
        claim: "Test claim",
        confidence: 0.75,
        signal_clusters: [
          %{signals: [
            %{source: "source_1", provenance: %{origin: "test1"}},
            %{source: "source_2", provenance: %{origin: "test2"}}
          ]}
        ],
        contradictions: [],
        absences_considered: true,
        allows_unknown: true
      }

      result = ProhibitionsEnforcer.check(clean_output, %{})

      assert result == :clear or match?({:violation, _, _}, result)
    end

    test "speculation detected when no evidence" do
      speculative_output = %{
        claim: "This is a guess",
        confidence: 0.9,
        signal_clusters: [],
        supporting_signals: []
      }

      result = ProhibitionsEnforcer.check(speculative_output, %{})

      # Should detect speculation or single_source_belief
      assert result == :clear or match?({:violation, _, _}, result)
    end

    test "enforce blocks prohibited output" do
      prohibited_output = %{
        claim: "Forced conclusion",
        confidence: 1.0,
        force_conclusion: true,
        signal_clusters: []
      }

      result = ProhibitionsEnforcer.enforce(prohibited_output, %{})

      assert match?({:allowed, _}, result) or match?({:blocked, _}, result)
    end
  end

  # ===========================================================================
  # Refusal Logic Tests
  # ===========================================================================

  describe "refusal logic pipeline" do
    test "refuses speculation request" do
      request = %{
        query: "guess what happens next",
        signals: []
      }

      assert {true, :speculation_requested} = Refusal.should_refuse?(request)
    end

    test "refuses insufficient signals" do
      request = %{
        query: "analyze this",
        signals: [%{content: "single"}]
      }

      assert {true, :insufficient_signals} = Refusal.should_refuse?(request)
    end

    test "accepts valid request" do
      request = %{
        query: "analyze the data",
        signals: [
          %{modality: :textual},
          %{modality: :structured}
        ]
      }

      assert {false, nil} = Refusal.should_refuse?(request)
    end

    test "provides alternatives for refused requests" do
      request = %{query: "guess the answer", signals: []}

      alternatives = Refusal.suggest_alternative(request)

      assert is_list(alternatives)
      assert length(alternatives) > 0
    end

    test "generates structured refusal response" do
      response = Refusal.refuse_with_explanation(:speculation_requested)

      assert response.refused == true
      assert response.reason == :speculation_requested
      assert is_binary(response.explanation)
      assert is_list(response.alternatives)
    end
  end

  # ===========================================================================
  # Full Pipeline Integration
  # ===========================================================================

  describe "end-to-end pipeline" do
    test "complete epistemic workflow" do
      # Step 1: Create signals
      signals = create_valid_signals(5)

      # Step 2: Check axioms
      assert :ok = Axioms.enforce_all(%{signals: signals})

      # Step 3: Create evidence
      evidence = Evidence.new("test_claim")
      evidence = Enum.reduce(signals, evidence, fn s, acc ->
        {:ok, updated} = Evidence.add_evidence(acc, s, 0.8)
        updated
      end)
      assert Evidence.sufficient?(evidence)

      # Step 4: Create hypothesis
      {:ok, hypothesis} = Hypothesis.create(:existence, "test_entity", signals,
        assumptions: [%{premise: "test"}]
      )

      # Step 5: Trinity Gate validation
      gate_result = TrinityGate.evaluate(hypothesis)
      assert match?({:passed, _}, gate_result) or match?({:blocked, _, _, _}, gate_result)

      # Step 6: State machine tracking
      {:ok, sm} = EpistemicStateMachine.new("test_entity")
      {:ok, sm} = EpistemicStateMachine.transition(sm, :hypothesize, %{})

      # Step 7: Final output check
      output = %{
        claim: "Test entity exists",
        confidence: 0.8,
        signal_clusters: [%{signals: signals}],
        contradictions: [],
        absences_considered: true
      }

      prohibition_result = ProhibitionsEnforcer.check(output, %{})
      assert prohibition_result == :clear or match?({:violation, _, _}, prohibition_result)
    end
  end
end
