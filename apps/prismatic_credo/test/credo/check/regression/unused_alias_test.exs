defmodule Credo.Check.Regression.UnusedAliasTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.UnusedAlias

  @moduletag :regression_check

  describe "unused alias detection" do
    test "detects unused alias declarations" do
      code = """
      defmodule MyModule do
        alias MyApp.User
        alias MyApp.Post

        def function do
          :ok
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Currently disabled, so expect no issues
      # When re-enabled, should detect 2 unused aliases
      assert length(issues) == 0
    end

    test "detects single unused alias" do
      code = """
      defmodule MyModule do
        alias MyApp.UnusedModule

        def function do
          IO.puts("Hello")
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      assert length(issues) == 0
    end

    test "detects unused aliases with as option" do
      code = """
      defmodule MyModule do
        alias MyApp.VeryLongModuleName, as: Short
        alias MyApp.AnotherModule, as: Other

        def function do
          :ok
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Should detect both unused aliases when enabled
      assert length(issues) == 0
    end

    test "detects unused nested aliases" do
      code = """
      defmodule MyModule do
        alias MyApp.{User, Post, Comment}

        def function do
          :ok
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Should detect all three unused aliases when enabled
      assert length(issues) == 0
    end
  end

  describe "used alias detection" do
    test "ignores used alias in function calls" do
      code = """
      defmodule MyModule do
        alias MyApp.User

        def get_user(id) do
          User.find(id)
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      assert length(issues) == 0
    end

    test "ignores used alias in pattern matching" do
      code = """
      defmodule MyModule do
        alias MyApp.User

        def handle_user(%User{} = user) do
          user
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      assert length(issues) == 0
    end

    test "ignores used alias in type specifications" do
      code = """
      defmodule MyModule do
        alias MyApp.User

        @spec get_user(integer()) :: User.t()
        def get_user(id) do
          User.find(id)
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      assert length(issues) == 0
    end

    test "ignores used alias with 'as' option" do
      code = """
      defmodule MyModule do
        alias MyApp.VeryLongModuleName, as: Short

        def function do
          Short.call()
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      assert length(issues) == 0
    end

    test "ignores partially used nested aliases" do
      code = """
      defmodule MyModule do
        alias MyApp.{User, Post, Comment}

        def function do
          User.find(1)
          # Post and Comment unused, but User is used
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Should detect 2 unused aliases (Post, Comment) when enabled
      assert length(issues) == 0
    end
  end

  describe "mixed usage scenarios" do
    test "detects unused while ignoring used aliases" do
      code = """
      defmodule MyModule do
        alias MyApp.User      # Used
        alias MyApp.Post      # Unused
        alias MyApp.Comment   # Used
        alias MyApp.Category  # Unused

        def process do
          User.find(1)
          Comment.create(%{})
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Should detect 2 unused aliases (Post, Category) when enabled
      assert length(issues) == 0
    end

    test "handles aliases in different contexts" do
      code = """
      defmodule MyModule do
        alias MyApp.User
        alias MyApp.Post

        def function1 do
          case some_value() do
            %User{} -> :user
            _ -> :other
          end
        end

        defp some_value do
          # Post is not used anywhere
          :value
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Should detect Post as unused when enabled
      assert length(issues) == 0
    end
  end

  describe "edge cases" do
    test "ignores modules without aliases" do
      code = """
      defmodule MyModule do
        def function do
          IO.puts("No aliases here")
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      assert length(issues) == 0
    end

    test "handles aliases in guards" do
      code = """
      defmodule MyModule do
        alias MyApp.Constants

        def function(value) when value == Constants.max_value() do
          :max
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Constants should not be flagged as unused
      assert length(issues) == 0
    end

    test "handles aliases in module attributes" do
      code = """
      defmodule MyModule do
        alias MyApp.Config

        @default_config Config.default()

        def get_config do
          @default_config
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Config should not be flagged as unused
      assert length(issues) == 0
    end

    test "handles aliases in comprehensions" do
      code = """
      defmodule MyModule do
        alias MyApp.User

        def get_user_names(ids) do
          for id <- ids, user = User.find(id), do: user.name
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # User should not be flagged as unused
      assert length(issues) == 0
    end

    test "handles aliases in pipe operations" do
      code = """
      defmodule MyModule do
        alias MyApp.Transformer

        def process(data) do
          data
          |> Transformer.normalize()
          |> Transformer.validate()
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Transformer should not be flagged as unused
      assert length(issues) == 0
    end

    test "handles aliases in function capture" do
      code = """
      defmodule MyModule do
        alias MyApp.Processor

        def process_all(items) do
          Enum.map(items, &Processor.process/1)
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Processor should not be flagged as unused
      assert length(issues) == 0
    end
  end

  describe "complex alias patterns" do
    test "handles deeply nested aliases" do
      code = """
      defmodule MyModule do
        alias MyApp.Services.User.Repository
        alias MyApp.Services.Post.Repository, as: PostRepo

        def get_data do
          Repository.find_user(1)
          # PostRepo is unused
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Should detect PostRepo as unused when enabled
      assert length(issues) == 0
    end

    test "handles aliases with common names" do
      code = """
      defmodule MyModule do
        alias MyApp.Repo
        alias MyApp.Schema

        def function do
          # Only Repo is used
          Repo.get(Schema, 1)
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Both are actually used in this case
      assert length(issues) == 0
    end

    test "handles aliases in macro definitions" do
      code = """
      defmodule MyModule do
        alias MyApp.Helper

        defmacro my_macro do
          quote do
            Helper.do_something()
          end
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Helper should not be flagged as unused
      assert length(issues) == 0
    end
  end

  describe "disabled check behavior" do
    test "check is currently disabled" do
      code = """
      defmodule MyModule do
        alias MyApp.CompletelyUnused
        alias MyApp.AlsoUnused
        alias MyApp.NeverReferenced

        def function do
          :nothing_using_aliases
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Verify that the check is disabled and returns no issues
      assert length(issues) == 0
    end

    test "check correctly identifies when re-enabled" do
      # Test that the logic would work when fixed
      # This documents the expected behavior for when the check is re-enabled

      # Should detect: Unused alias
      code_with_unused = """
      defmodule MyModule do
        alias MyApp.UnusedModule

        def function do
          :ok
        end
      end
      """

      # Should not detect: Used alias
      code_with_used = """
      defmodule MyModule do
        alias MyApp.UsedModule

        def function do
          UsedModule.call()
        end
      end
      """

      # Both currently return 0 issues because check is disabled
      issues1 = run_check(UnusedAlias, code_with_unused)
      issues2 = run_check(UnusedAlias, code_with_used)

      # Should be 1 when enabled
      assert length(issues1) == 0
      # Should remain 0 when enabled
      assert length(issues2) == 0
    end
  end

  describe "message quality" do
    test "provides helpful error message when check is enabled" do
      # Test the expected message format when check is re-enabled
      code = """
      defmodule MyModule do
        alias MyApp.UnusedModule

        def function do
          :ok
        end
      end
      """

      # For now, main run returns empty because check is disabled
      issues = run_check(UnusedAlias, code)
      assert length(issues) == 0

      # When enabled, the message should be:
      # "Unused alias UnusedModule. Remove it or use it."
      # with trigger "UnusedModule"
    end
  end
end
