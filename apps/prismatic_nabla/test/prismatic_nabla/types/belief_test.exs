defmodule PrismaticNabla.Types.BeliefTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.Types.Belief module.

  Tests all public functions including:
  - Belief.from_signals/3 - Create belief from signals
  - Belief.meta_belief/3 - Create meta-belief (belief about belief)
  - Belief.add_contradiction/2 - Add contradicting signal
  - Belief.consistent?/1 - Check belief consistency
  - Belief.effective_confidence/1 - Calculate effective confidence
  - Belief.multi_modal?/1 - Check multi-modal support
  - Belief.modal_convergence/1 - Calculate modal convergence score
  """

  use ExUnit.Case, async: true

  alias PrismaticNabla.Types.Belief

  # Helper function to create test signals with id field (required by Belief.from_signals)
  defp build_test_signal(modality, content, confidence) do
    %{
      id: "sig-" <> (:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)),
      modality: modality,
      content: content,
      confidence: confidence,
      source: :test,
      timestamp: DateTime.utc_now(),
      metadata: %{}
    }
  end

  describe "from_signals/3" do
    test "creates belief from single signal" do
      signal = build_test_signal(:textual, "test content", 0.8)

      {:ok, belief} = Belief.from_signals([signal], "I believe X")

      assert %Belief{} = belief
      assert belief.content == "I believe X"
      assert belief.confidence == 0.8
      assert length(belief.supporting_signals) == 1
      assert belief.contradicting_signals == []
      assert belief.level == 1
      assert belief.type == :factual
    end

    test "creates belief from multiple signals with averaged confidence" do
      signals = [
        build_test_signal(:textual, "text", 0.8),
        build_test_signal(:visual, "image", 0.6),
        build_test_signal(:auditory, "sound", 0.7)
      ]

      {:ok, belief} = Belief.from_signals(signals, "Multi-signal belief")

      assert length(belief.supporting_signals) == 3
      # (0.8 + 0.6 + 0.7) / 3 = 0.7
      assert_in_delta belief.confidence, 0.7, 0.001
    end

    test "returns error for empty signals list" do
      assert {:error, :no_signals} = Belief.from_signals([], "Empty belief")
    end

    test "creates belief with custom level" do
      signal = build_test_signal(:textual, "test", 0.75)

      {:ok, belief} = Belief.from_signals([signal], "Level 3 belief", level: 3)

      assert belief.level == 3
    end

    test "creates belief with custom type" do
      signal = build_test_signal(:textual, "test", 0.75)

      {:ok, belief} = Belief.from_signals([signal], "Modal belief", type: :modal)

      assert belief.type == :modal
    end

    test "creates belief with custom metadata" do
      signal = build_test_signal(:textual, "test", 0.75)
      metadata = %{source: "experiment", verified: true}

      {:ok, belief} = Belief.from_signals([signal], "Metadata belief", metadata: metadata)

      assert belief.metadata == metadata
    end

    test "generates unique IDs for beliefs" do
      signal = build_test_signal(:textual, "test", 0.75)

      {:ok, belief1} = Belief.from_signals([signal], "Belief 1")
      {:ok, belief2} = Belief.from_signals([signal], "Belief 2")

      assert belief1.id != belief2.id
      assert String.starts_with?(belief1.id, "bel-")
      assert String.starts_with?(belief2.id, "bel-")
    end

    test "sets timestamp and last_updated to current time" do
      signal = build_test_signal(:textual, "test", 0.75)
      before = DateTime.utc_now()

      {:ok, belief} = Belief.from_signals([signal], "Timed belief")

      after_time = DateTime.utc_now()

      assert DateTime.compare(belief.timestamp, before) in [:gt, :eq]
      assert DateTime.compare(belief.timestamp, after_time) in [:lt, :eq]
      assert belief.timestamp == belief.last_updated
    end

    test "creates belief with normative type" do
      signal = build_test_signal(:textual, "should do X", 0.8)

      {:ok, belief} = Belief.from_signals([signal], "Normative statement", type: :normative)

      assert belief.type == :normative
    end

    test "creates belief with hypothetical type" do
      signal = build_test_signal(:structured, %{hypothesis: "if A then B"}, 0.6)

      {:ok, belief} = Belief.from_signals([signal], "Hypothetical", type: :hypothetical)

      assert belief.type == :hypothetical
    end

    test "creates belief with meta type" do
      signal = build_test_signal(:textual, "belief about belief", 0.7)

      {:ok, belief} = Belief.from_signals([signal], "Meta", type: :meta)

      assert belief.type == :meta
    end

    test "calculates confidence correctly for high-confidence signals" do
      signals = [
        build_test_signal(:textual, "test1", 0.95),
        build_test_signal(:visual, "test2", 0.90)
      ]

      {:ok, belief} = Belief.from_signals(signals, "High confidence")

      # (0.95 + 0.90) / 2 = 0.925
      assert_in_delta belief.confidence, 0.925, 0.001
    end

    test "calculates confidence correctly for low-confidence signals" do
      signals = [
        build_test_signal(:textual, "test1", 0.1),
        build_test_signal(:visual, "test2", 0.2)
      ]

      {:ok, belief} = Belief.from_signals(signals, "Low confidence")

      # (0.1 + 0.2) / 2 = 0.15
      assert_in_delta belief.confidence, 0.15, 0.001
    end
  end

  describe "meta_belief/3" do
    test "creates meta-belief about another belief" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, base_belief} = Belief.from_signals([signal], "Base belief")

      {:ok, meta} = Belief.meta_belief(base_belief, "I think the base belief is true")

      assert %Belief{} = meta
      assert meta.type == :meta
      assert meta.content.about == base_belief.id
      assert meta.content.proposition == "I think the base belief is true"
    end

    test "meta-belief level is one higher than base belief" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, base_belief} = Belief.from_signals([signal], "Base", level: 2)

      {:ok, meta} = Belief.meta_belief(base_belief, "Meta content")

      assert meta.level == 3
    end

    test "meta-belief confidence is 90% of base belief" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, base_belief} = Belief.from_signals([signal], "Base")

      {:ok, meta} = Belief.meta_belief(base_belief, "Meta content")

      # 0.8 * 0.9 = 0.72
      assert_in_delta meta.confidence, 0.72, 0.001
    end

    test "meta-belief inherits supporting signals" do
      signals = [
        build_test_signal(:textual, "test1", 0.8),
        build_test_signal(:visual, "test2", 0.7)
      ]

      {:ok, base_belief} = Belief.from_signals(signals, "Base")
      {:ok, meta} = Belief.meta_belief(base_belief, "Meta")

      assert length(meta.supporting_signals) == length(base_belief.supporting_signals)
    end

    test "meta-belief derived_from contains base belief ID" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, base_belief} = Belief.from_signals([signal], "Base")

      {:ok, meta} = Belief.meta_belief(base_belief, "Meta")

      assert base_belief.id in meta.derived_from
    end

    test "meta-belief has empty contradicting signals initially" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, base_belief} = Belief.from_signals([signal], "Base")

      {:ok, meta} = Belief.meta_belief(base_belief, "Meta")

      assert meta.contradicting_signals == []
    end

    test "meta-belief can have custom metadata" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, base_belief} = Belief.from_signals([signal], "Base")
      metadata = %{reason: "reflection", depth: 2}

      {:ok, meta} = Belief.meta_belief(base_belief, "Meta", metadata: metadata)

      assert meta.metadata == metadata
    end

    test "nested meta-beliefs increase level progressively" do
      signal = build_test_signal(:textual, "base", 0.9)
      {:ok, level1} = Belief.from_signals([signal], "Level 1", level: 1)
      {:ok, level2} = Belief.meta_belief(level1, "Level 2")
      {:ok, level3} = Belief.meta_belief(level2, "Level 3")

      assert level2.level == 2
      assert level3.level == 3
    end

    test "nested meta-beliefs compound confidence decay" do
      signal = build_test_signal(:textual, "base", 1.0)
      {:ok, level1} = Belief.from_signals([signal], "Level 1")
      {:ok, level2} = Belief.meta_belief(level1, "Level 2")
      {:ok, level3} = Belief.meta_belief(level2, "Level 3")

      # 1.0 * 0.9 = 0.9
      assert_in_delta level2.confidence, 0.9, 0.001
      # 0.9 * 0.9 = 0.81
      assert_in_delta level3.confidence, 0.81, 0.001
    end
  end

  describe "add_contradiction/2" do
    test "adds contradicting signal to belief" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Base")

      contradiction = build_test_signal(:textual, "contradiction", 0.6)
      updated_belief = Belief.add_contradiction(belief, contradiction)

      assert length(updated_belief.contradicting_signals) == 1
      assert hd(updated_belief.contradicting_signals) == contradiction
    end

    test "reduces confidence when contradiction is added" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Base")

      contradiction = build_test_signal(:textual, "contradiction", 0.6)
      updated_belief = Belief.add_contradiction(belief, contradiction)

      # Original confidence: 0.8
      # Contradiction impact: 0.6 * 0.5 = 0.3
      # New confidence: max(0.0, 0.8 - 0.3) = 0.5
      assert updated_belief.confidence < belief.confidence
      assert_in_delta updated_belief.confidence, 0.5, 0.001
    end

    test "multiple contradictions accumulate" do
      signal = build_test_signal(:textual, "base", 0.9)
      {:ok, belief} = Belief.from_signals([signal], "Base")

      c1 = build_test_signal(:textual, "contra1", 0.4)
      c2 = build_test_signal(:visual, "contra2", 0.3)

      updated = belief |> Belief.add_contradiction(c1) |> Belief.add_contradiction(c2)

      assert length(updated.contradicting_signals) == 2
    end

    test "updates last_updated timestamp" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Base")
      original_updated = belief.last_updated

      # Small delay to ensure different timestamp
      Process.sleep(10)

      contradiction = build_test_signal(:textual, "contra", 0.5)
      updated_belief = Belief.add_contradiction(belief, contradiction)

      assert DateTime.compare(updated_belief.last_updated, original_updated) in [:gt]
    end

    test "confidence cannot go below 0" do
      signal = build_test_signal(:textual, "base", 0.3)
      {:ok, belief} = Belief.from_signals([signal], "Weak belief")

      # Strong contradiction
      contradiction = build_test_signal(:textual, "strong contra", 1.0)
      updated_belief = Belief.add_contradiction(belief, contradiction)

      assert updated_belief.confidence >= 0.0
    end

    test "preserves original supporting signals" do
      signals = [
        build_test_signal(:textual, "s1", 0.8),
        build_test_signal(:visual, "s2", 0.7)
      ]

      {:ok, belief} = Belief.from_signals(signals, "Multi-signal")

      contradiction = build_test_signal(:textual, "contra", 0.5)
      updated = Belief.add_contradiction(belief, contradiction)

      assert length(updated.supporting_signals) == 2
    end
  end

  describe "consistent?/1" do
    test "returns true for belief with no contradictions" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Consistent belief")

      assert Belief.consistent?(belief) == true
    end

    test "returns false for belief with contradictions" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Base")

      contradiction = build_test_signal(:textual, "contra", 0.5)
      inconsistent_belief = Belief.add_contradiction(belief, contradiction)

      assert Belief.consistent?(inconsistent_belief) == false
    end

    test "returns false for belief with multiple contradictions" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Base")

      c1 = build_test_signal(:textual, "c1", 0.4)
      c2 = build_test_signal(:visual, "c2", 0.3)

      inconsistent = belief |> Belief.add_contradiction(c1) |> Belief.add_contradiction(c2)

      assert Belief.consistent?(inconsistent) == false
    end
  end

  describe "effective_confidence/1" do
    test "returns full confidence for belief without contradictions" do
      signals = [
        build_test_signal(:textual, "s1", 0.8),
        build_test_signal(:visual, "s2", 0.6)
      ]

      {:ok, belief} = Belief.from_signals(signals, "Strong belief")
      effective = Belief.effective_confidence(belief)

      # Support weight: 0.8 + 0.6 = 1.4
      # Contradiction weight: 0
      # Effective: 1.4 / 1.4 = 1.0
      assert effective == 1.0
    end

    test "reduces effective confidence with contradictions" do
      signal = build_test_signal(:textual, "base", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Base")

      contradiction = build_test_signal(:textual, "contra", 0.4)
      belief_with_contra = Belief.add_contradiction(belief, contradiction)

      effective = Belief.effective_confidence(belief_with_contra)

      # Support weight: 0.8
      # Contradiction weight: 0.4
      # Effective: 0.8 / (0.8 + 0.4) = 0.8 / 1.2 = 0.667
      assert_in_delta effective, 0.667, 0.001
    end

    test "returns 0.5 when support and contradiction are equal" do
      signal = build_test_signal(:textual, "base", 0.5)
      {:ok, belief} = Belief.from_signals([signal], "Balanced")

      contradiction = build_test_signal(:textual, "contra", 0.5)
      balanced_belief = Belief.add_contradiction(belief, contradiction)

      effective = Belief.effective_confidence(balanced_belief)

      # 0.5 / (0.5 + 0.5) = 0.5
      assert effective == 0.5
    end

    test "handles multiple supporting signals vs single contradiction" do
      signals = [
        build_test_signal(:textual, "s1", 0.6),
        build_test_signal(:visual, "s2", 0.6),
        build_test_signal(:auditory, "s3", 0.6)
      ]

      {:ok, belief} = Belief.from_signals(signals, "Multi-support")

      contradiction = build_test_signal(:textual, "contra", 0.6)
      belief_with_contra = Belief.add_contradiction(belief, contradiction)

      effective = Belief.effective_confidence(belief_with_contra)

      # Support: 0.6 + 0.6 + 0.6 = 1.8
      # Contradiction: 0.6
      # Effective: 1.8 / 2.4 = 0.75
      assert_in_delta effective, 0.75, 0.001
    end

    test "rounds to 3 decimal places" do
      signal = build_test_signal(:textual, "base", 0.7)
      {:ok, belief} = Belief.from_signals([signal], "Base")

      contradiction = build_test_signal(:textual, "contra", 0.3)
      belief_with_contra = Belief.add_contradiction(belief, contradiction)

      effective = Belief.effective_confidence(belief_with_contra)

      # Check it's rounded properly
      decimal_places =
        effective
        |> Float.to_string()
        |> String.split(".")
        |> List.last()
        |> String.length()

      assert decimal_places <= 3
    end
  end

  describe "multi_modal?/1" do
    test "returns true for belief with multiple modalities" do
      signals = [
        build_test_signal(:textual, "text", 0.8),
        build_test_signal(:visual, "image", 0.7)
      ]

      {:ok, belief} = Belief.from_signals(signals, "Multi-modal")

      assert Belief.multi_modal?(belief) == true
    end

    test "returns false for belief with single modality" do
      signals = [
        build_test_signal(:textual, "text1", 0.8),
        build_test_signal(:textual, "text2", 0.7)
      ]

      {:ok, belief} = Belief.from_signals(signals, "Single modal")

      assert Belief.multi_modal?(belief) == false
    end

    test "returns true for belief with three or more modalities" do
      signals = [
        build_test_signal(:textual, "text", 0.8),
        build_test_signal(:visual, "image", 0.7),
        build_test_signal(:auditory, "sound", 0.6)
      ]

      {:ok, belief} = Belief.from_signals(signals, "Triple modal")

      assert Belief.multi_modal?(belief) == true
    end

    test "returns false for single signal belief" do
      signal = build_test_signal(:textual, "single", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Single signal")

      assert Belief.multi_modal?(belief) == false
    end

    test "counts unique modalities only" do
      signals = [
        build_test_signal(:textual, "t1", 0.8),
        build_test_signal(:textual, "t2", 0.7),
        build_test_signal(:textual, "t3", 0.6),
        build_test_signal(:visual, "v1", 0.5)
      ]

      {:ok, belief} = Belief.from_signals(signals, "Mixed")

      # Only 2 unique modalities: textual, visual
      assert Belief.multi_modal?(belief) == true
    end
  end

  describe "modal_convergence/1" do
    test "returns weight for single modality" do
      signal = build_test_signal(:visual, "image", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Visual only")

      convergence = Belief.modal_convergence(belief)

      # Visual weight is 1.0
      assert convergence == 1.0
    end

    test "returns combined weight for multiple modalities" do
      signals = [
        build_test_signal(:visual, "image", 0.8),
        build_test_signal(:textual, "text", 0.7)
      ]

      {:ok, belief} = Belief.from_signals(signals, "Visual + Text")

      convergence = Belief.modal_convergence(belief)

      # (1.0 + 0.9) / 2 = 0.95
      assert_in_delta convergence, 0.95, 0.001
    end

    test "returns average for all modalities" do
      signals = [
        build_test_signal(:visual, "v", 0.8),
        build_test_signal(:textual, "t", 0.8),
        build_test_signal(:auditory, "a", 0.8),
        build_test_signal(:structured, "s", 0.8),
        build_test_signal(:temporal, "tm", 0.8),
        build_test_signal(:unknown, "u", 0.8)
      ]

      {:ok, belief} = Belief.from_signals(signals, "All modalities")

      convergence = Belief.modal_convergence(belief)

      # All 6 modalities: (1.0 + 0.9 + 0.8 + 0.85 + 0.7 + 0.5) / 6 = 0.7916...
      expected = (1.0 + 0.9 + 0.8 + 0.85 + 0.7 + 0.5) / 6
      assert_in_delta convergence, expected, 0.001
    end

    test "handles duplicate modalities (only unique counted)" do
      signals = [
        build_test_signal(:visual, "v1", 0.8),
        build_test_signal(:visual, "v2", 0.7),
        build_test_signal(:textual, "t1", 0.6)
      ]

      {:ok, belief} = Belief.from_signals(signals, "Duplicates")

      convergence = Belief.modal_convergence(belief)

      # Only unique: visual, textual -> (1.0 + 0.9) / 2 = 0.95
      assert_in_delta convergence, 0.95, 0.001
    end
  end

  describe "belief struct properties" do
    test "belief ID format is bel-<hex>" do
      signal = build_test_signal(:textual, "test", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Test")

      assert String.starts_with?(belief.id, "bel-")
      assert String.length(belief.id) == 20
    end

    test "belief can be pattern matched" do
      signal = build_test_signal(:textual, "test", 0.8)
      {:ok, belief} = Belief.from_signals([signal], "Match test")

      assert %Belief{content: content, confidence: conf} = belief
      assert content == "Match test"
      assert conf == 0.8
    end
  end
end
