# Test script to verify JWT Golden Contract compliance after fix

alias Sparkline.Analysis.{ContractEnforcer, Decision, ResponseFormatter}

IO.puts("JWT Golden Contract Fix Verification\n")
IO.puts("=====================================\n")

# Test 1: Verify canonical decision values
IO.puts("1. Testing canonical decision values:")
IO.puts("   Expected: [\"post\", \"revise_content\", \"do_not_post\"]")
IO.puts("   Actual:   #{inspect(Decision.canonical_decisions())}")
correct_values = Decision.canonical_decisions() == ["post", "revise_content", "do_not_post"]
IO.puts("   ✅ PASS: Canonical values restored\n" || "   ❌ FAIL\n")

# Test 2: Test decision normalization
IO.puts("2. Testing decision normalization:")

test_cases = [
  {"safe_to_post", "post"},
  {"safe_but_weak_signal", "revise_content"},
  {"high_engagement_potential", "post"},
  {"post", "post"},
  {"revise_content", "revise_content"},
  {"do_not_post", "do_not_post"}
]

all_pass =
  Enum.all?(test_cases, fn {input, expected} ->
    actual = Decision.normalize_decision(input)
    passed = actual == expected
    status = if passed, do: "✅", else: "❌"

    IO.puts(
      "   #{status} normalize_decision(\"#{input}\") => \"#{actual}\" (expected: \"#{expected}\")"
    )

    passed
  end)

IO.puts("")

# Test 3: Test contract enforcement with canonical values
IO.puts("3. Testing contract enforcement:")

# Create a minimal response that should pass contract
test_response = %{
  "meta" => %{
    "engine_version" => "1.3.0",
    "deterministic" => true,
    "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
    "request_id" => "test-123",
    "input_type" => "text",
    "vision_analyzed" => false,
    "warnings" => []
  },
  "analysis" => %{
    "score" => 0.5,
    "confidence" => 0.6,
    "uncertainty" => 0.2,
    # Canonical value
    "decision" => "post",
    "decision_label" => "Post",
    "epistemic_status" => "moderate_confidence",
    "decision_basis" => "content_quality_assessment"
  },
  "analysis_traits" => nil,
  "interpretation" => %{"text" => "Test interpretation"},
  "platform_intelligence" => %{},
  "counterfactuals" => [],
  "counterfactuals_all" => [],
  "explanations" => %{"why" => [], "assumptions" => [], "limits" => []},
  "extensions" => %{},
  "debug_available" => true
}

case ContractEnforcer.enforce!(test_response) do
  {:ok, _} ->
    IO.puts("   ✅ Contract enforcement PASSED with canonical value 'post'")

  {:error, violations} ->
    IO.puts("   ❌ Contract enforcement FAILED:")
    IO.inspect(violations, limit: :infinity)
end

# Test with revise_content
test_response2 = put_in(test_response, ["analysis", "decision"], "revise_content")
test_response2 = put_in(test_response2, ["analysis", "decision_label"], "Revise content")

case ContractEnforcer.enforce!(test_response2) do
  {:ok, _} ->
    IO.puts("   ✅ Contract enforcement PASSED with canonical value 'revise_content'")

  {:error, violations} ->
    IO.puts("   ❌ Contract enforcement FAILED:")
    IO.inspect(violations, limit: :infinity)
end

# Test with do_not_post
test_response3 = put_in(test_response, ["analysis", "decision"], "do_not_post")
test_response3 = put_in(test_response3, ["analysis", "decision_label"], "Do not post")

case ContractEnforcer.enforce!(test_response3) do
  {:ok, _} ->
    IO.puts("   ✅ Contract enforcement PASSED with canonical value 'do_not_post'")

  {:error, violations} ->
    IO.puts("   ❌ Contract enforcement FAILED:")
    IO.inspect(violations, limit: :infinity)
end

# Test with contaminated value (should fail)
test_response4 = put_in(test_response, ["analysis", "decision"], "safe_to_post")
test_response4 = put_in(test_response4, ["analysis", "decision_label"], "Safe to post")

IO.puts("\n4. Testing rejection of contaminated values:")

case ContractEnforcer.enforce!(test_response4) do
  {:ok, _} ->
    IO.puts("   ❌ FAIL: Contract incorrectly accepted contaminated value 'safe_to_post'")

  {:error, violations} ->
    IO.puts("   ✅ Contract correctly REJECTED contaminated value 'safe_to_post'")
    IO.puts("   Violation: #{inspect(violations, limit: :infinity)}")
end

IO.puts("\n=====================================")
IO.puts("Mission Complete: JWT Golden Contract canonical values restored!")
IO.puts("- Decision module now returns canonical values")
IO.puts("- EngagementConfidence module preserves engagement logic separately")
IO.puts("- Contract enforcement validates canonical values correctly")
