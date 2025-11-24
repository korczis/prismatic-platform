alias Credo.Check.Regression.TestFileNaming

# Test the path detection logic
test_paths = [
  "test/my_module_tests.exs",
  "test/my_module_spec.exs",
  "test/integration/my_module_tests.exs",
  "test/support/test_helper.exs",
  "lib/my_module_tests.exs"
]

IO.puts("Testing path detection logic:")

for path <- test_paths do
  is_test_dir = (String.contains?(path, "/test/") or String.starts_with?(path, "test/")) and
    String.ends_with?(path, ".exs") and
    not String.contains?(path, "/test/support/") and
    not String.starts_with?(path, "test/support/")

  proper_naming = String.ends_with?(path, "_test.exs")

  should_flag = is_test_dir and not proper_naming

  IO.puts("Path: #{path}")
  IO.puts("  is_test_directory?: #{is_test_dir}")
  IO.puts("  proper_test_naming?: #{proper_naming}")
  IO.puts("  should_flag: #{should_flag}")
  IO.puts("")
end

# Test the actual check function
IO.puts("=== Testing actual check ===")

# Create source using helper function
code = """
defmodule MyTest do
  use ExUnit.Case
end
"""

# Test a direct call
result = TestFileNaming.run(
  Credo.SourceFile.parse(code, "test/my_module_tests.exs"),
  []
)

IO.puts("Issues for test/my_module_tests.exs: #{length(result)}")

if length(result) > 0 do
  issue = List.first(result)
  IO.puts("Message: #{issue.message}")
  IO.puts("Trigger: #{issue.trigger}")
end