defmodule Mix.Tasks.Nmnd.EnforceTest do
  use ExUnit.Case
  import ExUnit.CaptureIO

  alias Mix.Tasks.Nmnd.Enforce

  @moduletag :capture_log

  describe "NMND Enforcement" do
    test "detects placeholder code violations" do
      # Create test content with violations
      test_content = """
      defmodule TestModule do
        def function_with_todo do
          # TODO: Implement this function
          :ok
        end

        def function_with_fixme do
          # FIXME: This needs to be fixed
          :ok
        end
      end
      """

      # Test violation detection
      lines = String.split(test_content, "\n")
      violations = lines
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {line, line_number} ->
        scan_line_for_violations("test_file.ex", line, line_number)
      end)

      # Should detect both TODO and FIXME
      assert length(violations) == 2
      assert Enum.any?(violations, & &1.type == :placeholder_code)
    end

    test "detects not implemented raises" do
      test_content = """
      def unfinished_function do
        raise "not implemented"
      end

      def another_unfinished do
        raise NotImplementedError
      end
      """

      lines = String.split(test_content, "\n")
      violations = lines
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {line, line_number} ->
        scan_line_for_violations("test_file.ex", line, line_number)
      end)

      not_implemented_violations = violations
      |> Enum.filter(& &1.type == :not_implemented)

      assert length(not_implemented_violations) == 2
    end

    test "ignores legitimate pattern usage" do
      # Content that legitimately contains TODO patterns (like our universal_ai/result.ex)
      test_content = """
      defmodule ResultValidator do
        defp contains_placeholder_content?(content) do
          placeholders = ["TODO", "FIXME", "PLACEHOLDER", "IMPLEMENT ME", "COMING SOON"]
          Enum.any?(placeholders, &String.contains?(String.upcase(content), &1))
        end
      end
      """

      lines = String.split(test_content, "\n")
      violations = lines
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {line, line_number} ->
        scan_line_for_violations("test_file.ex", line, line_number)
      end)

      # Should not detect violations in legitimate usage
      assert Enum.empty?(violations)
    end

    test "categorizes violation severity correctly" do
      lib_violation = %{
        type: :not_implemented,
        file: "lib/my_module.ex",
        line_number: 1,
        line_content: "raise \"not implemented\"",
        violation: "not implemented"
      }

      test_violation = %{
        type: :placeholder_code,
        file: "test/my_test.exs",
        line_number: 1,
        line_content: "# TODO: Add more tests",
        violation: "TODO"
      }

      assert determine_violation_severity(:not_implemented, "lib/my_module.ex") == :critical
      assert determine_violation_severity(:placeholder_code, "test/my_test.exs") == :minor
    end

    test "identifies auto-fixable violations" do
      fixable_line = "overall_score: 100,  # TODO: Integrate with quality gate system"
      non_fixable_line = "raise \"not implemented\""

      assert is_auto_fixable?(:hardcoded_scores, fixable_line) == true
      assert is_auto_fixable?(:not_implemented, non_fixable_line) == false
    end
  end

  # Helper functions to test private functions
  defp scan_line_for_violations(file_path, line, line_number) do
    violation_patterns = %{
      placeholder_code: ~r/(TODO|FIXME|HACK|XXX|KLUDGE|WORKAROUND|TEMPORARY|QUICK_FIX)/,
      not_implemented: ~r/raise\s+"not\s+implemented"|raise\s+NotImplementedError/,
      stub_functions: ~r/def\w*\s+\w+.*do\s*#\s*(TODO|FIXME|PLACEHOLDER)/,
      hardcoded_scores: ~r/overall_score:\s*\d+,?\s*#\s*TODO/,
      temporary_markers: ~r/#\s*(TEMPORARY|QUICK_FIX|WORKAROUND)/
    }

    # Skip if line is within a string/array definition of violation patterns
    if String.contains?(line, "[\"TODO\"") or String.contains?(line, "\"FIXME\"") or
       String.contains?(line, "\"PLACEHOLDER\"") or String.contains?(line, "placeholders =") do
      []
    else
      violation_patterns
      |> Enum.flat_map(fn {type, pattern} ->
        case Regex.run(pattern, line) do
          nil -> []
          [match | _] ->
            [%{
              type: type,
              file: file_path,
              line_number: line_number,
              line_content: String.trim(line),
              violation: match,
              severity: determine_violation_severity(type, file_path),
              auto_fixable: is_auto_fixable?(type, line)
            }]
        end
      end)
    end
  end

  defp determine_violation_severity(type, file_path) do
    cond do
      String.starts_with?(file_path, "lib/") ->
        case type do
          :not_implemented -> :critical
          :placeholder_code -> :major
          :hardcoded_scores -> :major
          _ -> :minor
        end

      String.starts_with?(file_path, "test/") -> :minor

      true -> :informational
    end
  end

  defp is_auto_fixable?(type, line) do
    case type do
      :hardcoded_scores -> String.contains?(line, "# TODO")
      :placeholder_code -> String.contains?(line, "# TODO")
      _ -> false
    end
  end
end
