#!/usr/bin/env elixir

# Demonstration script for the Sparkline Interpretation Layer
# Run with: elixir examples/interpretation_layer_demo.exs

# Compile the module if running standalone
Code.require_file("lib/sparkline/analysis/interpretation_layer.ex")

alias Sparkline.Analysis.InterpretationLayer

IO.puts("\n=== Sparkline Interpretation Layer Demo ===\n")

# Demo 1: Approval with no issues
IO.puts("1. APPROVAL SCENARIO")
IO.puts("--------------------")

approval_input = %{
  decision: :approve,
  confidence: 0.92,
  platform: :twitter,
  failure_reasons: []
}

approval_result = InterpretationLayer.interpret(approval_input)

IO.puts("Input: #{inspect(approval_input, pretty: true)}")
IO.puts("\nOutput:")
IO.puts("  Headline: #{approval_result.headline}")
IO.puts("  What: #{approval_result.what_is_happening}")
IO.puts("  Why: #{approval_result.why_this_limits}")
IO.puts("  Summary: #{approval_result.summary}")

# Demo 2: Rejection with single failure reason
IO.puts("\n2. REJECTION SCENARIO (Single Issue)")
IO.puts("-------------------------------------")

rejection_input = %{
  decision: :reject,
  confidence: 0.88,
  platform: :linkedin,
  failure_reasons: [
    %{code: :weak_opening_hook, confidence: 0.9}
  ]
}

rejection_result = InterpretationLayer.interpret(rejection_input)

IO.puts("Input: #{inspect(rejection_input, pretty: true)}")
IO.puts("\nOutput:")
IO.puts("  Headline: #{rejection_result.headline}")
IO.puts("  What: #{rejection_result.what_is_happening}")
IO.puts("  Why: #{rejection_result.why_this_limits}")
IO.puts("  Summary: #{rejection_result.summary}")

# Demo 3: Review with multiple failure reasons
IO.puts("\n3. REVIEW SCENARIO (Multiple Issues)")
IO.puts("-------------------------------------")

review_input = %{
  decision: :review,
  confidence: 0.67,
  platform: :twitter,
  failure_reasons: [
    %{code: :content_closed, confidence: 0.65},
    %{code: :engagement_trigger_absent, confidence: 0.85},
    %{code: :audience_role_undefined, confidence: 0.72}
  ]
}

review_result = InterpretationLayer.interpret(review_input)

IO.puts("Input: #{inspect(review_input, pretty: true)}")
IO.puts("\nOutput:")
IO.puts("  Headline: #{review_result.headline}")
IO.puts("  What: #{review_result.what_is_happening}")
IO.puts("  Why: #{review_result.why_this_limits}")
IO.puts("  Summary: #{review_result.summary}")
IO.puts("\nNote: System selected highest confidence failure (engagement_trigger_absent: 0.85)")

# Demo 4: Text validation
IO.puts("\n4. TEXT VALIDATION")
IO.puts("-------------------")

valid_text = "Content analysis complete"
invalid_text = "You should consider improving this"

IO.puts("Checking: \"#{valid_text}\"")
case InterpretationLayer.validate_text(valid_text) do
  {:ok, _} -> IO.puts("  ✓ Valid (no forbidden words)")
  {:error, words} -> IO.puts("  ✗ Invalid: Found forbidden words: #{Enum.join(words, ", ")}")
end

IO.puts("\nChecking: \"#{invalid_text}\"")
case InterpretationLayer.validate_text(invalid_text) do
  {:ok, _} -> IO.puts("  ✓ Valid (no forbidden words)")
  {:error, words} -> IO.puts("  ✗ Invalid: Found forbidden words: #{Enum.join(words, ", ")}")
end

# Demo 5: All failure reason codes
IO.puts("\n5. ALL FAILURE REASON CODES")
IO.puts("----------------------------")

failure_codes = [
  {:content_closed, "Post written as closed observation"},
  {:conflict_absent, "No tension/disagreement introduced"},
  {:author_interpretation_missing, "Data without personal stance"},
  {:emotional_range_narrow, "Muted emotional tone"},
  {:engagement_trigger_absent, "No triggers for replies/reactions"},
  {:observational_only, "Describes what, not why it matters now"},
  {:weak_opening_hook, "Opening lacks curiosity/urgency"},
  {:low_social_signal_density, "Lacks amplification signals"},
  {:time_sensitivity_underutilized, "Doesn't leverage immediacy"},
  {:audience_role_undefined, "Reader not invited into role"}
]

IO.puts("\nAvailable failure codes:")
Enum.each(failure_codes, fn {code, description} ->
  IO.puts("  • #{code}: #{description}")
end)

# Demo 6: Deterministic behavior
IO.puts("\n6. DETERMINISTIC BEHAVIOR")
IO.puts("--------------------------")

test_input = %{
  decision: :reject,
  confidence: 0.75,
  platform: :facebook,
  failure_reasons: [
    %{code: :low_social_signal_density, confidence: 0.8}
  ]
}

result1 = InterpretationLayer.interpret(test_input)
result2 = InterpretationLayer.interpret(test_input)
result3 = InterpretationLayer.interpret(test_input)

IO.puts("Running same input 3 times...")
IO.puts("  Run 1 headline: #{result1.headline}")
IO.puts("  Run 2 headline: #{result2.headline}")
IO.puts("  Run 3 headline: #{result3.headline}")
IO.puts("  Same output? #{result1 == result2 and result2 == result3}")

IO.puts("\n=== Demo Complete ===\n")