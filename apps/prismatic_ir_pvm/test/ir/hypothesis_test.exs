defmodule IR.HypothesisTest do
  @moduledoc """
  Comprehensive tests for IR.Hypothesis - Bayesian aggregation cognitive primitive.

  Test categories:
  - Basic creation from evidence
  - Bayesian aggregation correctness
  - Incremental evidence addition
  - Lifecycle transitions
  - Validation and error handling
  - Edge cases
  """

  use ExUnit.Case, async: true

  alias IR.Evidence
  alias IR.Hypothesis

  @moduletag :hypothesis
  @moduletag :unit

  # === Test Helpers ===

  defp build_evidence(confidence, opts \\ []) do
    %Evidence{
      id: Ecto.UUID.generate(),
      content: Keyword.get(opts, :content, "test evidence"),
      source_type: Keyword.get(opts, :source_type, :observation),
      confidence: confidence,
      quality: Keyword.get(opts, :quality, :medium),
      source_id: Keyword.get(opts, :source_id, "test_source"),
      validation_status: :validated,
      context: %{},
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # === Basic Creation Tests ===

  describe "from_evidence/2 - basic creation" do
    test "creates hypothesis from single evidence" do
      evidence = build_evidence(0.8)

      assert {:ok, hypothesis} =
               Hypothesis.from_evidence(evidence, claim: "Test claim")

      assert hypothesis.claim == "Test claim"
      assert hypothesis.evidence_count == 1
      assert hypothesis.confidence > 0.0
      assert hypothesis.confidence <= 1.0
    end

    test "creates hypothesis from multiple evidence pieces" do
      evidence_list = [
        build_evidence(0.8),
        build_evidence(0.7),
        build_evidence(0.9)
      ]

      assert {:ok, hypothesis} =
               Hypothesis.from_evidence(evidence_list, claim: "Multi-evidence claim")

      assert hypothesis.evidence_count == 3
      assert length(hypothesis.evidence_ids) == 3
    end

    test "returns error for empty evidence list" do
      assert {:error, :no_evidence_provided} =
               Hypothesis.from_evidence([], claim: "Test")
    end

    test "returns error when claim is missing" do
      evidence = build_evidence(0.8)

      assert {:error, :claim_required} =
               Hypothesis.from_evidence(evidence, [])
    end

    test "accepts custom prior probability" do
      evidence = build_evidence(0.8)

      assert {:ok, hypothesis} =
               Hypothesis.from_evidence(evidence, claim: "Test", prior_probability: 0.7)

      assert hypothesis.prior_probability == 0.7
    end
  end

  # === Bayesian Aggregation Tests ===

  describe "Bayesian aggregation correctness" do
    test "confidence stays in [0.0, 1.0] bounds" do
      for confidence <- [0.1, 0.5, 0.9, 0.99] do
        evidence = build_evidence(confidence)
        {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Bound test")

        assert h.confidence >= 0.0
        assert h.confidence <= 1.0
      end
    end

    test "higher confidence evidence increases posterior" do
      low_evidence = build_evidence(0.3)
      high_evidence = build_evidence(0.9)

      {:ok, low_h} = Hypothesis.from_evidence(low_evidence, claim: "Low")
      {:ok, high_h} = Hypothesis.from_evidence(high_evidence, claim: "High")

      assert high_h.confidence > low_h.confidence
    end

    test "naive Bayesian product reduces likelihood with more evidence" do
      # NOTE: With naive Bayesian aggregation, the joint likelihood is the product
      # of individual confidences. More evidence with confidence < 1.0 reduces the
      # joint likelihood. This is mathematically correct.
      single = [build_evidence(0.8)]
      multiple = [build_evidence(0.8), build_evidence(0.8), build_evidence(0.8)]

      {:ok, single_h} = Hypothesis.from_evidence(single, claim: "Single")
      {:ok, multiple_h} = Hypothesis.from_evidence(multiple, claim: "Multiple")

      # Likelihood product decreases: 0.8 vs 0.8^3 = 0.512
      assert multiple_h.likelihood_product < single_h.likelihood_product
    end

    test "stores correct likelihood product" do
      evidence_list = [build_evidence(0.8), build_evidence(0.5)]

      {:ok, h} = Hypothesis.from_evidence(evidence_list, claim: "Product test")

      assert_in_delta h.likelihood_product, 0.4, 0.001
    end
  end

  # === Incremental Evidence Tests ===

  describe "add_evidence/2 - incremental updates" do
    test "adds new evidence and updates confidence" do
      initial = [build_evidence(0.7)]
      {:ok, h} = Hypothesis.from_evidence(initial, claim: "Test")

      new_evidence = build_evidence(0.9)
      assert {:ok, updated} = Hypothesis.add_evidence(h, new_evidence)

      assert updated.evidence_count == 2
      assert length(updated.evidence_ids) == 2
    end

    test "rejects duplicate evidence" do
      evidence = build_evidence(0.8)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Test")

      assert {:error, :evidence_already_included} =
               Hypothesis.add_evidence(h, evidence)
    end

    test "rejects empty evidence list" do
      evidence = build_evidence(0.8)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Test")

      assert {:error, :no_evidence_provided} = Hypothesis.add_evidence(h, [])
    end
  end

  # === Lifecycle Transition Tests ===

  describe "transition_to/3 - lifecycle management" do
    test "transitions tentative -> confirmed" do
      evidence = build_evidence(0.6)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Test")

      # Force tentative state for testing
      h = %{h | status: :tentative}

      assert {:ok, confirmed} = Hypothesis.transition_to(h, :confirmed)
      assert confirmed.status == :confirmed
    end

    test "transitions tentative -> disputed" do
      evidence = build_evidence(0.6)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Test")
      h = %{h | status: :tentative}

      assert {:ok, disputed} = Hypothesis.transition_to(h, :disputed)
      assert disputed.status == :disputed
    end

    test "transitions disputed -> confirmed" do
      evidence = build_evidence(0.6)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Test")
      h = %{h | status: :disputed}

      assert {:ok, confirmed} = Hypothesis.transition_to(h, :confirmed)
      assert confirmed.status == :confirmed
    end

    test "rejects invalid transition from terminal state" do
      evidence = build_evidence(0.95)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Test")
      h = %{h | status: :confirmed}

      assert {:error, :invalid_transition} =
               Hypothesis.transition_to(h, :tentative)
    end

    test "merges validation metadata on transition" do
      evidence = build_evidence(0.6)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Test")
      h = %{h | status: :tentative}

      metadata = %{validator: "test_user", reason: "test"}
      assert {:ok, updated} = Hypothesis.transition_to(h, :confirmed, metadata)

      assert updated.validation_metadata.validator == "test_user"
    end
  end

  # === Terminal State Tests ===

  describe "terminal?/1" do
    test "returns true for confirmed status" do
      evidence = build_evidence(0.95)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Test")

      assert Hypothesis.terminal?(%{h | status: :confirmed}) == true
    end

    test "returns true for rejected status" do
      evidence = build_evidence(0.05)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Test")

      assert Hypothesis.terminal?(%{h | status: :rejected}) == true
    end

    test "returns false for tentative status" do
      evidence = build_evidence(0.5)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Test")

      assert Hypothesis.terminal?(%{h | status: :tentative}) == false
    end

    test "returns false for disputed status" do
      evidence = build_evidence(0.5)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Test")

      assert Hypothesis.terminal?(%{h | status: :disputed}) == false
    end
  end

  # === Validation Tests ===

  describe "changeset validation" do
    test "rejects empty claim" do
      cs = Hypothesis.changeset(%Hypothesis{}, %{claim: "   ", confidence: 0.5})

      refute cs.valid?
      # Either custom whitespace-only message or default "can't be blank" is acceptable
      errors = errors_on(cs).claim
      assert is_list(errors) and length(errors) > 0
    end

    test "rejects confidence > 1.0" do
      cs = Hypothesis.changeset(%Hypothesis{}, %{claim: "test", confidence: 1.5})

      refute cs.valid?
    end

    test "rejects confidence < 0.0" do
      cs = Hypothesis.changeset(%Hypothesis{}, %{claim: "test", confidence: -0.1})

      refute cs.valid?
    end
  end

  # === Edge Cases ===

  describe "edge cases" do
    test "handles single perfect evidence (confidence = 1.0)" do
      evidence = build_evidence(1.0)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Perfect")

      assert h.confidence > 0.0
    end

    test "handles single zero evidence (confidence = 0.0)" do
      evidence = build_evidence(0.0)
      {:ok, h} = Hypothesis.from_evidence(evidence, claim: "Zero")

      assert h.confidence >= 0.0
    end

    test "status automatically set based on confidence" do
      strong_evidence = build_evidence(0.95)
      {:ok, h} = Hypothesis.from_evidence(strong_evidence, claim: "Strong evidence", prior_probability: 0.9)

      assert h.status in [:tentative, :confirmed]
    end
  end

  # === Helpers ===

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
