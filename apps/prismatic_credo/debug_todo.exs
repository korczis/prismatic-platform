alias Credo.Check.Regression.TodoWithoutTicket

# Test the default pattern
default_pattern = ~r/TODO\([A-Z]+-\d+\):/

test_lines = [
  "# TODO(PLAT-123): Valid format",
  "# TODO(CUSTOM-456): Different prefix",
  "# TODO(PLAT-0123): Leading zeros",
  "# TODO(plat-123): Lowercase prefix",
  "# TODO(PLAT-123abc): Invalid number suffix"
]

IO.puts("Testing default pattern: #{inspect(default_pattern)}")

for line <- test_lines do
  has_todo = String.contains?(line, "TODO")
  has_ticket = Regex.match?(default_pattern, line)
  is_invalid = has_todo and not has_ticket

  IO.puts("Line: #{line}")
  IO.puts("  has_todo: #{has_todo}")
  IO.puts("  has_ticket: #{has_ticket}")
  IO.puts("  is_invalid: #{is_invalid}")
  IO.puts("")
end

# Test specific cases from failing tests
IO.puts("=== Testing specific failing cases ===")

failing_cases = [
  "# TODO(CUSTOM-123): Should be valid with custom pattern",
  "# TODO(PLAT-123): Default valid, custom invalid",
  "# TODO(CUSTOM-456): Custom valid, default invalid"
]

for line <- failing_cases do
  has_todo = String.contains?(line, "TODO")
  has_ticket = Regex.match?(default_pattern, line)
  is_invalid = has_todo and not has_ticket

  IO.puts("Line: #{line}")
  IO.puts("  Should be invalid with default pattern: #{is_invalid}")
  IO.puts("")
end
