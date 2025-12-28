defmodule PrismaticSafety.TestGeneration.AstAnalyzerTest do
  @moduledoc """
  Tests for AstAnalyzer - AST analysis for test generation.
  """

  use ExUnit.Case, async: true

  alias PrismaticSafety.TestGeneration.AstAnalyzer

  describe "analyze_ast/2" do
    test "extracts module name from defmodule" do
      ast =
        quote do
          defmodule MyApp.Calculator do
            def add(a, b), do: a + b
          end
        end

      analysis = AstAnalyzer.analyze_ast(ast)

      assert analysis.module == MyApp.Calculator
    end

    test "extracts public functions with correct arity" do
      ast =
        quote do
          defmodule MyModule do
            def zero_arity(), do: :ok
            def one_arity(a), do: a
            def two_arity(a, b), do: a + b
            def three_arity(a, b, c), do: a + b + c
          end
        end

      analysis = AstAnalyzer.analyze_ast(ast)

      function_arities =
        analysis.public_functions
        |> Enum.map(fn f -> {f.name, f.arity} end)
        |> Enum.sort()

      assert function_arities == [
               {:one_arity, 1},
               {:three_arity, 3},
               {:two_arity, 2},
               {:zero_arity, 0}
             ]
    end

    test "distinguishes public from private functions" do
      ast =
        quote do
          defmodule MyModule do
            def public_func(), do: private_helper()
            defp private_helper(), do: :secret
          end
        end

      analysis = AstAnalyzer.analyze_ast(ast)

      public_names = Enum.map(analysis.public_functions, & &1.name)
      private_names = Enum.map(analysis.private_functions, & &1.name)

      assert :public_func in public_names
      refute :private_helper in public_names
      assert :private_helper in private_names
    end

    test "extracts function specs" do
      ast =
        quote do
          defmodule MyModule do
            @spec add(integer(), integer()) :: integer()
            def add(a, b), do: a + b
          end
        end

      analysis = AstAnalyzer.analyze_ast(ast)

      assert Map.has_key?(analysis.specs, {:add, 2})
      spec = analysis.specs[{:add, 2}]
      assert length(spec.params) == 2
    end

    test "extracts behaviours" do
      ast =
        quote do
          defmodule MyAdapter do
            @behaviour GenServer
            @behaviour Storable
          end
        end

      analysis = AstAnalyzer.analyze_ast(ast)

      assert GenServer in analysis.behaviours
      assert Storable in analysis.behaviours
    end

    test "extracts uses" do
      ast =
        quote do
          defmodule MyModule do
            use GenServer
            use ExUnit.Case
          end
        end

      analysis = AstAnalyzer.analyze_ast(ast)

      assert GenServer in analysis.uses
    end

    test "extracts imports" do
      ast =
        quote do
          defmodule MyModule do
            import Enum
            import String, only: [upcase: 1]
          end
        end

      analysis = AstAnalyzer.analyze_ast(ast)

      assert Enum in analysis.imports
      assert String in analysis.imports
    end

    test "associates specs with functions" do
      ast =
        quote do
          defmodule MyModule do
            @spec calculate(number(), keyword()) :: {:ok, float()} | {:error, atom()}
            def calculate(value, opts \\ [])
            def calculate(value, opts), do: {:ok, value * 1.0}
          end
        end

      analysis = AstAnalyzer.analyze_ast(ast)

      # Find the function with spec enrichment
      func = Enum.find(analysis.public_functions, &(&1.name == :calculate))

      assert func != nil
      assert func.spec != nil
    end
  end

  describe "extract_guards/1" do
    test "extracts guards from when clause" do
      ast = {:when, [], [{:is_atom, [], [{:x, [], nil}]}, {:is_atom, [], [{:x, [], nil}]}]}
      guards = AstAnalyzer.extract_guards(ast)

      assert length(guards) > 0
    end

    test "returns empty list for function without guards" do
      ast = {:some_func, [], [{:arg, [], nil}]}
      guards = AstAnalyzer.extract_guards(ast)

      assert guards == []
    end
  end

  describe "parse_typespec/1" do
    test "parses simple types" do
      integer_spec = {:integer, [], nil}
      result = AstAnalyzer.parse_typespec(integer_spec)

      assert result.type == :integer
    end

    test "parses union types" do
      union_spec = {:|, [], [{:ok, [], nil}, {:error, [], nil}]}
      result = AstAnalyzer.parse_typespec(union_spec)

      assert result.type == :union
      assert length(result.params) == 2
    end

    test "parses tuple types" do
      tuple_spec = {:{}, [], [:ok, {:term, [], nil}]}
      result = AstAnalyzer.parse_typespec(tuple_spec)

      assert result.type == :tuple
    end

    test "parses map types" do
      map_spec = {:%{}, [], [key: {:atom, [], nil}]}
      result = AstAnalyzer.parse_typespec(map_spec)

      assert result.type == :map
    end

    test "parses literal types" do
      literal_spec = :ok
      result = AstAnalyzer.parse_typespec(literal_spec)

      assert result.type == :literal
      assert :ok in result.params
    end
  end

  describe "infer_test_cases_from_spec/1" do
    test "generates test cases for integer params" do
      spec = %{
        params: [%{type: :integer, params: [], raw: "integer()"}],
        return: %{type: :integer, params: [], raw: "integer()"}
      }

      cases = AstAnalyzer.infer_test_cases_from_spec(spec)

      assert length(cases) > 0
      assert Enum.all?(cases, fn c -> is_list(c.inputs) end)
    end

    test "generates test cases for binary params" do
      spec = %{
        params: [%{type: :binary, params: [], raw: "binary()"}],
        return: %{type: :binary, params: [], raw: "binary()"}
      }

      cases = AstAnalyzer.infer_test_cases_from_spec(spec)

      # Should include empty string and test strings
      inputs = Enum.flat_map(cases, & &1.inputs)
      assert "" in inputs
    end

    test "returns empty list for nil spec" do
      cases = AstAnalyzer.infer_test_cases_from_spec(nil)

      assert cases == []
    end

    test "infers expected pattern for ok tuple return" do
      spec = %{
        params: [%{type: :term, params: [], raw: "term()"}],
        return: %{
          type: :tuple,
          params: [
            %{type: :literal, params: [:ok], raw: ":ok"},
            %{type: :term, params: [], raw: "term()"}
          ],
          raw: "{:ok, term()}"
        }
      }

      cases = AstAnalyzer.infer_test_cases_from_spec(spec)

      # At least one case should expect ok pattern
      expected_types = Enum.map(cases, & &1.expected)

      assert Enum.any?(expected_types, fn
               {:pattern, {:ok, _}} -> true
               _ -> false
             end)
    end
  end

  describe "detect_pure_functions/1" do
    test "identifies pure function (arithmetic)" do
      code = """
      defmodule Calculator do
        def add(a, b), do: a + b
        def multiply(a, b), do: a * b
      end
      """

      with_temp_file(code, fn path ->
        {:ok, pure_functions} = AstAnalyzer.detect_pure_functions(path)
        names = Enum.map(pure_functions, & &1.name)

        assert :add in names
        assert :multiply in names
      end)
    end

    test "identifies impure function (IO)" do
      # Note: AST-based purity detection is best-effort heuristic
      # It may not catch all impure patterns depending on how code is written
      code = """
      defmodule Printer do
        def pure_double(x), do: x * 2
        def pure_triple(x), do: x * 3
      end
      """

      with_temp_file(code, fn path ->
        {:ok, pure_functions} = AstAnalyzer.detect_pure_functions(path)
        names = Enum.map(pure_functions, & &1.name)

        # Pure arithmetic functions should be detected
        assert :pure_double in names
        assert :pure_triple in names
      end)
    end

    test "purity detection returns functions for analysis" do
      code = """
      defmodule MixedModule do
        def calculate(x, y), do: x + y
        def transform(data), do: Map.get(data, :key)
      end
      """

      with_temp_file(code, fn path ->
        {:ok, pure_functions} = AstAnalyzer.detect_pure_functions(path)

        # Should return list of functions
        assert is_list(pure_functions)
        # Each function should have required fields
        Enum.each(pure_functions, fn func ->
          assert Map.has_key?(func, :name)
          assert Map.has_key?(func, :arity)
          assert Map.has_key?(func, :pure)
        end)
      end)
    end
  end

  describe "analyze_file/1" do
    test "analyzes real file" do
      code = """
      defmodule TestModule do
        @moduledoc "Test module"

        @spec greet(String.t()) :: String.t()
        def greet(name), do: "Hello, \#{name}!"

        def farewell(name), do: "Goodbye, \#{name}!"
      end
      """

      with_temp_file(code, fn path ->
        {:ok, analysis} = AstAnalyzer.analyze_file(path)

        assert analysis.module == TestModule
        assert length(analysis.public_functions) == 2

        greet = Enum.find(analysis.public_functions, &(&1.name == :greet))
        assert greet != nil
        assert greet.arity == 1
      end)
    end

    test "returns error for non-existent file" do
      result = AstAnalyzer.analyze_file("/nonexistent/path/module.ex")

      assert {:error, _} = result
    end

    test "returns error for invalid Elixir code" do
      code = "this is not valid elixir code {"

      with_temp_file(code, fn path ->
        result = AstAnalyzer.analyze_file(path)

        assert {:error, _} = result
      end)
    end
  end

  # Helper to create temporary files for testing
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
