defmodule Prismatic.Trust.ContradictionEngineTest do
  use ExUnit.Case, async: true

  alias Prismatic.Trust.ContradictionEngine

  # A small shared fixture exercising the two edge cases in the per-entry
  # formatting: an entry whose `text` is `nil` (must render the `entry.text || ""`
  # fallback -> an empty string after the label) and an entry whose `text` is
  # longer than 500 chars (must render the `String.slice(text, 0, 500)`
  # truncation). The middle entry (`src-beta`) has `text: nil`; the last
  # (`src-gamma`) has a 600-char text truncated to 500.
  @long_text String.duplicate("x", 600)
  @sliced_text String.duplicate("x", 500)

  @timeline [
    %{source_id: "src-alpha", timestamp: "2025-01-01T10:00:00Z", text: "First statement text."},
    %{source_id: "src-beta", timestamp: "2025-01-02T11:30:00Z", text: nil},
    %{source_id: "src-gamma", timestamp: "2025-01-03T12:45:00Z", text: @long_text}
  ]

  describe "characterization (pre-migration prompt text)" do
    # These four assertions pin the EXACT byte content of every detection prompt.
    # They must hold identically before the Prompt Library migration (against the
    # inline heredocs) and after it (against the Renderer). The expected strings
    # were authored by hand and confirmed byte-identical to the pre-migration
    # output. `#{""}` renders the empty-text entry's trailing-space line without
    # a literal trailing space in the source; `#{@sliced_text}` renders the
    # 500-char truncation. The double blank line before "Detect contradictions
    # where:" is intentional: it is produced by the timeline block's own trailing
    # newline plus the template's blank line.

    test "build_temporal_detection_prompt/1 renders the exact temporal prompt" do
      expected = """
      Analyze the following timeline for temporal contradictions.

      Timeline entries:
      [1] 2025-01-01T10:00:00Z
      Source: src-alpha
      Text: First statement text.

      [2] 2025-01-02T11:30:00Z
      Source: src-beta
      Text: #{""}

      [3] 2025-01-03T12:45:00Z
      Source: src-gamma
      Text: #{@sliced_text}


      Detect contradictions where:
      - Same person/entity appears in multiple places at same time
      - Events have impossible chronology (effect before cause)
      - Time ranges overlap impossibly

      Return a JSON array of contradictions in this format:
      [
        {
          "id": "temp-contradiction-1",
          "type": "temporal",
          "statement_a": {"source_id": "entry-1", "excerpt": "excerpt from first entry"},
          "statement_b": {"source_id": "entry-2", "excerpt": "excerpt from second entry"},
          "explanation": "Detailed explanation of the temporal impossibility",
          "severity": "high",
          "citations": [{"source_id": "entry-1", "char_range": [0, 100]}]
        }
      ]

      If no contradictions found, return empty array: []
      """

      assert ContradictionEngine.build_temporal_detection_prompt(@timeline) == expected
    end

    test "build_logical_detection_prompt/1 renders the exact logical prompt" do
      expected = """
      Analyze the following statements for logical contradictions.

      Statements:
      [1] Source: src-alpha
      Statement: First statement text.

      [2] Source: src-beta
      Statement: #{""}

      [3] Source: src-gamma
      Statement: #{@sliced_text}


      Detect contradictions where:
      - Mutually exclusive claims (e.g., "I never met her" vs "We talked last week")
      - Direct negations (e.g., "It happened" vs "It never happened")
      - Incompatible facts that cannot both be true

      Return a JSON array of contradictions in this format:
      [
        {
          "id": "logic-contradiction-1",
          "type": "logical",
          "statement_a": {"source_id": "entry-1", "excerpt": "excerpt from first statement"},
          "statement_b": {"source_id": "entry-2", "excerpt": "excerpt from second statement"},
          "explanation": "Detailed explanation of the logical incompatibility",
          "severity": "high",
          "citations": [{"source_id": "entry-1", "char_range": [0, 100]}]
        }
      ]

      If no contradictions found, return empty array: []
      """

      assert ContradictionEngine.build_logical_detection_prompt(@timeline) == expected
    end

    test "build_semantic_detection_prompt/1 renders the exact semantic prompt" do
      expected = """
      Analyze the following statements over time for semantic contradictions.

      Timeline of statements:
      [1] 2025-01-01T10:00:00Z - Source: src-alpha
      Statement: First statement text.

      [2] 2025-01-02T11:30:00Z - Source: src-beta
      Statement: #{""}

      [3] 2025-01-03T12:45:00Z - Source: src-gamma
      Statement: #{@sliced_text}


      Detect contradictions where:
      - Values or commitments change without explanation
      - Preferences shift inconsistently
      - Core beliefs contradict over time
      - Priorities or positions reverse without justification

      Return a JSON array of contradictions in this format:
      [
        {
          "id": "semantic-contradiction-1",
          "type": "semantic",
          "statement_a": {"source_id": "entry-1", "excerpt": "earlier commitment or value"},
          "statement_b": {"source_id": "entry-2", "excerpt": "later contradictory position"},
          "explanation": "Detailed explanation of the value/commitment shift",
          "severity": "medium",
          "citations": [{"source_id": "entry-1", "char_range": [0, 100]}]
        }
      ]

      If no contradictions found, return empty array: []
      """

      assert ContradictionEngine.build_semantic_detection_prompt(@timeline) == expected
    end

    test "build_behavioral_detection_prompt/1 renders the exact behavioral prompt" do
      expected = """
      Analyze the following statements over time for behavioral contradictions.

      Timeline of statements:
      [1] 2025-01-01T10:00:00Z - Source: src-alpha
      Statement: First statement text.

      [2] 2025-01-02T11:30:00Z - Source: src-beta
      Statement: #{""}

      [3] 2025-01-03T12:45:00Z - Source: src-gamma
      Statement: #{@sliced_text}


      Detect contradictions where:
      - Actions contradict stated plans or intentions
      - Behavior is inconsistent with stated values or principles
      - Commitments are broken without explanation
      - What person does differs from what they said they would do

      Return a JSON array of contradictions in this format:
      [
        {
          "id": "behavioral-contradiction-1",
          "type": "behavioral",
          "statement_a": {"source_id": "entry-1", "excerpt": "stated intention or commitment"},
          "statement_b": {"source_id": "entry-2", "excerpt": "contradictory action or behavior"},
          "explanation": "Detailed explanation of how the action contradicts the stated intention",
          "severity": "medium",
          "citations": [{"source_id": "entry-1", "char_range": [0, 100]}]
        }
      ]

      If no contradictions found, return empty array: []
      """

      assert ContradictionEngine.build_behavioral_detection_prompt(@timeline) == expected
    end
  end
end
