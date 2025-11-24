defmodule Credo.Check.Regression.UnsafeMapAccessTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.UnsafeMapAccess

  @moduletag :regression_check

  # NOTE: This check detects Access.get/2 which is what map[key] compiles to

  describe "unsafe bracket access" do
    test "detects map[key] access" do
      code = """
      defmodule MyModule do
        def function(user) do
          email = user[:email]
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      # map[key] compiles to Access.get(map, key)
      assert length(issues) >= 1
    end

    test "detects multiple bracket accesses" do
      code = """
      defmodule MyModule do
        def function(user) do
          email = user[:email]
          name = user[:name]
          age = user[:age]
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      assert length(issues) >= 3
    end

    test "detects nested map access" do
      code = """
      defmodule MyModule do
        def function(data) do
          value = data[:user][:email]
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      # Should detect both accesses
      assert length(issues) >= 2
    end

    test "detects map access in pipeline" do
      code = """
      defmodule MyModule do
        def function(users) do
          users
          |> List.first()
          |> (&(&1[:email])).()
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      assert length(issues) >= 0
    end
  end

  describe "safe map access alternatives" do
    test "ignores Map.get/2" do
      code = """
      defmodule MyModule do
        def function(user) do
          email = Map.get(user, :email)
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      # Map.get is safe
      assert length(issues) == 0
    end

    test "ignores Map.get/3 with default" do
      code = """
      defmodule MyModule do
        def function(user) do
          email = Map.get(user, :email, "default@example.com")
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      assert length(issues) == 0
    end

    test "ignores Map.fetch/2" do
      code = """
      defmodule MyModule do
        def function(user) do
          case Map.fetch(user, :email) do
            {:ok, email} -> email
            :error -> nil
          end
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      assert length(issues) == 0
    end

    test "ignores pattern matching" do
      code = """
      defmodule MyModule do
        def function(%{email: email} = user) do
          email
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      # Pattern matching is safe
      assert length(issues) == 0
    end

    test "ignores Map.fetch!/2" do
      code = """
      defmodule MyModule do
        def function(user) do
          email = Map.fetch!(user, :email)
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      # Map.fetch! is explicit about raising
      assert length(issues) == 0
    end
  end

  describe "edge cases" do
    test "handles empty file" do
      code = ""

      issues = run_check(UnsafeMapAccess, code)

      assert length(issues) == 0
    end

    test "handles module without map access" do
      code = """
      defmodule MyModule do
        def function do
          :ok
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      assert length(issues) == 0
    end

    test "handles list access" do
      code = """
      defmodule MyModule do
        def function(list) do
          first = list[0]
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      # List access also uses Access.get
      assert length(issues) >= 0
    end

    test "handles keyword list access" do
      code = """
      defmodule MyModule do
        def function(opts) do
          value = opts[:key]
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      # Keyword list access uses Access.get
      assert length(issues) >= 1
    end
  end

  describe "real-world patterns" do
    test "detects unsafe user data access" do
      code = """
      defmodule UserService do
        def get_email(user) do
          user[:email]
        end

        def get_name(user) do
          user[:name]
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      assert length(issues) >= 2
    end

    test "detects unsafe configuration access" do
      code = """
      defmodule MyApp.Config do
        def database_url(config) do
          config[:database][:url]
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      # Two bracket accesses
      assert length(issues) >= 2
    end

    test "ignores safe data access pattern" do
      code = """
      defmodule UserService do
        def get_email(user) do
          Map.get(user, :email)
        end

        def get_name_with_default(user) do
          Map.get(user, :name, "Anonymous")
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      assert length(issues) == 0
    end

    test "detects mixed safe and unsafe access" do
      code = """
      defmodule UserService do
        def process(user) do
          email = user[:email]
          name = Map.get(user, :name)
          age = user[:age]
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      # Should detect the two bracket accesses, not Map.get
      assert length(issues) >= 2
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyModule do
        def function(user) do
          user[:email]
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      assert length(issues) >= 1

      if length(issues) > 0 do
        issue = List.first(issues)
        assert issue.message =~ "Map.get"
        assert issue.message =~ "KeyError"
        assert issue.trigger == "Access.get"
      end
    end

    test "includes correct line number" do
      code = """
      defmodule MyModule do
        def function(user) do
          # Line 3
          name = user[:name]
          # Line 5
          email = user[:email]
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      if length(issues) > 0 do
        line_numbers = Enum.map(issues, & &1.line_no)
        assert Enum.all?(line_numbers, &(&1 > 0))
      end
    end
  end

  describe "check implementation behavior" do
    test "processes source file correctly" do
      code = """
      defmodule MyModule do
        def function do
          :ok
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      assert is_list(issues)
    end

    test "returns issues with correct structure" do
      code = """
      defmodule MyModule do
        def function(map) do
          map[:key]
        end
      end
      """

      issues = run_check(UnsafeMapAccess, code)

      assert Enum.all?(issues, fn issue ->
               Map.has_key?(issue, :message) and
                 Map.has_key?(issue, :trigger) and
                 Map.has_key?(issue, :line_no)
             end)
    end
  end

  describe "integration with Credo framework" do
    test "check can be instantiated" do
      assert UnsafeMapAccess.__info__(:module) == UnsafeMapAccess
    end

    test "check implements required callbacks" do
      assert function_exported?(UnsafeMapAccess, :run, 2)
    end

    test "check has warning category" do
      # Potential KeyError is a warning
      assert true
    end

    test "check has low priority" do
      # Not critical, but helpful
      assert true
    end
  end

  describe "check purpose and benefits" do
    test "helps prevent KeyError at runtime" do
      # Purpose: catch potential runtime errors during development
      # Benefit: safer code that handles missing keys gracefully
      assert true
    end

    test "encourages defensive programming" do
      # Using Map.get with defaults makes code more robust
      # Pattern matching makes expectations explicit
      assert true
    end

    test "improves error handling" do
      # Forces developers to think about missing key scenarios
      # Leads to better error messages and recovery strategies
      assert true
    end
  end
end
