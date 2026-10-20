defmodule Mix.Tasks.Compile.StrictTest do
  @moduledoc """
  Regression tests for #2070: `mix compile --warnings-as-errors` exits 0 at the
  umbrella root while a child app prints a warning, so every gate that trusted
  its exit status let warnings through.

  The `evaluate/1` and `format_failure/2` rows exercise the verdict on synthetic
  diagnostics. The fixture rows build a two-app umbrella in a temporary
  directory, copy this task's source into it, and run real `mix` processes:
  the root compile exits 0 with the warning printed, while `mix compile.strict`
  fails, keeps failing on a warm build where nothing is recompiled, and passes
  once the warning is fixed.
  """

  use ExUnit.Case, async: true

  alias Mix.Task.Compiler.Diagnostic
  alias Mix.Tasks.Compile.Strict

  @moduletag timeout: 300_000

  @task_source Path.expand("../../../lib/mix/tasks/compile.strict.ex", __DIR__)

  # Variables that would point a child `mix` at this checkout's build, deps or
  # project instead of the fixture's own.
  @isolating_env [
    {"MIX_ENV", "dev"},
    {"MIX_BUILD_ROOT", nil},
    {"MIX_BUILD_PATH", nil},
    {"MIX_DEPS_PATH", nil},
    {"MIX_LOCKFILE", nil},
    {"MIX_EXS", nil},
    {"MIX_TARGET", nil},
    {"MIX_OS_DEPS_COMPILE_PARTITION_COUNT", nil},
    {"ERL_COMPILER_OPTIONS", nil}
  ]

  defp diagnostic(severity, message, file \\ "/repo/apps/beta/lib/beta.ex", position \\ {3, 8}) do
    %Diagnostic{
      file: file,
      source: file,
      severity: severity,
      message: message,
      position: position,
      compiler_name: "Elixir"
    }
  end

  describe "evaluate/1" do
    test "a warning recorded on an up-to-date app fails, although its status is :noop" do
      warning = diagnostic(:warning, "function deliberately_unused_probe/1 is unused")

      assert {:error, {:diagnostics, 2, [^warning]}} =
               Strict.evaluate([{:noop, [warning]}, {:noop, []}])
    end

    test "a freshly compiled app with a warning fails" do
      warning = diagnostic(:warning, "variable \"x\" is unused")

      assert {:error, {:diagnostics, 1, [^warning]}} = Strict.evaluate([{:ok, [warning]}])
    end

    test "an error diagnostic fails" do
      error = diagnostic(:error, "undefined function nope/0")

      assert {:error, {:diagnostics, 1, [^error]}} = Strict.evaluate([{:error, [error]}])
    end

    test "the umbrella 'redefining module' notice is not waived" do
      notice = diagnostic(:warning, "redefining module Beta (current version loaded from _build)")

      assert {:error, {:diagnostics, 1, [^notice]}} = Strict.evaluate([{:ok, [notice]}])
    end

    test "information and hint diagnostics do not fail" do
      info = diagnostic(:information, "compiled with a long compilation time")
      hint = diagnostic(:hint, "consider a guard")

      assert {:ok, 1} = Strict.evaluate([{:ok, [info, hint]}])
    end

    test "clean results pass and report how many apps were read" do
      assert {:ok, 3} = Strict.evaluate([{:noop, []}, {:ok, []}, {:noop, []}])
    end

    test "no result at all is a failure, not a clean compile" do
      assert {:error, :no_app_results} = Strict.evaluate([])
    end

    test "an app whose compiler did not run is a failure, not a clean compile" do
      assert {:error, {:unread_apps, 1}} = Strict.evaluate([{:noop, []}, :noop])
    end

    test "the same diagnostic replayed for two sources is listed once" do
      warning = diagnostic(:warning, "module attribute @x was set but never used")

      assert {:error, {:diagnostics, 1, [^warning]}} =
               Strict.evaluate([{:noop, [warning, warning]}])
    end
  end

  describe "format_failure/2" do
    test "lists each diagnostic with its severity, first message line and location" do
      warning = diagnostic(:warning, "function probe/1 is unused\nsecond line")
      error = diagnostic(:error, "undefined function nope/0", "/repo/apps/alpha/lib/a.ex", 7)

      text = Strict.format_failure({:diagnostics, 2, [warning, error]}, "/repo")

      assert text =~ "1 warnings and 1 errors in 2 umbrella apps"
      assert text =~ "  warning: function probe/1 is unused\n    apps/beta/lib/beta.ex:3:8"
      assert text =~ "  error: undefined function nope/0\n    apps/alpha/lib/a.ex:7"
      refute text =~ "second line"
    end

    # The pre-push hook waives a failure whose only `warning:` lines mention
    # "redefining module" and which has no error marker. The summary line must
    # therefore carry neither token and no exception banner, or every failure
    # would read as a compile error and the notice could never be waived.
    test "the summary line carries no warning:/error: token and no exception banner" do
      notice = diagnostic(:warning, "redefining module Beta (current version loaded from x)")

      text = Strict.format_failure({:diagnostics, 1, [notice]}, "/repo")
      [summary | rest] = String.split(text, "\n")

      refute summary =~ "warning:"
      refute summary =~ "error:"
      refute summary =~ "** ("
      assert hd(rest) =~ ~r/warning: redefining module Beta/
    end

    test "the unread outcomes name what was not read" do
      assert Strict.format_failure(:no_app_results, "/repo") =~ "no umbrella app result was read"
      assert Strict.format_failure({:unread_apps, 2}, "/repo") =~ "did not run for 2 umbrella app"
    end

    # The pre-push hook waives a failure that has a "redefining module" notice,
    # no other `warning:` line and no error marker. An unread result proves
    # nothing, so its message must carry an error marker that blocks the waiver.
    test "the unread outcomes carry an error: marker, so pre-push cannot waive them" do
      assert Strict.format_failure(:no_app_results, "/repo") =~ "error:"
      assert Strict.format_failure({:unread_apps, 2}, "/repo") =~ "error:"
    end
  end

  describe "rerun_args!/1" do
    test "no argument replays the recorded warnings without forcing a recompile" do
      assert Strict.rerun_args!([]) == ["--all-warnings"]
    end

    test "--force forces the compile.elixir rerun in every umbrella child" do
      assert Strict.rerun_args!(["--force"]) == ["--force", "--all-warnings"]
    end

    test "rejects any other argument instead of ignoring it" do
      assert_raise Mix.Error, ~r/accepts only --force, got: --warnings-as-errors/, fn ->
        Strict.rerun_args!(["--warnings-as-errors"])
      end

      assert_raise Mix.Error, ~r/accepts only --force, got: apps/, fn ->
        Strict.rerun_args!(["apps"])
      end
    end
  end

  describe "run/1" do
    test "rejects arguments instead of ignoring them" do
      assert_raise Mix.Error, ~r/accepts only --force/, fn -> Strict.run(["--no-deps"]) end
    end
  end

  describe "a real umbrella (#2070 reproduction)" do
    setup do
      root = Path.join(System.tmp_dir!(), "compile-strict-#{System.unique_integer([:positive])}")
      on_exit(fn -> File.rm_rf!(root) end)
      write_fixture!(root)
      {:ok, root: root}
    end

    test "the root compile exits 0 on a warning; compile.strict fails, also warm", %{root: root} do
      {root_out, root_status} = mix(root, ["compile", "--warnings-as-errors"])

      assert root_out =~ "deliberately_unused_probe/1 is unused",
             "the fixture must print the warning, or the rows below prove nothing:\n#{root_out}"

      assert root_status == 0,
             "the umbrella root now enforces --warnings-as-errors (exit #{root_status}); " <>
               "#2070's premise changed, update the reasoning in compile.strict's moduledoc"

      {force_out, force_status} = mix(root, ["compile", "--warnings-as-errors", "--force"])

      assert force_status == 0,
             "a forced root compile now enforces --warnings-as-errors (exit #{force_status}); " <>
               "update the --force reasoning in mix.exs check.common:\n#{force_out}"

      {strict_out, strict_status} = mix(root, ["compile.strict"])
      assert strict_status == 1, strict_out
      assert strict_out =~ "warning: function deliberately_unused_probe/1 is unused"
      assert strict_out =~ "apps/beta/lib/beta.ex"

      # Nothing changed, so nothing is recompiled: the verdict must come from the
      # warnings the compiler recorded, not from fresh compiler output.
      {warm_out, warm_status} = mix(root, ["compile.strict"])
      assert warm_status == 1, warm_out
      assert warm_out =~ "deliberately_unused_probe/1 is unused"

      # --force recompiles both children from scratch and reaches the same verdict.
      {forced_out, forced_status} = mix(root, ["compile.strict", "--force"])
      assert forced_status == 1, forced_out
      assert forced_out =~ "warning: function deliberately_unused_probe/1 is unused"

      assert length(Regex.scan(~r/Compiling \d+ files? \(\.ex\)/, forced_out)) == 2,
             "--force must recompile both umbrella children:\n#{forced_out}"
    end

    test "compile.strict passes once the warning is fixed", %{root: root} do
      # Cold start: no _build exists yet, so Mix has to compile the umbrella
      # before it can find the task, as on a fresh checkout or a CI warmup.
      refute File.exists?(Path.join(root, "_build"))
      {cold_out, cold_status} = mix(root, ["compile.strict"])
      assert cold_status == 1, cold_out
      assert cold_out =~ "warning: function deliberately_unused_probe/1 is unused"

      File.write!(Path.join(root, "apps/beta/lib/beta.ex"), beta_source(false))

      {out, status} = mix(root, ["compile.strict"])
      assert status == 0, out
      assert out =~ "compile.strict: 2 umbrella apps compiled with no warnings"
    end
  end

  # Runs the `mix` of the Elixir and Erlang this test runs on. Their bin
  # directories go first on PATH, so a version manager's shim never has to pick
  # a version for the fixture directory, which has no .tool-versions.
  defp mix(root, args) do
    elixir_bin = Path.expand("../../bin", Application.app_dir(:elixir))
    erlang_bin = Path.join(to_string(:code.root_dir()), "bin")
    mix_path = Path.join(elixir_bin, "mix")

    if not File.regular?(mix_path), do: flunk("no mix next to the running Elixir: #{mix_path}")

    path = Enum.join([elixir_bin, erlang_bin, System.get_env("PATH", "")], ":")
    env = [{"PATH", path} | @isolating_env]
    System.cmd(mix_path, args, cd: root, env: env, stderr_to_stdout: true)
  end

  defp write_fixture!(root) do
    files = %{
      "mix.exs" => """
      defmodule StrictFixture.MixProject do
        use Mix.Project

        def project, do: [apps_path: "apps", version: "0.1.0", deps: []]
      end
      """,
      "apps/alpha/mix.exs" => child_mix_exs("Alpha", :alpha, [{:beta, in_umbrella: true}]),
      "apps/alpha/lib/alpha.ex" => """
      defmodule Alpha do
        @moduledoc false
        def hello, do: Beta.hello()
      end
      """,
      "apps/alpha/lib/mix/tasks/compile.strict.ex" => File.read!(@task_source),
      "apps/beta/mix.exs" => child_mix_exs("Beta", :beta, []),
      "apps/beta/lib/beta.ex" => beta_source(true)
    }

    Enum.each(files, fn {relative, content} ->
      path = Path.join(root, relative)
      File.mkdir_p!(Path.dirname(path))
      File.write!(path, content)
    end)
  end

  defp child_mix_exs(name, app, deps) do
    """
    defmodule #{name}.MixProject do
      use Mix.Project

      def project do
        [
          app: #{inspect(app)},
          version: "0.1.0",
          build_path: "../../_build",
          deps_path: "../../deps",
          lockfile: "../../mix.lock",
          deps: #{inspect(deps)}
        ]
      end
    end
    """
  end

  defp beta_source(with_warning?) do
    probe =
      if with_warning?,
        do: "  defp deliberately_unused_probe(value), do: value\n",
        else: ""

    """
    defmodule Beta do
      @moduledoc false
      def hello, do: :world
    #{probe}end
    """
  end
end
