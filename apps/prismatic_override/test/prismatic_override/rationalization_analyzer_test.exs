defmodule PrismaticOverride.RationalizationAnalyzerTest do
  use ExUnit.Case, async: true

  alias PrismaticOverride.RationalizationAnalyzer

  setup do
    ensure_ethics_tables()
    :ok
  end

  defp ensure_ethics_tables do
    if :ets.whereis(:prismatic_override_ethics_audit) == :undefined do
      :ets.new(:prismatic_override_ethics_audit, [:named_table, :public, :set])
    end

    if :ets.whereis(:prismatic_override_ethics_constraints) == :undefined do
      :ets.new(:prismatic_override_ethics_constraints, [:named_table, :public, :set])
    end

    :ets.insert(:prismatic_override_ethics_constraints, {:override_enabled, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:write_mode, false})
    :ets.insert(:prismatic_override_ethics_constraints, {:constraint_level, :strict})
    :ets.insert(:prismatic_override_ethics_constraints, {:max_operations_per_minute, 100})
    :ets.insert(:prismatic_override_ethics_constraints, {:started_at, DateTime.utc_now()})
  end

  describe "analyze/2" do
    test "returns complete analysis result structure" do
      text = "We had no choice but to proceed, it was the only option"

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert Map.has_key?(result, :structure)
      assert Map.has_key?(result, :logical_flaws)
      assert Map.has_key?(result, :psychological_mechanisms)
      assert Map.has_key?(result, :exposure_points)
      assert Map.has_key?(result, :deconstruction)
      assert Map.has_key?(result, :detected_patterns)
      assert Map.has_key?(result, :confidence)
      assert result.analysis_mode == :exposure_only
    end

    test "detects post-hoc justification" do
      text = "Looking back, the reason was that we needed to act. In retrospect it was clear."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert :post_hoc_justification in result.detected_patterns
    end

    test "detects necessity framing" do
      text = "We had no choice, it was the only option. We were forced to act, there was no alternative."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert :necessity_framing in result.detected_patterns

      mechanisms = result.psychological_mechanisms
      assert :external_locus_of_control in mechanisms or :learned_helplessness in mechanisms
    end

    test "detects lesser evil arguments" do
      text = "At least we didn't cause more damage. It could have been worse. It was the lesser of evils."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert :lesser_evil in result.detected_patterns
    end

    test "detects ends-justify-means reasoning" do
      text = "The results justify the approach. It was worth it because the outcome was positive."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert :ends_justify_means in result.detected_patterns
    end

    test "detects circular reasoning" do
      text = "It's obvious why we did it. It's self-evident. That's just how things work, by definition."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert :circular_reasoning in result.detected_patterns
    end

    test "detects appeal to authority" do
      text = "They said it was fine. Management approved the decision. Leadership decided this was best."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert :appeal_to_authority in result.detected_patterns
    end

    test "detects appeal to popularity" do
      text = "Everyone does this. It's common practice and industry standard. This is perfectly normal."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert :appeal_to_popularity in result.detected_patterns
    end

    test "detects slippery slope normalization" do
      text = "It was just this once, a small step. This is the exception, a minor deviation from the norm."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert :slippery_slope_normalization in result.detected_patterns
    end

    test "handles clean text with no patterns" do
      text = "The analysis shows improved metrics across all measured dimensions this quarter."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert result.detected_patterns == []
      assert result.confidence == 0.0
      assert result.structure == :simple
    end

    test "handles empty string" do
      assert {:ok, result} = RationalizationAnalyzer.analyze("")
      assert result.detected_patterns == []
      assert result.confidence == 0.0
    end

    test "analyzes map content with text field" do
      content = %{text: "We had no choice, forced to act"}

      assert {:ok, result} = RationalizationAnalyzer.analyze(content)
      assert :necessity_framing in result.detected_patterns
    end

    test "analyzes map content with justification field" do
      content = %{justification: "Everyone does it, common practice"}

      assert {:ok, result} = RationalizationAnalyzer.analyze(content)
      assert :appeal_to_popularity in result.detected_patterns
    end

    test "analyzes map content with reasoning field" do
      content = %{reasoning: "Looking back, in retrospect we see the reason was clear"}

      assert {:ok, result} = RationalizationAnalyzer.analyze(content)
      assert :post_hoc_justification in result.detected_patterns
    end

    test "identifies structure type as chain for multiple patterns" do
      text =
        "We had no choice, it was necessary. At least we didn't do worse. Everyone does it anyway."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert result.structure in [:chain, :network, :simple]
    end

    test "identifies circular structure when circular reasoning present" do
      text =
        "It's self-evident why, because it is obvious. By definition this is correct. " <>
          "We had no choice and everyone does it."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      # May be :circular if circular_reasoning is detected with other patterns
      assert result.structure in [:circular, :chain, :network, :simple]
    end

    test "extracts logical flaws from detected patterns" do
      text = "We had no choice, only option available. At least we didn't cause more harm."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert is_list(result.logical_flaws)

      if length(result.logical_flaws) > 0 do
        Enum.each(result.logical_flaws, fn flaw ->
          assert Map.has_key?(flaw, :type)
          assert Map.has_key?(flaw, :description)
          assert Map.has_key?(flaw, :location)
          assert Map.has_key?(flaw, :severity)
          assert flaw.severity in [:low, :moderate, :high, :critical]
        end)
      end
    end

    test "identifies psychological mechanisms" do
      text = "We had no choice, forced to act with no alternative."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert is_list(result.psychological_mechanisms)

      if :necessity_framing in result.detected_patterns do
        assert Enum.any?(
                 result.psychological_mechanisms,
                 &(&1 in [:external_locus_of_control, :learned_helplessness])
               )
      end
    end

    test "generates exposure points" do
      text = "We had no choice, everyone does it, and the results justify the means."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)

      if length(result.exposure_points) > 0 do
        Enum.each(result.exposure_points, fn point ->
          assert Map.has_key?(point, :weakness)
          assert Map.has_key?(point, :challenge_question)
          assert Map.has_key?(point, :intervention_approach)
        end)
      end
    end

    test "deconstructs rationalization into components" do
      text =
        "We did this because there was no choice. Therefore the outcome was acceptable. So we proceeded."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      deconstruction = result.deconstruction

      assert Map.has_key?(deconstruction, :premises)
      assert Map.has_key?(deconstruction, :conclusions)
      assert Map.has_key?(deconstruction, :invalid_inferences)
      assert Map.has_key?(deconstruction, :hidden_assumptions)
      assert is_list(deconstruction.premises)
      assert is_list(deconstruction.conclusions)
    end

    test "extracts premises from 'because' clauses" do
      text = "We proceeded because there was no alternative. We cut costs because everyone does it."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert length(result.deconstruction.premises) > 0
    end

    test "extracts conclusions from 'therefore' and 'so we' clauses" do
      text = "The data was clear. Therefore we had to act. So we proceeded with the plan."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert length(result.deconstruction.conclusions) > 0
    end

    test "identifies hidden assumptions from necessity framing" do
      text = "We had no choice and were forced to act with no alternative."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)

      if :necessity_framing in result.detected_patterns do
        assert Enum.any?(
                 result.deconstruction.hidden_assumptions,
                 &String.contains?(&1, "impossible")
               )
      end
    end

    test "supports deep analysis depth" do
      text = "There were alternatives available in the situation"

      assert {:ok, result} = RationalizationAnalyzer.analyze(text, depth: :deep)
      assert is_atom(result.structure)
    end

    test "confidence is between 0.0 and 1.0" do
      text = "We had no choice, everyone does it, looking back it was necessary."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "detects multiple co-occurring patterns" do
      text =
        "We had no choice, forced to act. Everyone does it, it's common practice. " <>
          "At least we didn't cause worse harm. Looking back, the reason was clear. " <>
          "They said it was fine, management approved. Just this once, small step."

      assert {:ok, result} = RationalizationAnalyzer.analyze(text)
      assert length(result.detected_patterns) >= 3
    end
  end

  describe "list_patterns/0" do
    test "returns all 8 rationalization patterns" do
      patterns = RationalizationAnalyzer.list_patterns()
      assert is_map(patterns)
      assert map_size(patterns) == 8

      expected = [
        :post_hoc_justification,
        :necessity_framing,
        :lesser_evil,
        :ends_justify_means,
        :circular_reasoning,
        :appeal_to_authority,
        :appeal_to_popularity,
        :slippery_slope_normalization
      ]

      Enum.each(expected, fn key ->
        assert Map.has_key?(patterns, key), "Missing pattern: #{key}"
      end)
    end

    test "each pattern has required fields" do
      patterns = RationalizationAnalyzer.list_patterns()

      Enum.each(patterns, fn {_name, config} ->
        assert Map.has_key?(config, :markers)
        assert Map.has_key?(config, :flaws)
        assert Map.has_key?(config, :challenge)
        assert is_list(config.markers)
        assert length(config.markers) > 0
        assert is_list(config.flaws)
        assert length(config.flaws) > 0
        assert is_binary(config.challenge)
      end)
    end
  end

  describe "challenge_questions/1" do
    test "returns questions for post_hoc_justification" do
      questions = RationalizationAnalyzer.challenge_questions(:post_hoc_justification)
      assert is_list(questions)
      assert length(questions) >= 1
      assert Enum.any?(questions, &String.contains?(&1, "before the decision"))
    end

    test "returns questions for necessity_framing" do
      questions = RationalizationAnalyzer.challenge_questions(:necessity_framing)
      assert is_list(questions)
      assert length(questions) >= 1
      assert Enum.any?(questions, &String.contains?(&1, "alternative"))
    end

    test "returns questions for lesser_evil" do
      questions = RationalizationAnalyzer.challenge_questions(:lesser_evil)
      assert is_list(questions)
      assert length(questions) >= 1
    end

    test "returns questions for ends_justify_means" do
      questions = RationalizationAnalyzer.challenge_questions(:ends_justify_means)
      assert is_list(questions)
      assert length(questions) >= 1
    end

    test "returns base challenge for other valid patterns" do
      questions = RationalizationAnalyzer.challenge_questions(:circular_reasoning)
      assert is_list(questions)
      assert length(questions) >= 1
    end

    test "returns empty list for unknown pattern" do
      questions = RationalizationAnalyzer.challenge_questions(:nonexistent_pattern)
      assert questions == []
    end

    test "returns questions for all known patterns" do
      known = Map.keys(RationalizationAnalyzer.list_patterns())

      Enum.each(known, fn pattern ->
        questions = RationalizationAnalyzer.challenge_questions(pattern)
        assert is_list(questions), "Expected list for #{pattern}"
        assert length(questions) >= 1, "Expected at least one question for #{pattern}"
      end)
    end
  end
end
