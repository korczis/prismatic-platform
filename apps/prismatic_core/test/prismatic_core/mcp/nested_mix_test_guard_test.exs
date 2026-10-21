defmodule PrismaticCore.MCP.NestedMixTestGuardTest do
  @moduledoc """
  The shared nested-`mix test` guard (#2111). Every MCP tool that spawns `mix test`
  goes through it; these tests pin the three properties that stop the fan-out: a
  nested call refuses without spawning, the child always excludes `:integration`, and
  the child always carries the guard variable.

  `async: false` because the tests mutate the OS environment.
  """
  use ExUnit.Case, async: false

  alias PrismaticCore.MCP.NestedMixTestGuard, as: Guard

  doctest PrismaticCore.MCP.NestedMixTestGuard

  setup do
    env = Guard.env_var()
    previous = System.get_env(env)
    System.delete_env(env)

    on_exit(fn ->
      if previous, do: System.put_env(env, previous), else: System.delete_env(env)
    end)

    :ok
  end

  describe "check/1" do
    test "is :ok outside a guarded child" do
      refute Guard.nested?()
      assert Guard.check("claude.coverage_report") == :ok
    end

    test "refuses with a typed error naming the tool inside a guarded child" do
      System.put_env(Guard.env_var(), "1")

      assert Guard.nested?()

      assert {:error, {:recursive_mix_test, %{tool: "test_run", guard: guard}}} =
               Guard.check("test_run")

      assert guard == Guard.env_var()
    end

    test "only the exact value \"1\" marks a child" do
      System.put_env(Guard.env_var(), "0")
      refute Guard.nested?()
      assert Guard.check("test_run") == :ok
    end
  end

  describe "run/3" do
    test "refuses without spawning mix inside a guarded child" do
      System.put_env(Guard.env_var(), "1")

      {elapsed_us, result} =
        :timer.tc(fn -> Guard.run("claude.test_check", ["test/"], stderr_to_stdout: true) end)

      assert {:error, {:recursive_mix_test, %{tool: "claude.test_check"}}} = result
      # A refusal is immediate; spawning `mix test` takes seconds at minimum.
      assert elapsed_us < 1_000_000
    end
  end

  describe "test_args/1" do
    test "always excludes :integration, whatever the caller passes" do
      for extra <- [[], ["--cover"], ["test/a_test.exs", "--only", "focus", "--seed", "0"]] do
        args = Guard.test_args(extra)

        assert hd(args) == "test"
        assert Enum.take(args, -2) == ["--exclude", "integration"]
      end
    end
  end

  describe "cmd_opts/1" do
    test "adds the guard variable to an empty environment" do
      assert Guard.cmd_opts(stderr_to_stdout: true)[:env] == [{Guard.env_var(), "1"}]
      assert Guard.cmd_opts(stderr_to_stdout: true)[:stderr_to_stdout] == true
    end

    test "keeps the caller's variables and overrides a caller-supplied guard value" do
      opts = Guard.cmd_opts(env: [{"MIX_ENV", "test"}, {Guard.env_var(), "0"}])

      assert opts[:env] == [{Guard.env_var(), "1"}, {"MIX_ENV", "test"}]
    end

    test "overrides a charlist guard key too" do
      opts = Guard.cmd_opts(env: [{String.to_charlist(Guard.env_var()), ~c"0"}])

      assert opts[:env] == [{Guard.env_var(), "1"}]
    end
  end

  # Every child excludes :integration, and ExUnit exits 0 when every selected test was
  # excluded. The summary line decides whether anything ran.
  describe "summary/1" do
    test "Elixir 1.19 leaves excluded tests out of the counts" do
      output = "Finished in 0.05 seconds\n0 tests, 0 failures (2 excluded)\n\nRandomized with seed 1"

      assert {:ok, %{total: 0, excluded: 2, executed: 0}} = Guard.summary(output)
    end

    test "a summary that counts excluded tests subtracts them" do
      assert {:ok, %{total: 3, excluded: 3, executed: 0}} =
               Guard.summary("3 tests, 0 failures, 3 excluded")

      assert {:ok, %{total: 5, excluded: 2, executed: 3}} =
               Guard.summary("1 doctest, 4 tests, 0 failures, 2 excluded")
    end

    test "sums doctests, properties and tests, and subtracts skipped ones" do
      assert {:ok, summary} =
               Guard.summary("4 doctests, 2 properties, 10 tests, 1 failure, 1 skipped (3 excluded)")

      assert summary == %{
               total: 16,
               failures: 1,
               excluded: 3,
               skipped: 1,
               invalid: 0,
               executed: 15
             }
    end

    test "ignores ANSI colour codes" do
      assert {:ok, %{total: 7, executed: 7}} =
               Guard.summary("more output\n\e[32m7 tests, 0 failures\e[0m\n")
    end

    # An umbrella-root run prints one summary per app; a last app that ran nothing must
    # not turn the whole run into :no_tests_executed.
    test "sums the summary lines of every app in an umbrella run" do
      output = "5 tests, 1 failure\n==> next_app\n0 tests, 0 failures (3 excluded)\n"

      assert {:ok, %{total: 5, failures: 1, excluded: 3, executed: 5}} = Guard.summary(output)
      assert Guard.outcome({output, 0}) == :passed
    end

    test "a log line that mentions failures is not a summary line" do
      output = """
      [info] retrying: 2 tests, 3 failures so far
      expected 4 failures, got 0
      0 tests, 0 failures (2 excluded)
      """

      assert {:ok, %{total: 0, failures: 0, executed: 0}} = Guard.summary(output)
      assert Guard.outcome({output, 0}) == :no_tests_executed
    end

    test "is :error, never a zero count, without a summary line" do
      assert Guard.summary("") == :error
      assert Guard.summary("== Compilation error in file lib/a.ex ==") == :error
    end
  end

  describe "outcome/1" do
    test "exit 0 with every selected test excluded is :no_tests_executed, not :passed" do
      assert Guard.outcome({"0 tests, 0 failures (4 excluded)", 0}) == :no_tests_executed
      assert Guard.outcome({"4 tests, 0 failures, 4 excluded", 0}) == :no_tests_executed
    end

    test "exit 0 with executed tests is :passed" do
      assert Guard.outcome({"4 tests, 0 failures (1 excluded)", 0}) == :passed
    end

    test "exit 0 without a summary is :no_summary" do
      assert Guard.outcome({"There are no tests to run", 0}) == :no_summary
    end

    test "a non-zero exit is :failed whatever the output says" do
      assert Guard.outcome({"4 tests, 0 failures", 1}) == :failed
      assert Guard.outcome({"", 2}) == :failed
    end
  end
end
