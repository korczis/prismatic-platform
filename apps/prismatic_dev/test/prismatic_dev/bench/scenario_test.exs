defmodule Prismatic.Dev.Bench.ScenarioTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Bench.Context
  alias Prismatic.Dev.Bench.Scenario
  alias Prismatic.Dev.Bench.Scenarios

  doctest Scenarios.TestOnly

  @all [
    Scenarios.WarmNoop,
    Scenarios.Leaf,
    Scenarios.Core,
    Scenarios.TestOnly,
    Scenarios.Heex,
    Scenarios.RuntimeConfig
  ]

  # A throw-away repo root holding every fixture file the scenarios name.
  defp repo_root!(tmp) do
    root = Path.join(tmp, "repo")

    for mod <- @all, rel = mod.fixture_path(), rel != nil do
      path = Path.join(root, rel)
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, "original #{rel}\n")
    end

    root
  end

  defp compiled(n) do
    lines = for i <- 1..n//1, do: "Compiled lib/m#{i}.ex\n"
    IO.iodata_to_binary(["Compiling #{n} files (.ex)\n", lines, "Generated app app\n"])
  end

  # Fake runner: records every call in the test mailbox, answers from `answers`
  # keyed by the first mix argument.
  defp fake_runner(answers) do
    test_pid = self()

    fn executable, args, cwd, env, timeout ->
      send(test_pid, {:runner_call, executable, args, cwd, env, timeout})
      Map.fetch!(answers, hd(args))
    end
  end

  defp context(root, answers, extra \\ []) do
    Context.new(
      [
        repo_root: root,
        build_path: Path.join(root, "tmp/_build"),
        runner: fake_runner(answers),
        timeout_ms: 1_234
      ] ++ extra
    )
  end

  defp snapshot(root) do
    for mod <- @all, rel = mod.fixture_path(), rel != nil, into: %{} do
      {rel, File.read!(Path.join(root, rel))}
    end
  end

  # Raises/throws/exits with a recognizable payload for `kind`. Kept as a
  # plain runtime function (not inlined per-clause via `unquote` in a `for`
  # loop) so Elixir 1.19's set-theoretic type checker cannot narrow `kind` to
  # a single literal and flag the other two clauses as dead code under
  # `--warnings-as-errors`.
  defp boom_raise(:error), do: raise("boom-error")
  defp boom_raise(:throw), do: throw(:boom_throw)
  defp boom_raise(:exit), do: exit(:boom_exit)

  # Asserts `fun` propagates a crash of exactly `kind`, with the expected
  # payload untouched by execute/2's catch/re-raise.
  defp assert_boom_propagates(:error, fun) do
    error = assert_raise(RuntimeError, fun)
    assert error.message == "boom-error"
  end

  defp assert_boom_propagates(:throw, fun) do
    assert catch_throw(fun.()) == :boom_throw
  end

  defp assert_boom_propagates(:exit, fun) do
    assert catch_exit(fun.()) == :boom_exit
  end

  describe "registry" do
    test "all/0 lists B C D E F J in order with existing fixtures declared" do
      assert Enum.map(Scenario.all(), & &1.name()) == ~w(B C D E F J)
      assert Scenario.all() == @all
    end

    test "fetch/1 resolves letters and short names, case-insensitively" do
      assert Scenario.fetch("C") == {:ok, Scenarios.Leaf}
      assert Scenario.fetch("c") == {:ok, Scenarios.Leaf}
      assert Scenario.fetch("leaf") == {:ok, Scenarios.Leaf}
      assert Scenario.fetch("warm_noop") == {:ok, Scenarios.WarmNoop}
      assert Scenario.fetch("Z") == :error
    end

    test "plan/1 names the fixture and expectation" do
      assert %{scenario: "F", fixture_path: "apps/prismatic_web/" <> _, expectation: e} =
               Scenario.plan(Scenarios.Heex)

      assert e == "modules_compiled == 1"
      assert Scenario.plan(Scenarios.WarmNoop).fixture_path == nil
    end
  end

  describe "execute/2 happy paths" do
    @tag :tmp_dir
    test "B passes on a zero-module compile and runs at the repo root", %{tmp_dir: tmp} do
      root = repo_root!(tmp)
      ctx = context(root, %{"compile" => {:ok, "==> a\nGenerated a app\n", 0}})

      outcome = Scenario.execute(Scenarios.WarmNoop, ctx)

      assert outcome.assertion == %{pass: true, message: "ok"}
      assert outcome.exit_status == 0
      assert [%{name: "compile", modules_compiled: 0, exit_status: 0}] = outcome.context.phases

      assert_received {:runner_call, "mix", ["compile", "--warnings-as-errors", "--verbose"],
                       ^root, env, 1_234}

      assert env["MIX_BUILD_ROOT"] == Path.join(root, "tmp/_build")
      assert Map.fetch(env, "MIX_BUILD_PATH") == {:ok, nil}
      assert env["MIX_ENV"] == "dev"
    end

    @tag :tmp_dir
    test "C, F pass on exactly one module; J passes on zero", %{tmp_dir: tmp} do
      root = repo_root!(tmp)
      before = snapshot(root)

      for {mod, n} <- [{Scenarios.Leaf, 1}, {Scenarios.Heex, 1}, {Scenarios.RuntimeConfig, 0}] do
        outcome = Scenario.execute(mod, context(root, %{"compile" => {:ok, compiled(n), 0}}))
        assert outcome.assertion.pass, "#{mod.name()}: #{outcome.assertion.message}"
        assert outcome.cleanup == :ok
      end

      assert snapshot(root) == before, "fixtures must be restored byte-for-byte"
    end

    @tag :tmp_dir
    test "D passes at or above the predicted dependent count", %{tmp_dir: tmp} do
      root = repo_root!(tmp)
      n = Scenarios.Core.min_dependents()

      assert Scenario.execute(
               Scenarios.Core,
               context(root, %{"compile" => {:ok, compiled(n), 0}})
             ).assertion.pass

      refute Scenario.execute(
               Scenarios.Core,
               context(root, %{"compile" => {:ok, compiled(n - 1), 0}})
             ).assertion.pass
    end

    @tag :tmp_dir
    test "E compiles nothing, then runs the one test file inside the app", %{tmp_dir: tmp} do
      root = repo_root!(tmp)

      answers = %{
        "compile" => {:ok, "==> prismatic_resilience\nGenerated prismatic_resilience app\n", 0},
        "test" => {:ok, "Running ExUnit\n...\nFinished in 0.1 seconds\n3 tests, 0 failures\n", 0}
      }

      outcome = Scenario.execute(Scenarios.TestOnly, context(root, answers))
      assert outcome.assertion.pass, outcome.assertion.message
      assert Enum.map(outcome.context.phases, & &1.name) == ["compile", "tests_affected"]

      app_dir = Path.join(root, "apps/prismatic_resilience")

      assert_received {:runner_call, "mix", ["test", "test/prismatic_resilience_test.exs"],
                       ^app_dir, env, _}

      assert env["MIX_ENV"] == "test"
    end
  end

  describe "execute/2 violations" do
    @tag :tmp_dir
    test "C reports the observed count when it is not one", %{tmp_dir: tmp} do
      root = repo_root!(tmp)

      outcome =
        Scenario.execute(Scenarios.Leaf, context(root, %{"compile" => {:ok, compiled(7), 0}}))

      assert outcome.assertion == %{pass: false, message: "modules_compiled=7, expected == 1"}
    end

    @tag :tmp_dir
    test "a failing compile is a violation regardless of counts", %{tmp_dir: tmp} do
      root = repo_root!(tmp)

      outcome =
        Scenario.execute(Scenarios.RuntimeConfig, context(root, %{"compile" => {:ok, "", 1}}))

      assert outcome.assertion.message == "compile exited 1"
      assert outcome.exit_status == 1
    end

    @tag :tmp_dir
    test "a timeout is a violation with nil exit status", %{tmp_dir: tmp} do
      root = repo_root!(tmp)

      outcome =
        Scenario.execute(Scenarios.WarmNoop, context(root, %{"compile" => {:timeout, "partial"}}))

      assert outcome.assertion.message == "compile phase timed out"
      assert outcome.exit_status == nil
    end

    @tag :tmp_dir
    test "E flags a test run wider than the fixture file", %{tmp_dir: tmp} do
      root = repo_root!(tmp)

      answers = %{
        "compile" => {:ok, "", 0},
        "test" => {:ok, "41 tests, 0 failures\n", 0}
      }

      outcome = Scenario.execute(Scenarios.TestOnly, context(root, answers))
      assert outcome.assertion.message == "tests_affected ran 41 tests, expected <= 3"
    end

    @tag :tmp_dir
    test "E flags a compile that touched modules", %{tmp_dir: tmp} do
      root = repo_root!(tmp)
      answers = %{"compile" => {:ok, compiled(2), 0}, "test" => {:ok, "3 tests, 0 failures\n", 0}}
      outcome = Scenario.execute(Scenarios.TestOnly, context(root, answers))
      assert outcome.assertion.message == "modules_compiled=2, expected == 0"
    end

    @tag :tmp_dir
    test "a missing fixture file is a setup failure", %{tmp_dir: tmp} do
      root = Path.join(tmp, "empty")
      File.mkdir_p!(root)
      outcome = Scenario.execute(Scenarios.Leaf, context(root, %{}))
      assert outcome.assertion.pass == false
      assert outcome.assertion.message =~ "setup failed: cannot read fixture"
      assert outcome.context.phases == []
      refute_received {:runner_call, _, _, _, _, _}
    end
  end

  describe "cleanup guarantees" do
    @tag :tmp_dir
    test "a crash inside run/1 still reverts the fixture and re-raises", %{tmp_dir: tmp} do
      root = repo_root!(tmp)
      before = snapshot(root)

      boom = fn _exe, _args, _cwd, _env, _timeout -> raise "runner exploded" end

      ctx =
        Context.new(repo_root: root, build_path: Path.join(root, "_build"), runner: boom)

      assert_raise RuntimeError, "runner exploded", fn ->
        Scenario.execute(Scenarios.Heex, ctx)
      end

      assert snapshot(root) == before
    end

    # AI-review P1: the test above confirms the END STATE (fixture reverted,
    # a RuntimeError raises) but only for one crash kind. execute/2's own
    # moduledoc guarantees cleanup/1 runs for a normal return, a `raise`, a
    # `throw`, OR an `exit` — and that whichever of those propagates out of
    # execute/2 keeps its ORIGINAL kind, not silently converted into a
    # different one (e.g. a `throw` reappearing as an `:error`, which
    # `catch kind, reason` + `:erlang.raise(kind, reason, stacktrace)` is
    # specifically written to avoid by carrying `kind` through explicitly).
    # Parameterized over all three catchable kinds so a future edit that
    # narrows the `catch` clause (e.g. `catch :error, reason` instead of
    # `catch kind, reason`) fails loudly here instead of only breaking
    # throw/exit scenarios silently in production.
    for kind_label <- [:error, :throw, :exit] do
      @tag :tmp_dir
      @tag kind: kind_label
      test "cleanup runs and #{kind_label} propagates with its original kind",
           %{tmp_dir: tmp, kind: kind_label} do
        root = repo_root!(tmp)

        boom = fn _exe, _args, _cwd, _env, _timeout -> boom_raise(kind_label) end
        ctx = Context.new(repo_root: root, build_path: Path.join(root, "_build"), runner: boom)

        assert_boom_propagates(kind_label, fn -> Scenario.execute(Scenarios.Heex, ctx) end)

        fixture_path = Path.join(root, Scenarios.Heex.fixture_path())

        refute File.read!(fixture_path) =~ "bench-F-",
               "cleanup did not run (or did not complete) before execute/2 propagated the #{kind_label}"
      end
    end

    @tag :tmp_dir
    test "the fixture is present while the runner executes", %{tmp_dir: tmp} do
      root = repo_root!(tmp)
      path = Path.join(root, Scenarios.Leaf.fixture_path())
      test_pid = self()

      peek = fn _exe, _args, _cwd, _env, _timeout ->
        send(test_pid, {:during_run, File.read!(path)})
        {:ok, compiled(1), 0}
      end

      ctx = Context.new(repo_root: root, build_path: Path.join(root, "_build"), runner: peek)
      outcome = Scenario.execute(Scenarios.Leaf, ctx)

      assert outcome.assertion.pass
      assert_received {:during_run, body}
      assert body =~ "# bench-C-"
      assert body =~ outcome.context.marker
      refute File.read!(path) =~ "bench-C-"
    end
  end
end
