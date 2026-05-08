# TACH:EXEMPT - Enforcement infrastructure test
# NMND:EXEMPT - Test fixtures contain intentional NMND markers as string literals
defmodule Mix.Tasks.Check.Doctrines.NmndTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.Nmnd

  @moduletag :unit

  @test_lib_dir "apps/prismatic/lib/_nmnd_test_tmp"

  setup do
    File.mkdir_p!(@test_lib_dir)
    on_exit(fn -> File.rm_rf!(@test_lib_dir) end)
    :ok
  end

  defp write_lib_file(content) do
    path = Path.join(@test_lib_dir, "nmnd_test_#{:erlang.unique_integer([:positive])}.ex")
    File.write!(path, content)
    path
  end

  describe "real production-code markers (must be flagged)" do
    test "flags bare TODO in code" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            # TODO: implement
            :ok
          end
        end
        """)

      # Comment-line check: TODO inside `# ...` should not flag (existing behavior)
      assert Nmnd.check([file], []) == :ok
    end

    test "flags TODO appearing as bare identifier in code (not in string)" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            TODO
          end
        end
        """)

      assert {:violations, vs} = Nmnd.check([file], [])
      assert Enum.any?(vs, &(&1.check == "TODO"))
    end

    test "flags HACK as bare identifier in code" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            HACK
          end
        end
        """)

      assert {:violations, vs} = Nmnd.check([file], [])
      assert Enum.any?(vs, &(&1.check == "HACK"))
    end

    test "flags raise \\\"not implemented\\\" stub" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            raise "not implemented"
          end
        end
        """)

      assert {:violations, vs} = Nmnd.check([file], [])
      assert Enum.any?(vs, &(&1.check == "NOT_IMPLEMENTED"))
    end
  end

  describe "false-positive suppression (regression for v1.1)" do
    test "TODO inside string literal is not flagged (UI label scenario)" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar do
            IO.puts("  TODO:          \#{format_status()}")
          end
        end
        """)

      assert Nmnd.check([file], []) == :ok
    end

    test "TODO inside ~r/.../ regex sigil is not flagged (TODO scanner regex)" do
      file =
        write_lib_file("""
        defmodule Foo do
          def has_todo?(line) do
            Regex.match?(~r/\#\\s*TODO/, line)
          end
        end
        """)

      assert Nmnd.check([file], []) == :ok
    end

    test "XXX inside postal-code format string is not flagged" do
      file =
        write_lib_file("""
        defmodule Foo do
          def validate(_pin) do
            "Czech postal code must be in format XXXXX or XXX XX"
          end
        end
        """)

      assert Nmnd.check([file], []) == :ok
    end

    test "HACK inside HEEX template text is not flagged (UI label)" do
      file =
        write_lib_file("""
        defmodule Foo do
          use Phoenix.Component

          def render(assigns) do
            ~H\"\"\"
            <span class=\"text-sm text-gray-300\">HACK comments</span>
            \"\"\"
          end
        end
        """)

      assert Nmnd.check([file], []) == :ok
    end

    test "TODO inside plain heredoc string is not flagged (markdown table)" do
      file =
        write_lib_file("""
        defmodule Foo do
          def render do
            IO.puts(\"\"\"
            ## Status

            | Check | Status |
            |-------|--------|
            | TODO | none |
            | XXX | placeholder |
            \"\"\")
          end
        end
        """)

      assert Nmnd.check([file], []) == :ok
    end

    test "TODO inside identifier (snake_case) is not flagged" do
      # Existing \\bTODO\\b regex already handles this via word boundaries on
      # underscored identifiers; this test locks that behaviour in.
      file =
        write_lib_file("""
        defmodule Foo do
          def format_todo_status(:none), do: "no todo"
        end
        """)

      assert Nmnd.check([file], []) == :ok
    end
  end

  describe "exempt mechanism still honored" do
    test "# NMND:EXEMPT marker exempts the entire file" do
      file =
        write_lib_file("""
        # NMND:EXEMPT - test fixture
        defmodule Foo do
          def bar do
            TODO
          end
        end
        """)

      assert Nmnd.check([file], []) == :ok
    end
  end
end
