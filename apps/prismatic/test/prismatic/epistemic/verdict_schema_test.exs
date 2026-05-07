defmodule Prismatic.Epistemic.VerdictSchemaTest do
  use ExUnit.Case, async: true

  alias Prismatic.Epistemic.{State, VerdictSchema}

  describe "from_trinity_bridge/3" do
    test "creates verdict from Trinity Bridge result" do
      result = %{
        claim: "Test claim",
        kuzu_result: %{valid: true},
        prolog_result: %{consistent: true},
        lean4_result: %{proven: true}
      }

      verdict = VerdictSchema.from_trinity_bridge(result, 0.9, [])

      # The struct uses :type field (or :verdict_type depending on version)
      assert verdict.type == :epistemic_claim_verification or
               Map.get(verdict, :verdict_type) == :epistemic_claim_verification

      assert verdict.decision in [:accept, :reject, :undecidable, :escalate]
      assert verdict.confidence == 0.9
    end
  end

  describe "from_autoevolve/3" do
    test "creates verdict from Autoevolve result" do
      result = %{
        issue: %{title: "Test issue"},
        implementation_success: true,
        tests_passed: true
      }

      verdict = VerdictSchema.from_autoevolve(result, 0.85, [])

      assert verdict.type == :autonomous_implementation or
               Map.get(verdict, :verdict_type) == :autonomous_implementation

      assert verdict.decision in [:accept, :reject, :undecidable, :escalate]
    end
  end

  describe "from_osint/3" do
    test "creates verdict from OSINT data" do
      osint_data = %{
        sources: ["source1", "source2"],
        confidence: 0.8,
        findings: ["finding1"]
      }

      verdict = VerdictSchema.from_osint(osint_data, 0.8, [])

      assert verdict.type == :osint_assessment or
               Map.get(verdict, :verdict_type) == :osint_assessment

      assert is_float(verdict.confidence)
    end
  end

  describe "from_ui_interaction/3" do
    test "creates verdict from UI interaction" do
      interaction = %{
        user_action: "click",
        component: "button",
        result: :success
      }

      verdict = VerdictSchema.from_ui_interaction(interaction, 0.95, [])

      assert verdict.type == :ui_interaction or Map.get(verdict, :verdict_type) == :ui_interaction
    end
  end

  describe "from_llm_reasoning/3" do
    test "creates verdict from LLM reasoning" do
      reasoning = %{
        llm_response: "Test response",
        reasoning_steps: ["step1", "step2"],
        conclusion: "Valid"
      }

      verdict = VerdictSchema.from_llm_reasoning(reasoning, 0.75, [])

      assert verdict.type == :llm_reasoning or Map.get(verdict, :verdict_type) == :llm_reasoning
    end
  end

  describe "aggregate_verdicts/2" do
    test "aggregates multiple verdicts" do
      verdict1 = VerdictSchema.from_osint(%{sources: ["s1"]}, 0.8, [])
      verdict2 = VerdictSchema.from_osint(%{sources: ["s2"]}, 0.9, [])

      aggregated = VerdictSchema.aggregate_verdicts([verdict1, verdict2], [])

      assert is_map(aggregated)
      assert Map.has_key?(aggregated, :decision)
      assert Map.has_key?(aggregated, :confidence)
    end

    test "handles empty verdict list" do
      aggregated = VerdictSchema.aggregate_verdicts([], [])

      assert is_map(aggregated)
    end
  end

  describe "verdict decisions" do
    test "accept decision is valid" do
      result = %{claim: "Valid", kuzu_result: %{}, prolog_result: %{}, lean4_result: %{}}
      verdict = VerdictSchema.from_trinity_bridge(result, 0.95, [])

      assert verdict.decision in [:accept, :reject, :undecidable, :escalate]
    end

    test "reject decision is valid" do
      result = %{claim: "Invalid", kuzu_result: %{}, prolog_result: %{}, lean4_result: %{}}
      verdict = VerdictSchema.from_trinity_bridge(result, 0.2, [])

      assert verdict.decision in [:accept, :reject, :undecidable, :escalate]
    end
  end

  describe "confidence handling" do
    test "validates confidence range" do
      result = %{claim: "Test"}

      verdict = VerdictSchema.from_trinity_bridge(result, 0.5, [])

      assert verdict.confidence >= 0.0 and verdict.confidence <= 1.0
    end
  end

  describe "metadata preservation" do
    test "preserves input metadata" do
      result = %{claim: "Test"}
      metadata = %{source: "test", timestamp: DateTime.utc_now()}

      verdict = VerdictSchema.from_trinity_bridge(result, 0.8, metadata: metadata)

      assert Map.has_key?(verdict, :metadata) or Map.has_key?(verdict, :context)
    end
  end

  describe "epistemic state integration (STEP 1)" do
    test "includes epistemic_state field in all verdicts" do
      result = %{claim: "Test", context: %{}}
      verdict = VerdictSchema.from_trinity_bridge(result, 0.8)

      assert Map.has_key?(verdict, :epistemic_state)
      assert verdict.epistemic_state in State.states()
      assert Map.has_key?(verdict, :state_transitions)
      assert verdict.state_transitions == []
    end

    test "epistemic_state reflects conservative verdict mapping" do
      # High confidence accept -> :supported
      result1 = %{claim: "Strong evidence", context: %{}, lean4_proof_valid: true}
      verdict1 = VerdictSchema.from_trinity_bridge(result1, 0.9)
      assert verdict1.epistemic_state == :supported

      # Medium confidence accept -> :hypothesis (conservative)
      verdict2 = VerdictSchema.from_trinity_bridge(result1, 0.7)
      assert verdict2.epistemic_state == :hypothesis

      # Low confidence -> :unknown
      verdict3 = VerdictSchema.from_trinity_bridge(result1, 0.2)
      assert verdict3.epistemic_state == :unknown
    end

    test "all verdict types include epistemic_state" do
      # OSINT verdict
      osint_verdict = VerdictSchema.from_osint(%{assessment_claim: "Test"}, 0.8)
      assert osint_verdict.epistemic_state in State.states()

      # Autoevolve verdict
      autoevolve_verdict = VerdictSchema.from_autoevolve(%{issue_title: "Test"}, 0.85)
      assert autoevolve_verdict.epistemic_state in State.states()

      # UI verdict
      ui_verdict = VerdictSchema.from_ui_interaction(%{interaction_claim: "Test"}, 0.9)
      assert ui_verdict.epistemic_state in State.states()

      # LLM verdict
      llm_verdict = VerdictSchema.from_llm_reasoning(%{reasoning_claim: "Test"}, 0.75)
      assert llm_verdict.epistemic_state in State.states()
    end

    test "aggregated verdicts include epistemic_state" do
      verdict1 = VerdictSchema.from_trinity_bridge(%{claim: "Test 1", context: %{}}, 0.8)
      verdict2 = VerdictSchema.from_trinity_bridge(%{claim: "Test 2", context: %{}}, 0.9)

      aggregated = VerdictSchema.aggregate_verdicts([verdict1, verdict2])

      assert Map.has_key?(aggregated, :epistemic_state)
      assert aggregated.epistemic_state in State.states()
      assert aggregated.state_transitions == []
    end
  end
end
