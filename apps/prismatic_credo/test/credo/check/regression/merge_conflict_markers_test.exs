defmodule Credo.Check.Regression.MergeConflictMarkersTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.MergeConflictMarkers

  @moduletag :regression_check

  describe "merge conflict marker detection" do
    test "detects <<<<<<< HEAD marker" do
      code = """
      defmodule MyModule do
        def function do
          <<<<<<< HEAD
          old_implementation()
          =======
          new_implementation()
          >>>>>>> feature-branch
        end
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      assert length(issues) == 3
      markers = Enum.map(issues, & &1.trigger)
      assert "<<<<<<<" in markers
      assert "=======" in markers
      assert ">>>>>>>" in markers
    end

    test "detects <<<<<<< marker alone" do
      code = """
      defmodule MyModule do
        <<<<<<< HEAD
        def old_function, do: :old
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      assert length(issues) == 1
      assert List.first(issues).trigger == "<<<<<<<"
      assert List.first(issues).line_no == 2
      assert List.first(issues).message =~ "Found merge conflict marker: <<<<<<<"
    end

    test "detects ======= separator marker" do
      code = """
      defmodule MyModule do
        def function do
          old_code()
          =======
          new_code()
        end
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      assert length(issues) == 1
      assert List.first(issues).trigger == "======="
      assert List.first(issues).line_no == 4
    end

    test "detects >>>>>>> end marker" do
      code = """
      defmodule MyModule do
        def function do
          new_code()
          >>>>>>> feature-branch
        end
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      assert length(issues) == 1
      assert List.first(issues).trigger == ">>>>>>>"
      assert List.first(issues).line_no == 4
    end

    test "detects multiple conflict blocks" do
      code = """
      defmodule MyModule do
        <<<<<<< HEAD
        def func1, do: :old1
        =======
        def func1, do: :new1
        >>>>>>> branch1

        <<<<<<< HEAD
        def func2, do: :old2
        =======
        def func2, do: :new2
        >>>>>>> branch2
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      # 3 markers x 2 conflicts
      assert length(issues) == 6
    end

    test "detects markers with indentation" do
      code = """
      defmodule MyModule do
        def function do
          if condition do
            <<<<<<< HEAD
            old_logic()
            =======
            new_logic()
            >>>>>>> feature
          end
        end
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      assert length(issues) == 3
      # Check that indented markers are still detected
      assert Enum.any?(issues, &(&1.line_no == 4))
      assert Enum.any?(issues, &(&1.line_no == 6))
      assert Enum.any?(issues, &(&1.line_no == 8))
    end
  end

  describe "edge cases" do
    test "ignores markers in comments" do
      code = """
      defmodule MyModule do
        # This is how a conflict marker looks: <<<<<<<
        # The separator: =======
        # And the end: >>>>>>>
        def clean_function, do: :ok
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      # Still detects them because they start with the marker
      # (Git conflict markers at start of line even in comments are problematic)
      assert length(issues) == 0
    end

    test "ignores markers inside strings" do
      code = """
      defmodule MyModule do
        def example do
          Logger.info("This is not a conflict: <<<<<<< or =======")
          "Also not a conflict: >>>>>>>"
        end
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      # These don't start the line, so they're ignored
      assert length(issues) == 0
    end

    test "handles empty lines correctly" do
      code = """
      defmodule MyModule do

        <<<<<<< HEAD
        def function, do: :old

        =======

        def function, do: :new
        >>>>>>> branch
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      assert length(issues) == 3
    end

    test "detects partial markers" do
      code = """
      defmodule MyModule do
        <<<<<<<
        def incomplete_marker, do: :problem
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      assert length(issues) == 1
      assert List.first(issues).trigger == "<<<<<<<"
    end
  end

  describe "realistic conflict scenarios" do
    test "detects typical Git merge conflict" do
      code = """
      defmodule UserController do
        def show(conn, %{"id" => id}) do
          <<<<<<< HEAD
          user = Users.get_user!(id)
          render(conn, "show.html", user: user)
          =======
          user = Accounts.get_user!(id)
          render(conn, "show.json", user: user)
          >>>>>>> api-changes
        end
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      assert length(issues) == 3

      # Verify each marker type is found
      triggers = Enum.map(issues, & &1.trigger) |> Enum.sort()
      assert triggers == ["<<<<<<<", "=======", ">>>>>>>"]
    end

    test "handles complex nested conflicts" do
      code = """
      defmodule Complex do
        <<<<<<< HEAD
        def process(data) when is_map(data) do
          <<<<<<< HEAD
          old_nested_processing(data)
          =======
          new_nested_processing(data)
          >>>>>>> nested-feature
        end
        =======
        def process(data) when is_list(data) do
          list_processing(data)
        end
        >>>>>>> list-support
      end
      """

      issues = run_check(MergeConflictMarkers, code)

      # Should detect all 6 conflict markers (including nested ones)
      assert length(issues) == 6
    end
  end

  describe "message quality" do
    test "provides clear error message with marker type" do
      code = """
      defmodule Test do
        <<<<<<< HEAD
        :old
      end
      """

      [issue] = run_check(MergeConflictMarkers, code)

      assert issue.message == "Found merge conflict marker: <<<<<<<"
      assert issue.trigger == "<<<<<<<"
      assert issue.line_no == 2
    end

    test "different markers have appropriate messages" do
      code = """
      <<<<<<< HEAD
      old
      =======
      new
      >>>>>>> branch
      """

      issues = run_check(MergeConflictMarkers, code)

      messages = Enum.map(issues, & &1.message) |> Enum.sort()

      expected = [
        "Found merge conflict marker: <<<<<<<",
        "Found merge conflict marker: =======",
        "Found merge conflict marker: >>>>>>>"
      ]

      assert messages == expected
    end
  end
end
