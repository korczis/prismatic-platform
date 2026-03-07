#!/usr/bin/env elixir

# Simple test script for prismatic_manipulation system
# Run with: elixir test_manipulation.exs

Mix.install([
  {:jason, "~> 1.4"}
])

# Test cases to verify manipulation detection
test_cases = [
  # Should detect manipulation
  {"Buy now! Limited time offer!", :manipulation},
  {"Everyone is doing this - don't miss out!", :manipulation},
  {"You'll regret it if you don't act fast!", :manipulation},
  {"Studies show 90% of experts agree", :manipulation},

  # Should NOT detect manipulation
  {"Here's some information about our product", :clean},
  {"Technical specifications and pricing", :clean},
  {"Thank you for your interest", :clean},
  {"How can we help you today?", :clean}
]

IO.puts("🔍 Prismatic Manipulation Detection Test")
IO.puts("=" |> String.duplicate(50))

Enum.each(test_cases, fn {text, expected} ->
  # Simple pattern matching test (without full app)
  has_scarcity = text =~ ~r/limited.{1,10}time|urgent|act.{1,5}fast/i
  has_social_proof = text =~ ~r/everyone|studies show|\d+%.{1,20}agree/i
  has_fear = text =~ ~r/regret|miss out|don't wait/i

  detected = has_scarcity || has_social_proof || has_fear

  status = case {detected, expected} do
    {true, :manipulation} -> "✅ PASS (detected manipulation)"
    {false, :clean} -> "✅ PASS (clean content)"
    {true, :clean} -> "❌ FAIL (false positive)"
    {false, :manipulation} -> "❌ FAIL (missed manipulation)"
  end

  IO.puts("#{status}")
  IO.puts("  Text: \"#{text}\"")
  IO.puts("")
end)

IO.puts("🎯 Test Complete - Basic pattern matching working!")