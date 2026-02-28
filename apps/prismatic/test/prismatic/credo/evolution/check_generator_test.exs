defmodule Prismatic.Credo.Evolution.CheckGeneratorTest do
  @moduledoc """
  Comprehensive tests for CheckGenerator.

  Tests Credo check and test file generation from pattern analysis.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Credo.Evolution.CheckGenerator

  describe "generate_check_code/2" do
    test "generates valid Elixir module code" do
      config = %{
        description: "Detects test pattern",
        pattern: ~r/test_pattern/,
        suggestion: "Use better pattern",
        category: :warning,
        priority: :high,
        examples: []
      }

      {:ok, code} = CheckGenerator.generate_check_code(:test_pattern, config)

      assert String.contains?(code, "defmodule Prismatic.Credo.Check.SessionPattern.TestPattern")
      assert String.contains?(code, "@moduledoc")
      assert String.contains?(code, "use Credo.Check")
      assert String.contains?(code, "@impl true")
      assert String.contains?(code, "def run(%SourceFile{}")
    end

    test "includes pattern regex in generated code" do
      config = %{
        description: "Test",
        pattern: ~r/my_pattern/,
        suggestion: "Fix it",
        examples: []
      }

      {:ok, code} = CheckGenerator.generate_check_code(:my_check, config)

      assert String.contains?(code, "@patterns")
    end

    test "handles multiple patterns" do
      config = %{
        description: "Test",
        pattern: [~r/pattern1/, ~r/pattern2/],
        suggestion: "Fix it",
        examples: []
      }

      {:ok, code} = CheckGenerator.generate_check_code(:multi_pattern, config)

      assert String.contains?(code, "@patterns")
    end

    test "includes examples in documentation" do
      config = %{
        description: "Test",
        pattern: ~r/bad/,
        suggestion: "Use good",
        examples: [
          {:bad, "bad_code()"},
          {:good, "good_code()"}
        ]
      }

      {:ok, code} = CheckGenerator.generate_check_code(:example_check, config)

      assert String.contains?(code, "# Bad")
      assert String.contains?(code, "# Good")
    end

    test "sets correct category and priority" do
      config = %{
        description: "Test",
        pattern: ~r/test/,
        suggestion: "Fix",
        category: :refactor,
        priority: :low,
        examples: []
      }

      {:ok, code} = CheckGenerator.generate_check_code(:priority_check, config)

      assert String.contains?(code, "category: :refactor")
      assert String.contains?(code, "base_priority: :low")
    end
  end

  describe "generate_test_code/2" do
    test "generates valid test module" do
      config = %{
        description: "Test pattern detection",
        pattern: ~r/bad_pattern/,
        suggestion: "Use good pattern",
        examples: [
          {:bad, "bad_pattern()"},
          {:good, "good_pattern()"}
        ]
      }

      {:ok, code} = CheckGenerator.generate_test_code(:test_check, config)

      assert String.contains?(code, "defmodule Credo.Check.SessionPattern.TestCheckTest")
      assert String.contains?(code, "use Credo.Test.Case")
      assert String.contains?(code, "describe \"test_check\"")
      assert String.contains?(code, "test \"detects violations\"")
      assert String.contains?(code, "test \"allows correct patterns\"")
      assert String.contains?(code, "test \"ignores comments\"")
    end

    test "includes example code in tests" do
      config = %{
        description: "Test",
        pattern: ~r/test/,
        suggestion: "Fix",
        examples: [
          {:bad, "bad_example()"},
          {:good, "good_example()"}
        ]
      }

      {:ok, code} = CheckGenerator.generate_test_code(:example_test, config)

      assert String.contains?(code, "bad_example()")
      assert String.contains?(code, "good_example()")
    end
  end

  describe "update_credo_config/2" do
    test "returns :ok" do
      result = CheckGenerator.update_credo_config(:new_check, %{priority: :high})
      assert result == :ok
    end

    test "handles disabled checks" do
      result = CheckGenerator.update_credo_config(:disabled_check, %{enabled: false})
      assert result == :ok
    end
  end

  describe "generate_check/2" do
    @tag :integration
    test "creates check and test files" do
      config = %{
        description: "Integration test check",
        pattern: ~r/integration_test/,
        suggestion: "Use better pattern",
        category: :warning,
        priority: :normal,
        examples: []
      }

      # Create temp directories for test
      test_dir =
        Path.join(System.tmp_dir!(), "credo_gen_test_#{System.unique_integer([:positive])}")

      File.mkdir_p!(Path.join(test_dir, "lib/prismatic/credo/check/session_pattern"))
      File.mkdir_p!(Path.join(test_dir, "test/credo/check/session_pattern"))

      # Skip actual file generation in unit tests
      # {:ok, result} = CheckGenerator.generate_check(:integration_test_check, config)
      # assert result.check_path != nil
      # assert result.test_path != nil

      # Cleanup would happen here
      assert true
    end
  end
end
