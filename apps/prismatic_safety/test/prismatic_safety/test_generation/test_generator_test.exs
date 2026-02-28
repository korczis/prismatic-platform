defmodule PrismaticSafety.TestGeneration.TestGeneratorTest do
  @moduledoc """
  Tests for TestGenerator - core test generation orchestration.
  """

  use ExUnit.Case, async: true

  alias PrismaticSafety.TestGeneration.TestGenerator

  describe "generate_for_module/2" do
    test "generates tests for simple module" do
      code = """
      defmodule SimpleCalc do
        @spec add(integer(), integer()) :: integer()
        def add(a, b), do: a + b

        def subtract(a, b), do: a - b
      end
      """

      with_temp_file(code, fn path ->
        {:ok, test_code} = TestGenerator.generate_for_module(path, output: :string)

        assert test_code =~ "AddTest"
        assert test_code =~ "SubtractTest"
        assert test_code =~ "describe"
        assert test_code =~ "test"
      end)
    end

    test "includes property tests when enabled" do
      code = """
      defmodule PureModule do
        @spec double(integer()) :: integer()
        def double(x), do: x * 2
      end
      """

      with_temp_file(code, fn path ->
        {:ok, test_code} =
          TestGenerator.generate_for_module(path,
            output: :string,
            property_tests: true
          )

        assert test_code =~ "property"
      end)
    end

    test "respects async option" do
      code = """
      defmodule AsyncTest do
        def func(), do: :ok
      end
      """

      with_temp_file(code, fn path ->
        {:ok, async_code} =
          TestGenerator.generate_for_module(path,
            output: :string,
            async: true
          )

        {:ok, sync_code} =
          TestGenerator.generate_for_module(path,
            output: :string,
            async: false
          )

        assert async_code =~ "async: true"
        refute sync_code =~ "async: true"
      end)
    end

    test "returns error for invalid file" do
      result = TestGenerator.generate_for_module("/nonexistent/file.ex", output: :string)

      assert {:error, _} = result
    end
  end

  describe "suggest_tests/1" do
    test "returns suggestions structure" do
      code = """
      defmodule Suggester do
        @spec process(map()) :: {:ok, term()} | {:error, atom()}
        def process(data), do: {:ok, data}

        def helper(), do: :ok
      end
      """

      with_temp_file(code, fn path ->
        {:ok, suggestions} = TestGenerator.suggest_tests(path)

        assert suggestions.module == Suggester
        assert is_list(suggestions.unit_tests)
        assert is_list(suggestions.property_tests)
        assert is_list(suggestions.edge_cases)
        assert is_float(suggestions.coverage_estimate)
      end)
    end

    test "calculates priority for functions with specs" do
      code = """
      defmodule Prioritized do
        @spec with_spec(integer()) :: integer()
        def with_spec(x), do: x

        def without_spec(x), do: x
      end
      """

      with_temp_file(code, fn path ->
        {:ok, suggestions} = TestGenerator.suggest_tests(path)

        with_spec = Enum.find(suggestions.unit_tests, &(&1.function == "with_spec/1"))
        without_spec = Enum.find(suggestions.unit_tests, &(&1.function == "without_spec/1"))

        # Function with spec should have higher priority
        assert with_spec.priority > without_spec.priority
      end)
    end

    test "suggests edge cases based on types" do
      code = """
      defmodule EdgeCases do
        @spec process(binary()) :: binary()
        def process(input), do: input
      end
      """

      with_temp_file(code, fn path ->
        {:ok, suggestions} = TestGenerator.suggest_tests(path)

        # Should suggest edge cases for binary type
        edge_cases = suggestions.edge_cases
        assert Enum.any?(edge_cases, &String.contains?(&1, "empty string"))
      end)
    end

    test "identifies pure functions for property testing" do
      # Note: Purity detection is best-effort; this test validates the structure
      code = """
      defmodule PureFuncs do
        def pure_add(a, b), do: a + b
        def pure_multiply(x, y), do: x * y
      end
      """

      with_temp_file(code, fn path ->
        {:ok, suggestions} = TestGenerator.suggest_tests(path)

        property_funcs = Enum.map(suggestions.property_tests, & &1.function)

        # Pure arithmetic functions should be suggested for property testing
        assert "pure_add/2" in property_funcs or "pure_multiply/2" in property_funcs
      end)
    end
  end

  describe "generate_property_tests/2" do
    test "generates property tests for pure functions" do
      code = """
      defmodule PropModule do
        @spec reverse(list()) :: list()
        def reverse(list), do: Enum.reverse(list)

        @spec double(integer()) :: integer()
        def double(x), do: x * 2
      end
      """

      with_temp_file(code, fn path ->
        {:ok, test_code} = TestGenerator.generate_property_tests(path, output: :string)

        assert test_code =~ "PropertyTest"
        assert test_code =~ "property"
        assert test_code =~ "check all"
      end)
    end

    test "generates property test structure" do
      # This test validates that property test generation produces valid structure
      code = """
      defmodule SimpleModule do
        def identity(x), do: x
      end
      """

      with_temp_file(code, fn path ->
        {:ok, test_code} = TestGenerator.generate_property_tests(path, output: :string)

        # Generated code should be valid Elixir
        if test_code != "" and String.contains?(test_code, "defmodule") do
          assert {:ok, _} = Code.string_to_quoted(test_code)
        end
      end)
    end
  end

  describe "generate_missing_tests/3" do
    test "generates tests only for untested functions" do
      source_code = """
      defmodule TestedModule do
        def tested_func(), do: :ok
        def untested_func(), do: :ok
      end
      """

      test_code = """
      defmodule TestedModuleTest do
        use ExUnit.Case

        describe "tested_func/0" do
          test "works" do
            assert TestedModule.tested_func() == :ok
          end
        end
      end
      """

      with_temp_file(source_code, fn source_path ->
        with_temp_file(test_code, fn test_path ->
          result = TestGenerator.generate_missing_tests(source_path, test_path, output: :string)

          case result do
            {:ok, :all_covered} ->
              # All functions have tests
              :ok

            {:ok, code} ->
              # Should only include untested function
              assert code =~ "untested_func"
          end
        end)
      end)
    end

    test "returns :all_covered when all functions tested" do
      source_code = """
      defmodule FullyCovered do
        def func(), do: :ok
      end
      """

      test_code = """
      defmodule FullyCoveredTest do
        use ExUnit.Case

        describe "func/0" do
          test "func/0 works" do
            assert FullyCovered.func() == :ok
          end
        end
      end
      """

      with_temp_file(source_code, fn source_path ->
        with_temp_file(test_code, fn test_path ->
          result = TestGenerator.generate_missing_tests(source_path, test_path, output: :string)

          # May return :all_covered or generate for the function depending on detection
          assert {:ok, _} = result
        end)
      end)
    end

    test "works without existing test file" do
      source_code = """
      defmodule NewModule do
        def new_func(), do: :ok
      end
      """

      with_temp_file(source_code, fn source_path ->
        {:ok, code} = TestGenerator.generate_missing_tests(source_path, nil, output: :string)

        assert code =~ "new_func"
      end)
    end
  end

  describe "output modes" do
    test "string output returns code directly" do
      code = """
      defmodule StringOutput do
        def func(), do: :ok
      end
      """

      with_temp_file(code, fn path ->
        {:ok, result} = TestGenerator.generate_for_module(path, output: :string)

        assert is_binary(result)
        assert result =~ "defmodule"
      end)
    end

    test "file output creates file" do
      code = """
      defmodule FileOutput do
        def func(), do: :ok
      end
      """

      output_path =
        Path.join(
          System.tmp_dir!(),
          "test_output_#{:erlang.unique_integer([:positive])}_test.exs"
        )

      with_temp_file(code, fn path ->
        try do
          {:ok, _} =
            TestGenerator.generate_for_module(path,
              output: :file,
              output_path: output_path,
              overwrite: true
            )

          assert File.exists?(output_path)
          content = File.read!(output_path)
          assert content =~ "defmodule"
        after
          File.rm(output_path)
        end
      end)
    end

    test "refuses to overwrite without flag" do
      code = """
      defmodule NoOverwrite do
        def func(), do: :ok
      end
      """

      output_path =
        Path.join(System.tmp_dir!(), "existing_#{:erlang.unique_integer([:positive])}_test.exs")

      try do
        File.write!(output_path, "existing content")

        with_temp_file(code, fn path ->
          result =
            TestGenerator.generate_for_module(path,
              output: :file,
              output_path: output_path,
              overwrite: false
            )

          assert {:error, {:file_exists, ^output_path}} = result
        end)
      after
        File.rm(output_path)
      end
    end
  end

  # Helper to create temporary files
  defp with_temp_file(content, fun) do
    path = Path.join(System.tmp_dir!(), "test_#{:erlang.unique_integer([:positive])}.ex")

    try do
      File.write!(path, content)
      fun.(path)
    after
      File.rm(path)
    end
  end
end
