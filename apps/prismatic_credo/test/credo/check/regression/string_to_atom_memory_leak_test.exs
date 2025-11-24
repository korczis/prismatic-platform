defmodule Credo.Check.Regression.StringToAtomMemoryLeakTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.StringToAtomMemoryLeak

  @moduletag :regression_check

  describe "String.to_atom/1 detection" do
    test "detects unsafe String.to_atom usage" do
      code = """
      defmodule MyModule do
        def process_event(name) do
          String.to_atom(name)
        end
      end
      """

      issues = run_check(StringToAtomMemoryLeak, code)

      assert length(issues) == 1
      assert List.first(issues).trigger == "String.to_atom"
      assert List.first(issues).message =~ "unbounded atoms"
    end

    test "detects multiple String.to_atom calls" do
      code = """
      defmodule MyModule do
        def foo(a), do: String.to_atom(a)
        def bar(b), do: String.to_atom(b)
      end
      """

      issues = run_check(StringToAtomMemoryLeak, code)
      assert length(issues) == 2
    end
  end

  describe "whitelisted locations" do
    test "allows String.to_atom in config files" do
      code = """
      config :my_app, :setting, String.to_atom("value")
      """

      source = create_source_with_path(code, "config/config.exs")
      issues = StringToAtomMemoryLeak.run(source)

      assert length(issues) == 0
    end

    test "allows String.to_atom in test support" do
      code = """
      defmodule TestHelper do
        def create_atom(name), do: String.to_atom(name)
      end
      """

      source = create_source_with_path(code, "test/support/helpers.ex")
      issues = StringToAtomMemoryLeak.run(source)

      assert length(issues) == 0
    end

    test "allows String.to_atom in migrations" do
      code = """
      defmodule MyMigration do
        def change do
          field = String.to_atom("field_name")
        end
      end
      """

      source = create_source_with_path(code, "priv/repo/migrations/20250101_migration.exs")
      issues = StringToAtomMemoryLeak.run(source)

      assert length(issues) == 0
    end

    test "detects String.to_atom in production code" do
      code = """
      defmodule MyLib do
        def process(name), do: String.to_atom(name)
      end
      """

      source = create_source_with_path(code, "lib/my_lib.ex")
      issues = StringToAtomMemoryLeak.run(source)

      assert length(issues) == 1
    end
  end

  describe "custom whitelist configuration" do
    test "respects custom whitelist_files parameter" do
      code = """
      defmodule Special do
        def convert(s), do: String.to_atom(s)
      end
      """

      source = create_source_with_path(code, "lib/special/allowed.ex")
      issues = StringToAtomMemoryLeak.run(source, whitelist_files: ["lib/special/"])

      assert length(issues) == 0
    end
  end

  describe "edge cases" do
    test "ignores String.to_atom in comments" do
      code = """
      defmodule MyModule do
        # Never use String.to_atom(user_input)
        def safe_method, do: :ok
      end
      """

      refute_issue(StringToAtomMemoryLeak, code)
    end

    test "ignores String.to_atom in strings" do
      code = ~S"""
      defmodule MyModule do
        def warning do
          Logger.warn("Avoid String.to_atom(input)")
        end
      end
      """

      refute_issue(StringToAtomMemoryLeak, code)
    end
  end

  describe "message quality" do
    test "suggests String.to_existing_atom alternative" do
      code = """
      defmodule MyModule do
        def convert(s), do: String.to_atom(s)
      end
      """

      [issue] = run_check(StringToAtomMemoryLeak, code)

      assert issue.message =~ "String.to_existing_atom"
      assert issue.message =~ "whitelist"
    end
  end
end
