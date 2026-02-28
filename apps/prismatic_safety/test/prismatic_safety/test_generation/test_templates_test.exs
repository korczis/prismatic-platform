defmodule PrismaticSafety.TestGeneration.TestTemplatesTest do
  @moduledoc """
  Tests for TestTemplates - test template generation.
  """

  use ExUnit.Case, async: true

  alias PrismaticSafety.TestGeneration.TestTemplates

  describe "unit_test_template/5" do
    test "generates valid ExUnit module structure" do
      code =
        TestTemplates.unit_test_template(
          MyApp.Calculator,
          :add,
          2,
          nil,
          async: true
        )

      assert code =~ "defmodule MyApp.Calculator.AddTest"
      assert code =~ "use ExUnit.Case, async: true"
      assert code =~ "alias MyApp.Calculator"
      assert code =~ "describe \"add/2\""
    end

    test "generates test with spec-based assertions" do
      spec = %{
        params: [
          %{type: :integer, params: [], raw: "integer()"},
          %{type: :integer, params: [], raw: "integer()"}
        ],
        return: %{type: :integer, params: [], raw: "integer()"}
      }

      code =
        TestTemplates.unit_test_template(
          Calculator,
          :add,
          2,
          spec,
          edge_cases: true
        )

      assert code =~ "test \""
      assert code =~ "result = Calculator.add("
      assert code =~ "assert"
    end

    test "includes edge cases when enabled" do
      spec = %{
        params: [%{type: :binary, params: [], raw: "binary()"}],
        return: %{type: :binary, params: [], raw: "binary()"}
      }

      code =
        TestTemplates.unit_test_template(
          StringUtils,
          :process,
          1,
          spec,
          edge_cases: true
        )

      # Should include edge case tests for binary type
      assert code =~ "test \""
    end

    test "generates async: false when specified" do
      code =
        TestTemplates.unit_test_template(
          MyModule,
          :func,
          0,
          nil,
          async: false
        )

      refute code =~ "async: true"
    end
  end

  describe "property_test_template/4" do
    test "generates property test with StreamData" do
      spec = %{
        params: [%{type: :integer, params: [], raw: "integer()"}],
        return: %{type: :integer, params: [], raw: "integer()"}
      }

      code = TestTemplates.property_test_template(Calculator, :double, 1, spec)

      assert code =~ "use ExUnitProperties"
      assert code =~ "property \""
      assert code =~ "check all("
    end

    test "generates appropriate generators for types" do
      spec = %{
        params: [
          %{type: :binary, params: [], raw: "binary()"},
          %{type: :integer, params: [], raw: "integer()"}
        ],
        return: %{type: :binary, params: [], raw: "binary()"}
      }

      code = TestTemplates.property_test_template(Formatter, :format, 2, spec)

      assert code =~ "binary()"
      assert code =~ "integer()"
    end

    test "includes function-specific properties based on name" do
      spec = %{
        params: [%{type: :binary, params: [], raw: "binary()"}],
        return: %{type: :binary, params: [], raw: "binary()"}
      }

      code = TestTemplates.property_test_template(StringUtils, :encode_value, 1, spec)

      # Should detect encode naming pattern
      assert code =~ "property \""
    end
  end

  describe "integration_test_template/3" do
    test "generates integration test structure" do
      code = TestTemplates.integration_test_template(MyModule, [DepA, DepB], [])

      assert code =~ "IntegrationTest"
      assert code =~ "use ExUnit.Case, async: false"
      assert code =~ "setup do"
      assert code =~ "on_exit"
      assert code =~ "@tag :integration"
    end

    test "includes dependency aliases" do
      code = TestTemplates.integration_test_template(MyModule, [DepA, DepB], [])

      assert code =~ "alias DepA"
      assert code =~ "alias DepB"
    end

    test "works with empty dependencies" do
      code = TestTemplates.integration_test_template(MyModule, [], [])

      assert code =~ "IntegrationTest"
      refute code =~ "alias Dep"
    end
  end

  describe "contract_test_template/3" do
    test "generates contract test for behaviour" do
      callbacks = [
        %{name: :init, arity: 1, spec: nil},
        %{name: :handle_call, arity: 3, spec: nil}
      ]

      code = TestTemplates.contract_test_template(MyServer, GenServer, callbacks)

      assert code =~ "ContractTest"
      assert code =~ "GenServer contract"
      assert code =~ "implements init/1"
      assert code =~ "implements handle_call/3"
      assert code =~ "function_exported?"
    end
  end

  describe "test_file_header/2" do
    test "generates standard header" do
      header = TestTemplates.test_file_header(MyModule)

      assert header =~ "defmodule MyModuleTest"
      assert header =~ "use ExUnit.Case"
      assert header =~ "alias MyModule"
    end

    test "includes ExUnitProperties when property tests enabled" do
      header = TestTemplates.test_file_header(MyModule, property_tests: true)

      assert header =~ "use ExUnitProperties"
    end

    test "respects async setting" do
      async_header = TestTemplates.test_file_header(MyModule, async: true)
      sync_header = TestTemplates.test_file_header(MyModule, async: false)

      assert async_header =~ "async: true"
      refute sync_header =~ "async: true"
    end
  end

  describe "doctest_template/1" do
    test "generates doctest line" do
      doctest = TestTemplates.doctest_template(Calculator)

      assert doctest =~ "doctest Calculator"
    end
  end

  describe "generated code validity" do
    test "unit test compiles as valid Elixir" do
      code =
        TestTemplates.unit_test_template(
          Calculator,
          :add,
          2,
          nil
        )

      # Should parse without errors
      assert {:ok, _} = Code.string_to_quoted(code)
    end

    test "property test compiles as valid Elixir" do
      spec = %{
        params: [%{type: :integer, params: [], raw: "integer()"}],
        return: %{type: :integer, params: [], raw: "integer()"}
      }

      code = TestTemplates.property_test_template(Calculator, :double, 1, spec)

      assert {:ok, _} = Code.string_to_quoted(code)
    end

    test "integration test compiles as valid Elixir" do
      code = TestTemplates.integration_test_template(MyModule, [], [])

      assert {:ok, _} = Code.string_to_quoted(code)
    end

    test "contract test compiles as valid Elixir" do
      callbacks = [%{name: :callback, arity: 1, spec: nil}]
      code = TestTemplates.contract_test_template(MyModule, Behaviour, callbacks)

      assert {:ok, _} = Code.string_to_quoted(code)
    end
  end
end
