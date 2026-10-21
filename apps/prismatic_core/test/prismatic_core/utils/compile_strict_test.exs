defmodule PrismaticCore.Utils.CompileStrictTest do
  @moduledoc """
  `PrismaticCore.Utils.CompileStrict` is the one place where a Mix task asks for
  a compile verdict (#2141). The tests feed it the exact lines
  `Mix.Tasks.Compile.Strict` prints and check that only an exit 0 with the
  success line reads as clean: a root compile's empty output, a crash, a
  missing task or an exit status that contradicts the output never does.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Utils.CompileStrict

  doctest PrismaticCore.Utils.CompileStrict

  # The lines Mix.Tasks.Compile.Strict.run/1 and format_failure/2 print.
  @success "compile.strict: 97 umbrella apps compiled with no warnings\n"

  @failure """
  compile.strict: 2 warnings and 0 errors in 97 umbrella apps. The umbrella root does not enforce --warnings-as-errors (#2070); fix every one listed below.
    warning: variable "x" is unused (if the variable is not meant to be used, prefix it with an underscore)
      apps/a/lib/a.ex:3:7
    warning: redefining module B (current version loaded from _build/dev/lib/b/ebin/Elixir.B.beam)
      apps/b/lib/b.ex:1
  """

  @failure_with_error """
  compile.strict: 1 warnings and 1 errors in 4 umbrella apps. The umbrella root does not enforce --warnings-as-errors (#2070); fix every one listed below.
    error: undefined function f/0
      apps/a/lib/a.ex:9:5
    warning: unused alias Foo
      apps/a/lib/a.ex:2:3
  """

  # What the child really prints before that header: the Elixir compiler's own
  # report of each diagnostic (`--all-warnings` replays recorded ones), indented
  # by four spaces. Captured from elixirc 1.19.0 on OTP 28.
  @compiler_prints """
  Compiling 1 file (.ex)
      warning: variable "x" is unused (if the variable is not meant to be used, prefix it with an underscore)
      │
    3 │   def f(x), do: 1
      │         ~
      │
      └─ apps/a/lib/a.ex:3:7: A.f/1

      warning: redefining module B (current version loaded from _build/dev/lib/b/ebin/Elixir.B.beam)
      │
    1 │ defmodule B do
      │ ~~~~~~~~~~~~~~
      │
      └─ apps/b/lib/b.ex:1: B (module)

  """

  describe "interpret/2: the exit status decides, the output only counts" do
    test "exit 0 with the success line is clean" do
      assert CompileStrict.interpret(0, "Compiling 2 files (.ex)\n" <> @success) == {:clean, 97}
    end

    test "exit 0 without the success line is unread, never clean" do
      # A root `mix compile --warnings-as-errors` on a warm build prints
      # nothing and exits 0: the trap #2141 is about.
      assert {:unread, "mix compile.strict exited 0 without its verdict line"} =
               CompileStrict.interpret(0, "")

      assert {:unread, _} = CompileStrict.interpret(0, "Compiling 3 files (.ex)\n")
    end

    test "a success line naming 0 apps is unread" do
      assert {:unread, "mix compile.strict reported success for 0 umbrella apps"} =
               CompileStrict.interpret(
                 0,
                 "compile.strict: 0 umbrella apps compiled with no warnings\n"
               )
    end

    test "a success line beside a non-zero exit is not clean" do
      assert {:unread, "mix compile.strict exited 1: " <> _} =
               CompileStrict.interpret(1, @success)
    end

    test "the failure header gives the counts and the listed lines" do
      assert {:violations, report} = CompileStrict.interpret(1, @failure)
      assert report.warnings == 2
      assert report.errors == 0
      assert report.apps == 97

      assert report.lines == [
               "warning: variable \"x\" is unused (if the variable is not meant to be used, " <>
                 "prefix it with an underscore)",
               "warning: redefining module B (current version loaded from " <>
                 "_build/dev/lib/b/ebin/Elixir.B.beam)"
             ]
    end

    test "the compiler's own prints before the header are not listed lines" do
      # Reading the whole output listed every diagnostic twice, so a doubled
      # redefining-module notice could cancel a real warning in gates_fast.
      assert {:violations, report} = CompileStrict.interpret(1, @compiler_prints <> @failure)
      assert report.warnings == 2
      assert length(report.lines) == 2
      assert Enum.count(report.lines, &String.starts_with?(&1, "warning: redefining module")) == 1
    end

    test "a listing that does not match the header's counts is unread" do
      short = String.replace(@failure, ~r/^  warning: redefining.*\n.*\n/m, "")

      assert {:unread, "mix compile.strict counted 2 warnings and 0 errors but listed 1 " <> _} =
               CompileStrict.interpret(1, short)
    end

    test "errors are counted apart from warnings" do
      assert {:violations, %{warnings: 1, errors: 1, apps: 4}} =
               CompileStrict.interpret(1, @failure_with_error)
    end

    test "ANSI colour codes around the header do not hide it" do
      coloured = "\e[31m" <> @failure <> "\e[0m"
      assert {:violations, %{warnings: 2}} = CompileStrict.interpret(1, coloured)
    end

    test "a compile error that raised before any diagnostic was read is unread" do
      output = """
      Compiling 1 file (.ex)
          error: undefined variable "y"
      == Compilation error in file lib/x.ex ==
      ** (CompileError) lib/x.ex: cannot compile module X (errors have been logged)
      """

      assert {:unread, "mix compile.strict exited 1: error: undefined variable \"y\""} =
               CompileStrict.interpret(1, output)
    end

    test "the task's own unread-result failure is unread" do
      output =
        "compile.strict: error: the Elixir compiler did not run for 2 umbrella app(s), " <>
          "so their warnings were not read. Rerun the task in a fresh `mix` process.\n"

      assert {:unread, "mix compile.strict exited 1: compile.strict: error: " <> _} =
               CompileStrict.interpret(1, output)
    end

    test "a task that does not exist is unread" do
      output = "** (Mix) The task \"compile.strict\" could not be found\n"

      assert {:unread, "mix compile.strict exited 1: ** (Mix) The task" <> _} =
               CompileStrict.interpret(1, output)
    end

    test "a killed child with no output is unread" do
      assert {:unread, "mix compile.strict exited 137: no output"} =
               CompileStrict.interpret(137, "")
    end

    test "a failure header that lists nothing is unread" do
      output = "compile.strict: 0 warnings and 0 errors in 3 umbrella apps. Fix them.\n"

      assert {:unread, "mix compile.strict exited 1 with 0 warnings and 0 errors listed"} =
               CompileStrict.interpret(1, output)
    end
  end

  describe "warning_count/1" do
    test "clean is zero" do
      assert CompileStrict.warning_count({:clean, 5}) == {:ok, 0}
    end

    test "warnings without errors are the count" do
      assert {:ok, 2} = CompileStrict.warning_count(CompileStrict.interpret(1, @failure))
    end

    test "a compile error is an error, never a count" do
      assert {:error, "mix compile.strict: 1 compile error(s): error: undefined function f/0"} =
               CompileStrict.warning_count(CompileStrict.interpret(1, @failure_with_error))
    end

    test "an unread verdict is an error, never zero" do
      assert {:error, "mix compile.strict exited 0 without its verdict line"} =
               CompileStrict.warning_count(CompileStrict.interpret(0, ""))
    end
  end

  describe "describe/1" do
    test "names the counts or the reason" do
      report = %{warnings: 2, errors: 1, apps: 3, lines: []}

      assert CompileStrict.describe({:violations, report}) ==
               "compile.strict: 2 warning(s) and 1 error(s)"

      assert CompileStrict.describe({:unread, "boom"}) == "compile.strict: no verdict (boom)"
    end
  end

  describe "run/1" do
    defp recording_runner(reply) do
      parent = self()

      fn command, args, opts ->
        send(parent, {:ran, command, args, opts})
        reply
      end
    end

    test "runs mix compile.strict, not a root compile" do
      assert {:clean, 97} = CompileStrict.run(runner: recording_runner({@success, 0}))
      assert_received {:ran, "mix", ["compile.strict"], opts}
      assert opts[:stderr_to_stdout] == true
      refute Keyword.has_key?(opts, :env)
      refute Keyword.has_key?(opts, :cd)
    end

    test "force, env and cd reach the child" do
      runner = recording_runner({@failure, 1})

      assert {:violations, %{warnings: 2}} =
               CompileStrict.run(force: true, env: :test, cd: "/tmp/x", runner: runner)

      assert_received {:ran, "mix", ["compile.strict", "--force"], opts}
      assert opts[:env] == [{"MIX_ENV", "test"}]
      assert opts[:cd] == "/tmp/x"
    end

    test "a child that cannot be started is unread, not an exception" do
      runner = fn _command, _args, _opts -> raise ErlangError, original: :enoent end

      assert {:unread, "could not run mix compile.strict: " <> _} =
               CompileStrict.run(runner: runner)
    end

    test "a missing working directory is unread" do
      runner = fn _command, _args, _opts ->
        raise File.Error, reason: :enoent, action: "change directory to", path: "/nope"
      end

      assert {:unread, "could not run mix compile.strict: " <> _} =
               CompileStrict.run(cd: "/nope", runner: runner)
    end
  end
end
