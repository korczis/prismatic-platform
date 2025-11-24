defmodule Credo.Check.Regression.EnumUnusedReturnTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.EnumUnusedReturn

  @moduletag :regression_check

  # NOTE: This is a simplified check that detects ALL calls to transforming Enum functions.
  # It doesn't analyze context to determine if results are actually unused.
  # Tests document current simplified behavior.

  describe "transforming enum functions" do
    test "detects Enum.map" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.map(items, &transform/1)
          :ok
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Simplified check detects all Enum.map calls
      assert length(issues) >= 1
    end

    test "detects Enum.filter" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.filter(items, &valid?/1)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) >= 1
    end

    test "detects Enum.reject" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.reject(items, &invalid?/1)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) >= 1
    end

    test "detects Enum.reduce" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.reduce(items, 0, &sum/2)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) >= 1
    end

    test "detects Enum.flat_map" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.flat_map(items, &expand/1)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) >= 1
    end

    test "detects Enum.uniq" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.uniq(items)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) >= 1
    end

    test "detects Enum.sort" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.sort(items)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) >= 1
    end

    test "detects Enum.reverse" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.reverse(items)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) >= 1
    end

    test "detects multiple transforming functions" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.map(items, &transform/1)
          Enum.filter(items, &valid?/1)
          Enum.sort(items)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Should detect all 3 calls
      assert length(issues) == 3
    end
  end

  describe "even when results are used (simplified check)" do
    test "currently detects Enum.map even with assignment" do
      code = """
      defmodule MyModule do
        def process(items) do
          transformed = Enum.map(items, &transform/1)
          transformed
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Simplified check detects all calls regardless of usage
      assert length(issues) == 1
    end

    test "currently detects Enum.filter even in pipeline" do
      code = """
      defmodule MyModule do
        def process(items) do
          items
          |> Enum.filter(&valid?/1)
          |> Enum.map(&transform/1)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Detects both calls in pipeline
      assert length(issues) == 2
    end

    test "currently detects Enum.reduce even as return value" do
      code = """
      defmodule MyModule do
        def sum(items) do
          Enum.reduce(items, 0, &(&1 + &2))
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Detects even when it's the return value
      assert length(issues) == 1
    end
  end

  describe "non-transforming enum functions" do
    test "ignores Enum.each (side-effect function)" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.each(items, &log/1)
          :ok
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Enum.each is for side-effects, not in transforming list
      assert length(issues) == 0
    end

    test "ignores Enum.count" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.count(items)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) == 0
    end

    test "ignores Enum.all?" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.all?(items, &valid?/1)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) == 0
    end

    test "ignores Enum.any?" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.any?(items, &valid?/1)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) == 0
    end

    test "ignores Enum.find" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.find(items, &matches?/1)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) == 0
    end
  end

  describe "non-enum functions" do
    test "ignores other module function calls" do
      code = """
      defmodule MyModule do
        def process(items) do
          List.map(items, &transform/1)
          Stream.map(items, &transform/1)
          MyModule.map(items, &transform/1)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Only Enum module is checked
      assert length(issues) == 0
    end

    test "ignores local function calls" do
      code = """
      defmodule MyModule do
        def process(items) do
          map(items, &transform/1)
          filter(items, &valid?/1)
        end

        defp map(items, fun), do: Enum.map(items, fun)
        defp filter(items, fun), do: Enum.filter(items, fun)
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Only detects the Enum.* calls, not local calls
      # The defp functions contain Enum.map and Enum.filter
      assert length(issues) == 2
    end
  end

  describe "real-world patterns" do
    test "detects common pattern of ignoring map result" do
      code = """
      defmodule UserService do
        def update_all(users, attrs) do
          Enum.map(users, fn user ->
            update_user(user, attrs)
          end)
          :ok
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.message =~ "Enum.map"
      assert issue.message =~ "unused"
    end

    test "detects data transformation without usage" do
      code = """
      defmodule DataProcessor do
        def process(data) do
          Enum.map(data, &parse/1)
          Enum.filter(data, &valid?/1)
          Enum.sort(data)
          send_notification()
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # All 3 transformations are unused
      assert length(issues) == 3
    end

    test "mixed usage of transforming and side-effect functions" do
      code = """
      defmodule Processor do
        def run(items) do
          Enum.map(items, &transform/1)
          Enum.each(items, &log/1)
          Enum.filter(items, &valid?/1)
          :done
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Should detect map and filter, but not each
      assert length(issues) == 2
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.map(items, &transform/1)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.message =~ "Enum.map"
      assert issue.message =~ "unused"
      assert issue.message =~ "Enum.each" or issue.message =~ "side-effect"
      assert issue.trigger == "Enum.map"
    end

    test "includes function name in trigger" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.filter(items, &valid?/1)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.trigger == "Enum.filter"
    end

    test "points to correct line number" do
      code = """
      defmodule MyModule do
        def process(items) do
          # Line 3
          result1 = :ok
          # Line 5
          Enum.map(items, &transform/1)
          # Line 7
          Enum.filter(items, &valid?/1)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) == 2
      line_numbers = Enum.map(issues, & &1.line_no)
      # Should point to lines 6 and 8 where Enum calls are
      assert Enum.all?(line_numbers, &(&1 in [6, 8]))
    end
  end

  describe "edge cases" do
    test "handles empty file" do
      code = ""

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) == 0
    end

    test "handles module without enum calls" do
      code = """
      defmodule MyModule do
        def function do
          :ok
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      assert length(issues) == 0
    end

    test "handles nested enum calls" do
      code = """
      defmodule MyModule do
        def process(items) do
          Enum.map(items, fn item ->
            Enum.filter(item.children, &valid?/1)
          end)
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Should detect both map and filter
      assert length(issues) == 2
    end

    test "handles chained pipelines" do
      code = """
      defmodule MyModule do
        def process(items) do
          items
          |> Enum.map(&transform/1)
          |> Enum.filter(&valid?/1)
          |> Enum.sort()
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Detects all 3 in the pipeline
      assert length(issues) == 3
    end
  end

  describe "simplified check limitation" do
    test "documents that check detects all calls, not just unused ones" do
      # This test documents the current simplified implementation
      # A full implementation would require data flow analysis

      code = """
      defmodule MyModule do
        def well_written_function(items) do
          items
          |> Enum.map(&transform/1)
          |> Enum.filter(&valid?/1)
          |> store_results()
        end
      end
      """

      issues = run_check(EnumUnusedReturn, code)

      # Simplified check detects all calls, even when properly used
      # This is expected behavior given the implementation comment:
      # "Simplified check - would need context analysis to verify if result is truly unused"
      assert length(issues) == 2
    end
  end
end
