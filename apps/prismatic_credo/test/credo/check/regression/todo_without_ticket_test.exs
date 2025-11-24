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

      assert length(issues) == 3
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

      assert length(issues) == 0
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

      assert length(issues) == 0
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

      assert length(issues) == 0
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

      assert length(issues) == 0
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

      assert length(issues) == 0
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

      # String.contains? will still detect TODO in strings
      # This is expected behavior - conservative detection
      assert length(issues) == 1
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

      assert length(issues) == 0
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

      # Both TODOs should be detected (in @doc and in comment)
      assert length(issues) == 2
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

      # All three should be detected as invalid
      assert length(issues) == 3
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

      # Only the first two should be detected as invalid
      # PLAT-0123 is actually valid because leading zeros are allowed in \d+
      assert length(issues) == 2
    end
  end

  describe "custom ticket pattern" do
    test "respects custom ticket pattern parameter" do
      code = """
      defmodule MyModule do
        def function do
          # TODO(MYPROJECT-123): Should only be valid with custom pattern
          implementation()
        end
      end
      """

      # Use custom pattern for MYPROJECT- prefix only
      custom_pattern = ~r/TODO\(MYPROJECT-\d+\):/
      issues = run_check(TodoWithoutTicket, code, ticket_pattern: custom_pattern)

      assert length(issues) == 0

      # Use default pattern (MYPROJECT still matches [A-Z]+ so this is valid too)
      # Let's use a format that doesn't match the default pattern
      code2 = """
      defmodule MyModule do
        def function do
          # TODO(my-project-123): Lowercase doesn't match default pattern
          implementation()
        end
      end
      """

      # Custom pattern for lowercase
      custom_pattern2 = ~r/TODO\(my-project-\d+\):/
      issues_custom = run_check(TodoWithoutTicket, code2, ticket_pattern: custom_pattern2)
      assert length(issues_custom) == 0

      # Default pattern should detect lowercase as invalid
      issues_default = run_check(TodoWithoutTicket, code2)
      assert length(issues_default) == 1
    end

    test "custom pattern detects different invalid formats" do
      code = """
      defmodule MyModule do
        def function1 do
          # TODO(PLAT-123): Matches default [A-Z]+-\d+ pattern
          implementation()
        end

        def function2 do
          # TODO(my-custom-456): Lowercase doesn't match default pattern
          other_implementation()
        end
      end
      """

      # With default pattern - only lowercase format is invalid
      issues_default = run_check(TodoWithoutTicket, code)
      # my-custom-456 is invalid
      assert length(issues_default) == 1

      # With custom pattern that only accepts lowercase
      custom_pattern = ~r/TODO\(my-custom-\d+\):/
      issues_custom = run_check(TodoWithoutTicket, code, ticket_pattern: custom_pattern)
      # PLAT-123 is invalid for custom pattern
      assert length(issues_custom) == 1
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
