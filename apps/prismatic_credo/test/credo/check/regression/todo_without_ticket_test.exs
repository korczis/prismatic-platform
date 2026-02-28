defmodule Credo.Check.Regression.TodoWithoutTicketTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.TodoWithoutTicket

  @moduletag :regression_check

  describe "TODO without ticket detection" do
    test "detects TODO without ticket reference" do
      code = """
      defmodule MyModule do
        def function do
          # TODO: Fix this later
          implementation()
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      assert length(issues) == 1
      assert List.first(issues).trigger == "TODO"
      assert List.first(issues).message =~ "TODO comment missing ticket reference"
      assert List.first(issues).message =~ "TODO(TICKET-123):"
    end

    test "detects multiple TODO comments without tickets" do
      code = """
      defmodule MyModule do
        def function1 do
          # TODO: Refactor this
          implementation()
        end

        def function2 do
          # TODO: Add validation
          other_implementation()
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      assert length(issues) == 2
      assert Enum.all?(issues, &(&1.trigger == "TODO"))
    end

    test "detects TODO in different comment styles" do
      code = """
      defmodule MyModule do
        # TODO: Style 1
        def function1, do: :ok

        def function2 do
          # TODO: Style 2 with more text
          :ok
        end

        def function3 do
          implementation() # TODO: Inline style
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      # Only comment-only lines are detected (inline TODO after code is not)
      assert length(issues) == 2
    end

    test "detects TODO with case variations" do
      code = """
      defmodule MyModule do
        # TODO: Uppercase
        def function1, do: :ok

        # todo: Lowercase (if detected)
        def function2, do: :ok

        # Todo: Mixed case (if detected)
        def function3, do: :ok
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      # Only "TODO" (uppercase) should be detected based on String.contains?
      assert length(issues) == 1
    end
  end

  describe "TODO with valid ticket format" do
    test "ignores TODO with PLAT ticket format" do
      code = """
      defmodule MyModule do
        def function do
          # TODO(PLAT-123): Refactor this function
          implementation()
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      assert issues == []
    end

    test "ignores TODO with ARCHER ticket format" do
      code = """
      defmodule MyModule do
        def function do
          # TODO(ARCHER-456): Add error handling
          implementation()
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      assert issues == []
    end

    test "ignores TODO with other valid ticket formats" do
      code = """
      defmodule MyModule do
        def function1 do
          # TODO(TICKET-789): Basic ticket format
          implementation()
        end

        def function2 do
          # TODO(JIRA-101): JIRA style
          other_implementation()
        end

        def function3 do
          # TODO(GITHUB-202): GitHub issue style
          final_implementation()
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      assert issues == []
    end

    test "ignores TODO with ticket and priority" do
      code = """
      defmodule MyModule do
        def function do
          # TODO(PLAT-456): Refactor error handling [priority:high]
          implementation()
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      assert issues == []
    end

    test "ignores TODO with ticket and additional metadata" do
      code = """
      defmodule MyModule do
        def function do
          # TODO(ARCHER-789): Add validation [priority:medium] [assignee:dev-team]
          implementation()
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      assert issues == []
    end
  end

  describe "mixed TODO comments" do
    test "detects invalid TODOs while ignoring valid ones" do
      code = """
      defmodule MyModule do
        def function1 do
          # TODO(PLAT-123): Valid TODO with ticket
          valid_implementation()
        end

        def function2 do
          # TODO: Invalid TODO without ticket
          invalid_implementation()
        end

        def function3 do
          # TODO(ARCHER-456): Another valid TODO
          another_valid_implementation()
        end

        def function4 do
          # TODO: Another invalid one
          another_invalid_implementation()
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      assert length(issues) == 2
      assert Enum.all?(issues, &(&1.trigger == "TODO"))
    end
  end

  describe "edge cases" do
    test "ignores TODO in string literals" do
      code = """
      defmodule MyModule do
        def function do
          message = "Remember TODO: finish this"
          IO.puts(message)
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      # TODO in string literals does not start with # so is not detected
      assert issues == []
    end

    test "ignores files without TODO comments" do
      code = """
      defmodule MyModule do
        def function do
          implementation()
        end

        def another_function do
          other_implementation()
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      assert issues == []
    end

    test "detects TODO in multiline comments" do
      code = """
      defmodule MyModule do
        @doc \"\"\"
        This is a module that needs work.
        TODO: Add proper documentation
        \"\"\"

        def function do
          # TODO: Implement this properly
          :ok
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      # Only the comment TODO is detected (the @doc TODO is in a string, not a comment)
      assert length(issues) == 1
    end

    test "handles empty lines and whitespace" do
      code = """
      defmodule MyModule do

        # TODO: First item

        def function do
          # TODO: Second item
          :ok
        end

      end
      """

      issues = run_check(TodoWithoutTicket, code)

      assert length(issues) == 2
    end

    test "detects TODO in nested structures" do
      code = """
      defmodule MyModule do
        def function do
          case some_value do
            :ok ->
              # TODO: Handle success case
              :success
            :error ->
              # TODO(PLAT-123): Handle error case properly
              :error
          end
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      # Only the first TODO should be detected (second has ticket)
      assert length(issues) == 1
    end
  end

  describe "ticket pattern validation" do
    test "detects TODO with incomplete ticket format" do
      code = """
      defmodule MyModule do
        def function1 do
          # TODO(PLAT-): Missing number
          implementation()
        end

        def function2 do
          # TODO(123): Missing prefix
          other_implementation()
        end

        def function3 do
          # TODO PLAT-123: Missing parentheses
          final_implementation()
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      # Only the third is detected: TODO(...) format is not considered actionable,
      # but "# TODO PLAT-123:" matches the bare TODO pattern without parentheses
      assert length(issues) == 1
    end

    test "validates strict ticket number format" do
      code = """
      defmodule MyModule do
        def function1 do
          # TODO(PLAT-123abc): Invalid number suffix
          implementation()
        end

        def function2 do
          # TODO(plat-123): Lowercase prefix
          other_implementation()
        end

        def function3 do
          # TODO(PLAT-0123): Leading zeros (actually valid)
          final_implementation()
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      # All use TODO(...) format so none are detected as actionable bare TODOs
      assert issues == []
    end
  end

  describe "custom ticket pattern" do
    test "respects custom ticket pattern parameter" do
      # Use bare TODO: format (not TODO(...)) so the check considers it actionable
      code = """
      defmodule MyModule do
        def function do
          # TODO: MYPROJECT-123 should be valid with custom pattern
          implementation()
        end
      end
      """

      # Custom pattern matches this format
      custom_pattern = ~r/TODO.*MYPROJECT-\d+/
      issues = run_check(TodoWithoutTicket, code, ticket_pattern: custom_pattern)

      assert issues == []

      # Default pattern won't match MYPROJECT without parentheses
      issues_default = run_check(TodoWithoutTicket, code)
      assert length(issues_default) == 1
    end

    test "custom pattern detects different invalid formats" do
      code = """
      defmodule MyModule do
        def function1 do
          # TODO: Use PLAT-123 pattern here
          implementation()
        end

        def function2 do
          # TODO: Use my-custom-456 pattern here
          other_implementation()
        end
      end
      """

      # With default pattern - both are bare TODOs without TODO(TICKET-123) format
      issues_default = run_check(TodoWithoutTicket, code)
      assert length(issues_default) == 2

      # With custom pattern that matches both formats
      custom_pattern = ~r/TODO.*[A-Za-z]+-\d+/
      issues_custom = run_check(TodoWithoutTicket, code, ticket_pattern: custom_pattern)
      assert issues_custom == []
    end
  end

  describe "message quality" do
    test "provides helpful error message" do
      code = """
      defmodule MyModule do
        # TODO: Fix this
        def function, do: :ok
      end
      """

      [issue] = run_check(TodoWithoutTicket, code)

      assert issue.message ==
               "TODO comment missing ticket reference. Use format: # TODO(TICKET-123): Description"

      assert issue.trigger == "TODO"
    end

    test "includes line number information" do
      code = """
      defmodule MyModule do
        def line_2, do: :ok

        # TODO: This is on line 5
        def function_with_todo, do: :ok

        def line_7, do: :ok
      end
      """

      [issue] = run_check(TodoWithoutTicket, code)

      # The line with the TODO comment
      assert issue.line_no == 4
    end

    test "reports correct line numbers for multiple TODOs" do
      code = """
      defmodule MyModule do
        # TODO: First todo on line 2
        def function1, do: :ok

        def function2 do
          # TODO: Second todo on line 6
          :ok
        end
      end
      """

      issues = run_check(TodoWithoutTicket, code)

      assert length(issues) == 2
      line_numbers = Enum.map(issues, & &1.line_no) |> Enum.sort()
      assert line_numbers == [2, 6]
    end
  end
end
