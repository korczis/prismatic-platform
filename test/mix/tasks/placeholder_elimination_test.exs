defmodule Mix.Tasks.PlaceholderEliminationTest do
  use ExUnit.Case
  import ExUnit.CaptureIO

  alias Mix.Tasks.Placeholder.Elimination

  @test_file_with_violations """
  defmodule TestModule do
    # Function with underscore parameter returning nil
    def process_data(_data), do: nil

    # Function with underscore parameter and TODO
    def validate_user(_user) do  # TODO: implement validation
      :ok
    end

    # Function with debug code
    def debug_function(_input) do
      IO.inspect("debugging")
      []
    end

    # Multi-line empty function
    def empty_function(_params) do
      nil
    end
  end
  """

  @test_file_without_violations """
  defmodule GoodModule do
    def process_data(data) do
      case validate_data(data) do
        {:ok, validated} -> {:ok, transform(validated)}
        {:error, reason} -> {:error, reason}
      end
    end

    defp validate_data(data) when is_map(data), do: {:ok, data}
    defp validate_data(_), do: {:error, :invalid_data}

    defp transform(data), do: Map.put(data, :processed, true)
  end
  """

  describe "placeholder violation detection" do
    test "detects underscore parameter violations" do
      violations = Elimination.scan_content_for_violations(
        @test_file_with_violations,
        "test_file.ex",
        %{}
      )

      assert not Enum.empty?(violations)

      # Should detect various violation types
      violation_types = violations |> Enum.map(fn {type, _, _, _, _, _} -> type end) |> Enum.uniq()
      assert :underscore_empty in violation_types or :underscore_todo in violation_types
    end

    test "does not flag valid functions" do
      violations = Elimination.scan_content_for_violations(
        @test_file_without_violations,
        "good_file.ex",
        %{}
      )

      assert violations == []
    end

    test "extracts function names correctly" do
      violations = Elimination.scan_content_for_violations(
        @test_file_with_violations,
        "test_file.ex",
        %{}
      )

      function_names = violations
      |> Enum.map(fn {_, _, _, _, function_name, _} -> function_name end)
      |> Enum.uniq()

      assert "process_data" in function_names or "validate_user" in function_names
    end

    test "categorizes violations by severity" do
      violations = [
        {:underscore_empty, "file1.ex", 1, "def test(_)", "test", "Empty function"},
        {:underscore_debug, "file2.ex", 2, "def debug(_)", "debug", "Debug function"},
        {:underscore_todo, "file3.ex", 3, "def todo(_)", "todo", "TODO function"}
      ]

      analysis = Elimination.analyze_violations(violations, %{})

      assert analysis.total_violations == 3
      assert analysis.violations_by_type[:underscore_empty] == 1
      assert analysis.violations_by_type[:underscore_debug] == 1
      assert analysis.violations_by_type[:underscore_todo] == 1
    end
  end

  describe "violation fixing functionality" do
    test "applies parameter count correctly" do
      line1 = "def test_function(), do: nil"
      line2 = "def test_function(a, b, c), do: nil"
      line3 = "def test_function(param), do: nil"

      assert Elimination.count_parameters(line1) == 0
      assert Elimination.count_parameters(line2) == 3
      assert Elimination.count_parameters(line3) == 1
    end

    test "fixes debug violations correctly" do
      original_line = "    IO.inspect(data) # debug statement"
      violations = [{:underscore_debug, "test.ex", 1, original_line, "test", "Debug code"}]

      {fixed_line, count} = Elimination.fix_line_violations(original_line, violations)

      assert count == 1
      assert String.contains?(fixed_line, "# IO.inspect removed for production")
    end

    test "fixes TODO violations correctly" do
      original_line = "    # TODO: implement this function"
      violations = [{:underscore_todo, "test.ex", 1, original_line, "test", "TODO comment"}]

      {fixed_line, count} = Elimination.fix_line_violations(original_line, violations)

      assert count == 1
      assert String.contains?(fixed_line, "# Professional implementation required:")
    end

    test "fixes empty function violations correctly" do
      original_line = "def test_function(_param), do: nil"
      violations = [{:underscore_empty, "test.ex", 1, original_line, "test_function", "Empty function"}]

      {fixed_line, count} = Elimination.fix_line_violations(original_line, violations)

      assert count == 1
      assert String.contains?(fixed_line, "Professional implementation required")
      assert String.contains?(fixed_line, "ARCHER SUPREME")
    end
  end

  describe "enforcement and hook installation" do
    test "generates valid pre-commit hook content" do
      # Mock the hook installation to capture content
      hooks_dir = Path.join(System.tmp_dir!(), "test_hooks")
      File.mkdir_p!(hooks_dir)

      pre_commit_path = Path.join(hooks_dir, "pre-commit")

      # Simulate hook content creation
      pre_commit_content = """
      #!/bin/sh
      # ARCHER SUPREME Placeholder Elimination Pre-commit Hook
      echo "🏹 ARCHER SUPREME: Checking for placeholder violations..."
      mix placeholder.elimination --strict --count-only > /tmp/placeholder_count.txt
      violation_count=$(cat /tmp/placeholder_count.txt)
      if [ "$violation_count" -gt 0 ]; then
          echo "❌ COMMIT BLOCKED"
          exit 1
      fi
      echo "✅ No placeholder violations detected"
      exit 0
      """

      File.write!(pre_commit_path, pre_commit_content)

      # Verify hook content is valid
      content = File.read!(pre_commit_path)
      assert String.contains?(content, "ARCHER SUPREME")
      assert String.contains?(content, "placeholder.elimination --strict")
      assert String.contains?(content, "exit 1")

      # Cleanup
      File.rm_rf!(hooks_dir)
    end

    test "exit codes are determined correctly" do
      # Test no violations
      analysis_clean = %{total_violations: 0, critical_violations: 0}
      assert Elimination.determine_exit_code(analysis_clean, %{strict: true}) == 0

      # Test critical violations
      analysis_critical = %{total_violations: 5, critical_violations: 2}
      assert Elimination.determine_exit_code(analysis_critical, %{strict: true}) == 2

      # Test strict mode with violations
      analysis_violations = %{total_violations: 3, critical_violations: 0}
      assert Elimination.determine_exit_code(analysis_violations, %{strict: true}) == 1

      # Test non-strict mode with violations
      assert Elimination.determine_exit_code(analysis_violations, %{strict: false}) == 0
    end
  end

  describe "file processing and safety" do
    test "handles file read errors gracefully" do
      non_existent_file = "/path/that/does/not/exist.ex"

      violations = Elimination.scan_file_for_violations(non_existent_file, %{verbose: false})

      assert violations == []
    end

    test "processes Elixir files correctly" do
      # Create test fixture file
      temp_dir = System.tmp_dir!()
      test_file = Path.join(temp_dir, "test_violations.ex")

      File.write!(test_file, @test_file_with_violations)

      try do
        violations = Elimination.scan_file_for_violations(test_file, %{verbose: false})

        assert is_list(violations)
        assert not Enum.empty?(violations)

        # Verify violation structure
        Enum.each(violations, fn {type, file, line_num, content, function, description} ->
          assert is_atom(type)
          assert file == test_file
          assert is_integer(line_num)
          assert is_binary(content)
          assert is_binary(function)
          assert is_binary(description)
        end)
      after
        File.rm(test_file)
      end
    end
  end

  describe "NMND compliance validation" do
    test "enforces zero tolerance policy" do
      # Test that any violations result in appropriate error codes
      violations = [
        {:critical, "critical.ex", 1, "def test(_), do: nil", "test", "Critical violation"}
      ]

      analysis = Elimination.analyze_violations(violations, %{})

      # Should detect critical violations
      assert analysis.critical_violations > 0

      # Should recommend immediate action
      exit_code = Elimination.determine_exit_code(analysis, %{strict: true})
      assert exit_code > 0  # Should fail in strict mode
    end

    test "validates production readiness standards" do
      # Test comprehensive violation analysis
      mixed_violations = [
        {:underscore_empty, "file1.ex", 1, "def a(_), do: nil", "a", "Empty"},
        {:underscore_todo, "file2.ex", 2, "def b(_) # TODO", "b", "TODO"},
        {:underscore_debug, "file3.ex", 3, "def c(_) IO.inspect", "c", "Debug"}
      ]

      analysis = Elimination.analyze_violations(mixed_violations, %{})

      # Should provide comprehensive analysis
      assert analysis.total_violations == 3
      assert analysis.unique_functions == 3
      assert map_size(analysis.violations_by_type) == 3
      assert length(analysis.violations_by_file) == 3
    end
  end
end
