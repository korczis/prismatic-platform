defmodule Prismatic.Dev.Bench.ObserverTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Bench.Observer

  doctest Observer

  @verbose_output """
  ==> prismatic_resilience
  Compiling 1 file (.ex)
  Compiled lib/prismatic_resilience.ex
  Generated prismatic_resilience app
  ==> prismatic_web
  Compiling 3 files (.ex)
  Compiled lib/prismatic_web.ex
  Compiled lib/prismatic_web/components/layouts.ex
  Compiled lib/prismatic_web/router.ex
  Generated prismatic_web app
  """

  describe "modules_compiled/1" do
    test "counts Compiled lines across apps" do
      assert Observer.modules_compiled(@verbose_output) == 4

      assert Observer.breakdown(@verbose_output) == %{
               compiled_lines: 4,
               compiling_files: 4,
               count: 4
             }
    end

    test "falls back to Compiling N files totals without per-file lines" do
      output = "==> a\nCompiling 12 files (.ex)\nGenerated a app\n==> b\nCompiling 1 file (.ex)\n"
      assert Observer.modules_compiled(output) == 13
    end

    test "ignores erlang/yecc totals only when per-file lines exist, counts them otherwise" do
      output = "Compiling 2 files (.erl)\nCompiling 1 file (.ex)\n"
      assert Observer.modules_compiled(output) == 3
    end

    test "is zero for a no-op run and for unrelated text" do
      assert Observer.modules_compiled("==> prismatic_web\nGenerated prismatic_web app\n") == 0
      assert Observer.modules_compiled("Compiled successfully, nothing to do") == 0
      assert Observer.modules_compiled("") == 0
    end

    test "does not count a Compiled word inside a longer line" do
      assert Observer.modules_compiled("warning: Compiled lib/x.ex has issues\n") == 0
      assert Observer.modules_compiled("Compiled lib/x.ex\n") == 1
    end
  end

  describe "beams_changed_since/2" do
    @tag :tmp_dir
    test "lists only beams whose mtime is at or after the timestamp", %{tmp_dir: tmp} do
      build = Path.join(tmp, "_build")
      old_beam = Path.join(build, "dev/lib/a/ebin/Elixir.A.beam")
      new_beam = Path.join(build, "dev/lib/b/ebin/Elixir.B.beam")
      not_beam = Path.join(build, "dev/lib/b/ebin/b.app")

      for path <- [old_beam, new_beam, not_beam] do
        File.mkdir_p!(Path.dirname(path))
        File.write!(path, "x")
      end

      since = System.os_time(:second) + 100
      File.touch!(old_beam, since - 1_000)
      File.touch!(new_beam, since + 10)
      File.touch!(not_beam, since + 10)

      assert Observer.beams_changed_since(build, since) == ["dev/lib/b/ebin/Elixir.B.beam"]
      assert Observer.beams_changed_count(build, since) == 1
      # Mutation proof: moving the cutoff before the old beam makes it fire too.
      assert Observer.beams_changed_count(build, since - 2_000) == 2
    end

    test "missing build dir yields an empty list" do
      assert Observer.beams_changed_since("/nonexistent/bench/_build", 0) == []
    end

    @tag :tmp_dir
    test "apps_checked_since/2 reports apps whose manifest moved", %{tmp_dir: tmp} do
      build = Path.join(tmp, "_build/dev")
      fresh = Path.join(build, "lib/app_one/.mix/compile.elixir")
      stale = Path.join(build, "lib/app_two/.mix/compile.elixir")

      for path <- [fresh, stale] do
        File.mkdir_p!(Path.dirname(path))
        File.write!(path, "m")
      end

      since = System.os_time(:second) + 100
      File.touch!(fresh, since + 5)
      File.touch!(stale, since - 500)

      assert Observer.apps_checked_since(build, since) == ["app_one"]
    end
  end
end
