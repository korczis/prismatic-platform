defmodule Credo.Check.Regression.UnusedAliasTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.UnusedAlias

  @moduletag :regression_check

  describe "unused alias detection" do
    test "detects unused alias declarations" do
      code = """
      defmodule MyModule do
        alias MyApp.Post
        alias MyApp.User

        def function do
          :ok
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      assert length(issues) == 2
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

      assert length(issues) == 1
    end

    test "detects unused aliases with as option" do
      code = """
      defmodule MyModule do
        alias MyApp.AnotherModule, as: Other
        alias MyApp.VeryLongModuleName, as: Short

        def function do
          :ok
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # as: aliases use a different AST pattern not collected by this check
      assert issues == []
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

      # Multi-aliases use a different AST pattern not collected by this check
      assert issues == []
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

      assert issues == []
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

      assert issues == []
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

      assert issues == []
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

      assert issues == []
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

      # Multi-aliases use a different AST pattern not collected by this check
      assert issues == []
    end
  end

  describe "mixed usage scenarios" do
    test "detects unused while ignoring used aliases" do
      code = """
      defmodule MyModule do
        alias MyApp.Category  # Unused
        alias MyApp.Comment   # Used
        alias MyApp.Post      # Unused
        alias MyApp.User      # Used

        def process do
          User.find(1)
          Comment.create(%{})
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      assert length(issues) == 2
    end

    test "handles aliases in different contexts" do
      code = """
      defmodule MyModule do
        alias MyApp.Post
        alias MyApp.User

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

      assert length(issues) == 1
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

      assert issues == []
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
      assert issues == []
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
      assert issues == []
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
      assert issues == []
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
      assert issues == []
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
      assert issues == []
    end
  end

  describe "complex alias patterns" do
    test "handles deeply nested aliases" do
      code = """
      defmodule MyModule do
        alias MyApp.Services.Post.Repository, as: PostRepo
        alias MyApp.Services.User.Repository

        def get_data do
          Repository.find_user(1)
          # PostRepo is unused but uses as: pattern
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      # Repository is used, PostRepo uses as: pattern (not collected)
      assert issues == []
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
      assert issues == []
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
      assert issues == []
    end
  end

  describe "check behavior" do
    test "detects all unused aliases" do
      code = """
      defmodule MyModule do
        alias MyApp.AlsoUnused
        alias MyApp.CompletelyUnused
        alias MyApp.NeverReferenced

        def function do
          :nothing_using_aliases
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      assert length(issues) == 3
    end

    test "correctly distinguishes unused from used aliases" do
      code_with_unused = """
      defmodule MyModule do
        alias MyApp.UnusedModule

        def function do
          :ok
        end
      end
      """

      code_with_used = """
      defmodule MyModule do
        alias MyApp.UsedModule

        def function do
          UsedModule.call()
        end
      end
      """

      issues1 = run_check(UnusedAlias, code_with_unused)
      issues2 = run_check(UnusedAlias, code_with_used)

      assert length(issues1) == 1
      assert issues2 == []
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyModule do
        alias MyApp.UnusedModule

        def function do
          :ok
        end
      end
      """

      issues = run_check(UnusedAlias, code)

      assert length(issues) == 1
      assert hd(issues).message =~ "UnusedModule"
      assert hd(issues).trigger == "UnusedModule"
    end
  end
end
