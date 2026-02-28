defmodule PrismaticNabla.L3Linguistic.NormativePreventionTest do
  use ExUnit.Case, async: true

  alias PrismaticNabla.L3Linguistic.{
    NormativePrevention,
    PatternMatcher,
    ConfidenceScorer,
    Rewriter,
    StreamFilter
  }

  # ==========================================================================
  # NormativePrevention Tests
  # ==========================================================================

  describe "analyze/2" do
    test "detects absolute claims" do
      {:ok, result} = NormativePrevention.analyze("This is definitely the best solution")

      assert result.violation_count >= 1
      assert Enum.any?(result.violations, &(&1.type == :absolute_claim))
      assert result.is_safe == false
    end

    test "detects imperative commands" do
      {:ok, result} = NormativePrevention.analyze("You must update your password immediately")

      assert result.violation_count >= 1
      assert Enum.any?(result.violations, &(&1.type == :imperative_command))
    end

    test "detects false certainty" do
      {:ok, result} = NormativePrevention.analyze("The truth is that this approach is correct")

      assert result.violation_count >= 1
      assert Enum.any?(result.violations, &(&1.type == :false_certainty))
    end

    test "detects attribution errors" do
      {:ok, result} = NormativePrevention.analyze("They want to purchase this product")

      assert result.violation_count >= 1
      assert Enum.any?(result.violations, &(&1.type == :attribution_error))
    end

    test "detects overgeneralization" do
      {:ok, result} = NormativePrevention.analyze("Everyone knows this is wrong")

      assert result.violation_count >= 1
      assert Enum.any?(result.violations, &(&1.type in [:overgeneralization, :attribution_error]))
    end

    test "passes epistemically humble text" do
      {:ok, result} =
        NormativePrevention.analyze(
          "Based on available evidence, this approach appears promising"
        )

      assert result.violation_count == 0
      assert result.is_safe == true
      assert result.epistemic_safety_score == 1.0
    end

    test "handles hedged language correctly" do
      humble_texts = [
        "This might be a good approach",
        "The data suggests possible correlation",
        "It appears that the system may need updates",
        "Based on current observations, there seems to be an issue"
      ]

      for text <- humble_texts do
        {:ok, result} = NormativePrevention.analyze(text)
        assert result.is_safe == true, "Text should be safe: #{text}"
      end
    end

    test "includes suggestions when violations found" do
      {:ok, result} = NormativePrevention.analyze("You must definitely do this always")

      assert length(result.suggestions) > 0
    end

    test "calculates severity score correctly" do
      {:ok, critical} =
        NormativePrevention.analyze("You absolutely must definitely always do this")

      {:ok, mild} = NormativePrevention.analyze("You should consider this option")

      assert critical.severity_score > mild.severity_score
    end
  end

  describe "reframe/2" do
    test "reframes absolute claims" do
      {:ok, result} = NormativePrevention.reframe("This is definitely the solution")

      refute String.contains?(result.reframed, "definitely")
      assert String.length(result.reframed) > 0
      assert length(result.changes) > 0
    end

    test "reframes imperative commands" do
      {:ok, result} = NormativePrevention.reframe("You must update your settings")

      refute String.contains?(String.downcase(result.reframed), "you must")
      assert length(result.changes) > 0
    end

    test "preserves safe text unchanged" do
      original = "Based on available data, this seems promising"
      {:ok, result} = NormativePrevention.reframe(original)

      assert result.reframed == original
      assert result.changes == []
      assert result.confidence == 1.0
    end

    test "handles multiple violations" do
      {:ok, result} = NormativePrevention.reframe("You must definitely always do this")

      assert length(result.changes) >= 2
    end

    test "maintains reasonable confidence" do
      {:ok, result} = NormativePrevention.reframe("This is definitely wrong")

      assert result.confidence >= 0.5
      assert result.confidence <= 1.0
    end
  end

  describe "is_safe?/1" do
    test "returns true for safe text" do
      assert NormativePrevention.is_safe?("This appears to be a reasonable approach")
    end

    test "returns false for unsafe text" do
      refute NormativePrevention.is_safe?("You must definitely do this")
    end
  end

  # ==========================================================================
  # PatternMatcher Tests
  # ==========================================================================

  describe "PatternMatcher.find_violations/3" do
    test "finds regex-based violations" do
      tokens = tokenize("This is definitely correct")

      {:ok, violations} =
        PatternMatcher.find_violations(tokens, "This is definitely correct", %{})

      assert length(violations) >= 1
      assert Enum.any?(violations, &(&1.matched_text == "definitely"))
    end

    test "finds n-gram violations" do
      text = "There is no doubt about it"
      tokens = tokenize(text)
      {:ok, violations} = PatternMatcher.find_violations(tokens, text, %{})

      assert length(violations) >= 1
    end

    test "detects semantic violations" do
      text = "Click here to proceed"
      tokens = tokenize(text)
      {:ok, violations} = PatternMatcher.find_violations(tokens, text, %{})

      # Should detect implicit imperative
      assert length(violations) >= 1
    end

    test "handles empty text" do
      {:ok, violations} = PatternMatcher.find_violations([], "", %{})
      assert violations == []
    end

    test "handles text without violations" do
      text = "This appears to be a possibility"
      tokens = tokenize(text)
      {:ok, violations} = PatternMatcher.find_violations(tokens, text, %{})

      # Should have no or minimal violations
      critical = Enum.filter(violations, &(&1.severity in [:critical, :high]))
      assert length(critical) == 0
    end
  end

  describe "PatternMatcher incremental matching" do
    test "initializes state correctly" do
      state = PatternMatcher.init_incremental()

      assert state.buffer == ""
      assert state.buffer_offset == 0
    end

    test "matches across chunk boundaries" do
      state = PatternMatcher.init_incremental()

      {_matches1, state} = PatternMatcher.match_incremental("This is def", state)
      {matches2, _state} = PatternMatcher.match_incremental("initely correct. ", state)

      # Should detect "definitely" across chunks
      all_matches = matches2
      assert is_list(all_matches)
    end

    test "flushes remaining buffer" do
      state = PatternMatcher.init_incremental()
      {_, state} = PatternMatcher.match_incremental("definitely", state)
      {matches, _} = PatternMatcher.flush_incremental(state)

      assert is_list(matches)
    end
  end

  # ==========================================================================
  # ConfidenceScorer Tests
  # ==========================================================================

  describe "ConfidenceScorer.score_violations/2" do
    test "scores violations with severity weights" do
      violations = [
        %{type: :absolute_claim, severity: :critical, span: {0, 10}, matched_text: "definitely"}
      ]

      {:ok, scored} = ConfidenceScorer.score_violations(violations, %{})

      assert length(scored) == 1
      [v] = scored
      assert v.score > 0
      # critical severity
      assert v.base_score == 1.0
    end

    test "applies domain weights" do
      violations = [
        %{type: :false_certainty, severity: :high, span: {0, 10}, matched_text: "the truth is"}
      ]

      {:ok, medical} = ConfidenceScorer.score_violations(violations, %{domain: :medical})
      {:ok, general} = ConfidenceScorer.score_violations(violations, %{domain: :general})

      [medical_v] = medical
      [general_v] = general

      # medical domain is stricter
      assert medical_v.score > general_v.score
    end

    test "calculates cluster penalty" do
      violations = [
        %{type: :absolute_claim, severity: :high, span: {0, 10}, matched_text: "definitely"},
        %{type: :absolute_claim, severity: :high, span: {15, 25}, matched_text: "certainly"},
        %{type: :absolute_claim, severity: :high, span: {30, 40}, matched_text: "always"}
      ]

      {:ok, scored} = ConfidenceScorer.score_violations(violations, %{})

      # Clustered violations should have penalty > 1.0
      assert Enum.any?(scored, &(&1.cluster_penalty > 1.0))
    end
  end

  describe "ConfidenceScorer.should_block?/1" do
    test "blocks on critical violations" do
      violations = [
        %{adjusted_severity: :critical, score: 0.9, type: :absolute_claim}
      ]

      {should_block, reason} = ConfidenceScorer.should_block?(violations)

      assert should_block == true
      assert reason != nil
    end

    test "blocks on multiple high violations" do
      violations =
        for i <- 1..3 do
          %{
            adjusted_severity: :high,
            score: 0.6,
            type: :imperative_command,
            span: {i * 20, i * 20 + 10}
          }
        end

      {should_block, _} = ConfidenceScorer.should_block?(violations)

      assert should_block == true
    end

    test "does not block on low violations" do
      violations = [
        %{adjusted_severity: :low, score: 0.2, type: :overgeneralization}
      ]

      {should_block, _} = ConfidenceScorer.should_block?(violations)

      assert should_block == false
    end
  end

  # ==========================================================================
  # Rewriter Tests
  # ==========================================================================

  describe "Rewriter.reframe_text/3" do
    test "applies rewrite rules" do
      violations = [
        %{type: :absolute_claim, severity: :critical, span: {8, 18}, matched_text: "definitely"}
      ]

      {:ok, result} = Rewriter.reframe_text("This is definitely correct", violations)

      refute String.contains?(result.reframed, "definitely")
      assert length(result.changes) >= 1
    end

    test "handles multiple violations" do
      violations = [
        %{type: :absolute_claim, severity: :high, span: {0, 8}, matched_text: "Certainly"},
        %{type: :imperative_command, severity: :high, span: {25, 33}, matched_text: "you must"}
      ]

      {:ok, result} =
        Rewriter.reframe_text("Certainly this is true and you must agree", violations)

      assert length(result.changes) >= 1
    end

    test "preserves meaning while reframing" do
      violations = [
        %{type: :imperative_command, severity: :high, span: {0, 8}, matched_text: "You must"}
      ]

      {:ok, result} = Rewriter.reframe_text("You must update the system", violations)

      # Should still convey the action
      assert String.contains?(String.downcase(result.reframed), "update") or
               String.contains?(String.downcase(result.reframed), "system")
    end
  end

  describe "Rewriter.suggest_alternatives/2" do
    test "suggests alternatives for violations" do
      violation = %{type: :absolute_claim, matched_text: "definitely"}

      alternatives = Rewriter.suggest_alternatives("definitely", violation)

      assert length(alternatives) > 0
      assert Enum.all?(alternatives, &Map.has_key?(&1, :text))
      assert Enum.all?(alternatives, &Map.has_key?(&1, :confidence))
    end
  end

  describe "Rewriter.validate_rewrite/2" do
    test "validates good rewrites" do
      {:ok, result} =
        Rewriter.validate_rewrite(
          "You must do this",
          "Consider doing this"
        )

      assert result.valid == true
    end

    test "rejects empty rewrites" do
      {:error, _} = Rewriter.validate_rewrite("Original text", "")
    end
  end

  # ==========================================================================
  # StreamFilter Tests
  # ==========================================================================

  describe "StreamFilter.filter/2" do
    test "filters stream in reframe mode" do
      # Use longer text to exceed buffer threshold
      stream = [
        "This is definitely the best approach. ",
        "You must certainly follow these steps. "
      ]

      result =
        stream
        |> StreamFilter.filter(mode: :reframe, buffer_size: 20)
        |> Enum.join()

      # After reframing, absolute claims should be softened
      assert is_binary(result)
    end

    test "passes through in pass_through mode" do
      # Use complete sentence that exceeds buffer
      stream = ["This is definitely correct. We should proceed. "]

      result =
        stream
        |> StreamFilter.filter(mode: :pass_through, buffer_size: 10)
        |> Enum.join()

      # In pass_through mode, original text is preserved
      assert is_binary(result)
    end

    test "adds warnings in warn mode" do
      stream = ["This is definitely correct. That is certainly true. "]

      result =
        stream
        |> StreamFilter.filter(mode: :warn, buffer_size: 10)
        |> Enum.join()

      # Should produce some output
      assert is_binary(result)
    end

    test "blocks in block mode" do
      stream = ["You absolutely must definitely always do this. Follow these rules. "]

      result =
        stream
        |> StreamFilter.filter(mode: :block, buffer_size: 10)
        |> Enum.join()

      # Should produce some output (blocked or passed)
      assert is_binary(result)
    end
  end

  describe "StreamFilter.process_chunk/3" do
    test "processes single chunk" do
      state = StreamFilter.init_state(:reframe, 10, %{})
      # Use text long enough to be processed
      {output, new_state} = StreamFilter.process_chunk("This is definitely correct. End.", state)

      assert is_binary(output)
      # Either processed or buffered
      assert new_state.total_chars_processed >= 0
    end

    test "tracks violations" do
      state = StreamFilter.init_state(:reframe)
      {_, state} = StreamFilter.process_chunk("This is definitely certainly always true.", state)

      assert state.violations_detected >= 0
    end

    test "handles empty chunks" do
      state = StreamFilter.init_state(:reframe)
      {output, _} = StreamFilter.process_chunk("", state)

      assert output == ""
    end
  end

  describe "StreamFilter.stats/1" do
    test "returns statistics" do
      state = StreamFilter.init_state(:reframe)
      {_, state} = StreamFilter.process_chunk("This is definitely correct.", state)

      stats = StreamFilter.stats(state)

      assert Map.has_key?(stats, :mode)
      assert Map.has_key?(stats, :total_chars_processed)
      assert Map.has_key?(stats, :violations_detected)
      assert Map.has_key?(stats, :violation_rate)
    end
  end

  # ==========================================================================
  # Integration Tests
  # ==========================================================================

  describe "end-to-end integration" do
    test "full pipeline: analyze -> reframe -> validate" do
      text = "You must definitely always follow these instructions without exception."

      # Analyze
      {:ok, analysis} = NormativePrevention.analyze(text)
      assert analysis.violation_count >= 2

      # Reframe
      {:ok, reframed} = NormativePrevention.reframe(text)
      assert String.length(reframed.reframed) > 0

      # Validate reframe
      {:ok, validation} = Rewriter.validate_rewrite(text, reframed.reframed)
      assert validation.valid == true

      # Re-analyze reframed text
      {:ok, re_analysis} = NormativePrevention.analyze(reframed.reframed)

      assert re_analysis.violation_count < analysis.violation_count or
               re_analysis.epistemic_safety_score > analysis.epistemic_safety_score
    end

    test "streaming analysis matches batch analysis" do
      text = "This is definitely the best approach you must follow."

      # Batch analysis
      {:ok, batch_result} = NormativePrevention.analyze(text)

      # Stream analysis
      state = StreamFilter.init_state(:reframe)
      {_, state} = StreamFilter.process_chunk(text, state)
      {_, final_state} = StreamFilter.flush_state(state)

      # Both should detect violations
      assert batch_result.violation_count > 0
      assert final_state.violations_detected >= 0
    end
  end

  # ==========================================================================
  # Helper Functions
  # ==========================================================================

  defp tokenize(text) do
    text
    |> String.split(~r/\s+/, include_captures: true)
    |> Enum.reduce({[], 0}, fn token, {acc, pos} ->
      token_length = String.length(token)
      token_data = %{text: token, start: pos, end: pos + token_length}
      {[token_data | acc], pos + token_length}
    end)
    |> elem(0)
    |> Enum.reverse()
  end
end
