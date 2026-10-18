# TACH:EXEMPT - Enforcement infrastructure test
defmodule Mix.Tasks.Check.Doctrines.HelpersScanScopeTest do
  @moduledoc """
  Regression guard for #2050: the doctrine pillars' file set.

  Two scope defects meant pillars reported PASS over a file set that never
  included the relevant files, and an unscanned file is indistinguishable from a
  clean one:

    * `enforcement/` sat in `@excluded_path_segments`. It reads as "skip the
      doctrine machinery", but that machinery is `check/doctrines/` and
      `doctrine/`, excluded separately. `apps/prismatic/lib/prismatic/enforcement/`
      is the hot-reload and self-modification subsystem ADR-0111 was written about.
    * `all_lib_files/0` globbed `apps/*/lib` only, and `lib_files_only/1` required
      the substring `/lib/`, which a root path beginning `lib/` does not contain.

  `Path.wildcard/1` resolves against the working directory, and umbrella
  `mix test` runs each child app with its cwd set to `apps/prismatic`. There the
  `lib/**` glob returns the app's own lib tree, which also contains an
  `enforcement/` directory, so a test that did not pin the cwd would pass without
  ever seeing the umbrella root. These tests therefore run from the umbrella root
  and assert specific root files by name.

  Why `async: false`: `File.cd!/2` changes the working directory of the whole VM.
  """
  use ExUnit.Case, async: false

  alias Mix.Tasks.Check.Doctrines.Helpers
  alias Mix.Tasks.Check.Doctrines.Seal

  @moduletag :unit

  # apps/prismatic/test/mix/tasks/check/doctrines -> umbrella root (7 levels up).
  @umbrella_root Path.expand("../../../../../../..", __DIR__)

  setup_all do
    # Fail loudly rather than glob the wrong tree and pass by accident.
    assert File.regular?(Path.join(@umbrella_root, "apps/prismatic/mix.exs")),
           "#{@umbrella_root} is not the umbrella root"

    assert File.regular?(Path.join(@umbrella_root, "lib/mix/tasks/bench.ex")),
           "lib/mix/tasks/bench.ex is missing; pick another root lib file for this test"

    kept = File.cd!(@umbrella_root, fn -> Helpers.lib_files_only(Helpers.all_lib_files()) end)
    {:ok, kept: kept}
  end

  test "the enforcement subsystem is scanned", %{kept: kept} do
    assert "apps/prismatic/lib/prismatic/enforcement/hot_reload_coordinator.ex" in kept,
           "the subsystem ADR-0111 governs is still invisible to the doctrine pillars"
  end

  test "the umbrella-root lib tree is scanned", %{kept: kept} do
    assert "lib/mix/tasks/bench.ex" in kept, "root lib/ is still invisible to the pillars"
  end

  test "app lib trees are still scanned and doctrine/ stays excluded", %{kept: kept} do
    assert "apps/prismatic/lib/mix/tasks/doctrine/ast_check.ex" not in kept,
           "doctrine/ is excluded and must stay excluded"

    assert Enum.any?(kept, &String.starts_with?(&1, "apps/prismatic/lib/prismatic/"))
  end

  test "the doctrine checker still cannot match itself", %{kept: kept} do
    # The negative control. Widening scope must not make the detectors scan
    # themselves, which is how a detector ends up reporting its own pattern
    # strings as violations.
    refute Enum.any?(kept, &String.contains?(&1, "check/doctrines/")),
           "the doctrine checker is scanning itself"
  end

  # Scanned is not the same as checked. Both ADR-0111 files carried a line-1
  # `# SEAL:CODE_EVAL_OK`, and SEAL treats the canonical marker as a whole-file
  # exemption, so widening the scope still produced no CODE_INJECTION for either
  # file: scanned-but-exempt read exactly like scanned-and-clean.
  describe "ADR-0111 loader sites are reported, not exempted" do
    for {file, needles} <- [
          {"apps/prismatic/lib/prismatic/enforcement/hot_reload_coordinator.ex",
           [":code.load_binary(", ":code.load_file(", ":code.load_abs(", "Code.compile_string("]},
          {"apps/prismatic/lib/prismatic/seadf/self_modification/code_generator.ex",
           ["Code.compile_quoted("]}
        ] do
      @file_under_test file
      @needles needles

      test "#{Path.basename(file)} has every loader call flagged" do
        expected = loader_lines(@file_under_test, @needles)

        assert length(expected) >= length(@needles),
               "#{@file_under_test} no longer has the loader calls this test names"

        flagged =
          File.cd!(@umbrella_root, fn ->
            code_injection_lines(Seal.check([@file_under_test], []))
          end)

        assert expected -- flagged == [],
               "unflagged loader lines #{inspect(expected -- flagged)} in #{@file_under_test}"
      end
    end
  end

  # The four root tasks run Code.eval_file/require_file on fixed repository paths.
  # The marker that clears each reviewed call must be line-scoped. The canonical
  # `SEAL:CODE_EVAL_OK` anywhere in a file exempts the whole file, so a later,
  # unreviewed eval elsewhere in the same task would pass SEAL silently.
  describe "reviewed root-task loader sites are exempted one line at a time" do
    for file <- ~w(lib/mix/tasks/bench.ex lib/mix/tasks/perimeter.server.ex
                   lib/mix/tasks/supply_chain.monitor.ex lib/mix/tasks/supply_chain.sbom.ex) do
      @root_file file

      test "#{Path.basename(file)}: reviewed call passes, a new eval elsewhere is flagged" do
        original = File.read!(Path.join(@umbrella_root, @root_file))
        probe_line = length(String.split(original, "\n")) + 1

        probe =
          original <>
            "defmodule SealScopeProbe do\n  def run(s), do: Code.eval_string(s)\nend\n"

        tmp = Path.join(System.tmp_dir!(), "seal_scope_#{System.unique_integer([:positive])}")
        on_exit(fn -> File.rm_rf!(tmp) end)
        File.mkdir_p!(Path.join(tmp, "lib/mix/tasks"))
        File.write!(Path.join(tmp, @root_file), probe)

        # Relative to the scratch dir, so lib_files_only/1 keeps it (a path under a
        # /tmp/ segment would be excluded).
        flagged = File.cd!(tmp, fn -> code_injection_lines(Seal.check([@root_file], [])) end)

        assert flagged == [probe_line],
               "#{@root_file}: expected only the probe on line #{probe_line}, got #{inspect(flagged)}"
      end
    end
  end

  defp loader_lines(file, needles) do
    Path.join(@umbrella_root, file)
    |> File.read!()
    |> String.split("\n")
    |> Enum.with_index(1)
    |> Enum.filter(fn {line, _} -> Enum.any?(needles, &String.contains?(line, &1)) end)
    |> Enum.map(fn {_, n} -> n end)
  end

  defp code_injection_lines(:ok), do: []

  defp code_injection_lines({:violations, vs}),
    do: for(%{check: "CODE_INJECTION", line: line} <- vs, do: line)
end
