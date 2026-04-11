defmodule Credo.Check.Regression.SuggestUnusedVariablePrefixTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.SuggestUnusedVariablePrefix

  @moduletag :regression_check

  describe "AST walker identifies used variables" do
    test "does not flag variable used in body" do
      code = """
      defmodule MyModule do
        def foo(name) do
          String.upcase(name)
        end
      end
      """

      issues = run_check(SuggestUnusedVariablePrefix, code)
      assert issues == []
    end

    test "does not flag variable used in multi-line body" do
      code = """
      defmodule MyModule do
        def foo(value) do
          x = value + 1
          x * 2
        end
      end
      """

      issues = run_check(SuggestUnusedVariablePrefix, code)
      assert issues == []
    end

    test "does not flag variable used in pipe" do
      code = """
      defmodule MyModule do
        def foo(list) do
          list
          |> Enum.map(& &1 * 2)
          |> Enum.sum()
        end
      end
      """

      issues = run_check(SuggestUnusedVariablePrefix, code)
      assert issues == []
    end
  end

  describe "allowlisted variables" do
    test "does not flag conn even when unused" do
      code = """
      defmodule MyController do
        def index(conn, _params) do
          :ok
        end
      end
      """

      issues = run_check(SuggestUnusedVariablePrefix, code)
      assert issues == []
    end

    test "does not flag assigns (HEEx implicit use)" do
      code = """
      defmodule MyComponent do
        def render(assigns) do
          :template
        end
      end
      """

      issues = run_check(SuggestUnusedVariablePrefix, code)
      assert issues == []
    end

    test "does not flag socket (LiveView implicit use)" do
      code = """
      defmodule MyLive do
        def handle_event(_event, _params, socket) do
          :ok
        end
      end
      """

      issues = run_check(SuggestUnusedVariablePrefix, code)
      assert issues == []
    end
  end

  describe "default argument function heads" do
    test "does not flag parameters in bare function head with default arg" do
      code = """
      defmodule MyModule do
        def foo(name, attrs \\\\ %{}) do
          name
          |> String.upcase()
          |> Map.put(attrs, :key)
        end
      end
      """

      issues = run_check(SuggestUnusedVariablePrefix, code)
      assert issues == []
    end
  end
end
