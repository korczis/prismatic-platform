# TACH:EXEMPT - Enforcement infrastructure test
defmodule Mix.Tasks.Check.Doctrines.HelpersStagedFilesTest do
  @moduledoc """
  Guards the input set of `mix check.doctrines --changed`.

  🇨🇿 **Proč tenhle modul existuje**: `staged_files/0` rozhoduje, NAD ČÍM se
  pilíře pouští. Do 2026-08-16 vracel při jakémkoli nenulovém exitu gitu prázdný
  seznam — osm pilířů proběhlo nad nulou souborů, všechny vrátily `:ok` a brána
  vypsala „All pillars passed". Selhání bylo bajt po bajtu k nerozeznání od
  úspěchu. Testy níž drží obě větve: úspěšná pořád vrací seznam souborů, chybová
  MUSÍ vyhodit výjimku.

  `async: false`: driving a real git failure means setting `GIT_DIR` for the VM,
  which every concurrently running test's git call would inherit.
  """
  use ExUnit.Case, async: false

  alias Mix.Tasks.Check.Doctrines.Helpers
  alias Mix.Tasks.Check.Doctrines.Helpers.GitCommandError

  @moduletag :unit

  # Inherited git environment is the hazard this whole file is about: a
  # GIT_INDEX_FILE or GIT_DIR left behind by a sibling test would point the
  # helper at a foreign index and make every assertion below meaningless.
  @git_env ~w(GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_CONFIG_COUNT
              GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0)

  setup do
    previous = Enum.map(@git_env, fn key -> {key, System.get_env(key)} end)
    Enum.each(@git_env, &System.delete_env/1)

    on_exit(fn -> restore_env(previous) end)
    :ok
  end

  defp restore_env(previous) do
    Enum.each(previous, fn
      {key, nil} -> System.delete_env(key)
      {key, value} -> System.put_env(key, value)
    end)
  end

  # Sets env for the duration of `fun` and restores it even if `fun` raises —
  # assert_raise/3 re-raises nothing, but a genuinely broken helper might, and a
  # leaked GIT_DIR would silently redirect every later test's git calls.
  defp with_env(vars, fun) do
    previous = Enum.map(vars, fn {key, _} -> {key, System.get_env(key)} end)

    try do
      Enum.each(vars, fn {key, value} -> System.put_env(key, value) end)
      fun.()
    after
      restore_env(previous)
    end
  end

  # A throwaway repository, so the developer's own index is never touched.
  defp scratch_repo do
    repo = Path.join(System.tmp_dir!(), "staged_files_#{:erlang.unique_integer([:positive])}")
    File.mkdir_p!(repo)
    on_exit(fn -> File.rm_rf!(repo) end)

    {_, 0} = System.cmd("git", ["init", "-q", "-b", "main", repo], stderr_to_stdout: true)
    repo
  end

  # Identity and hook path are pinned per-invocation: the scratch repo otherwise
  # inherits global config, and a developer with `core.hooksPath` set would run
  # this repository's whole commit gauntlet against a two-line probe file.
  defp git_in(repo, args) do
    config = [
      "-C",
      repo,
      "-c",
      "user.email=test@example.invalid",
      "-c",
      "user.name=doctrine-test",
      "-c",
      "commit.gpgsign=false",
      "-c",
      "core.hooksPath=/dev/null"
    ]

    System.cmd("git", config ++ args, stderr_to_stdout: true)
  end

  describe "staged_files/0 success path" do
    test "returns the staged paths" do
      repo = scratch_repo()

      File.write!(Path.join(repo, "added.ex"), "defmodule Added do\nend\n")
      File.write!(Path.join(repo, "kept.ex"), "defmodule Kept do\nend\n")
      {_, 0} = git_in(repo, ["add", "--", "added.ex", "kept.ex"])

      files = File.cd!(repo, &Helpers.staged_files/0)

      assert "added.ex" in files
      assert "kept.ex" in files
    end

    test "reports modifications but not deletions" do
      repo = scratch_repo()

      File.write!(Path.join(repo, "modified.ex"), "defmodule Modified do\nend\n")
      File.write!(Path.join(repo, "removed.ex"), "defmodule Removed do\nend\n")
      {_, 0} = git_in(repo, ["add", "--", "modified.ex", "removed.ex"])
      {_, 0} = git_in(repo, ["commit", "-m", "base"])

      File.write!(Path.join(repo, "modified.ex"), "defmodule Modified do\n  def a, do: 1\nend\n")
      File.rm!(Path.join(repo, "removed.ex"))
      {_, 0} = git_in(repo, ["add", "-A", "--", "modified.ex", "removed.ex"])

      files = File.cd!(repo, &Helpers.staged_files/0)

      assert "modified.ex" == Enum.find(files, &(&1 == "modified.ex"))

      # `D` is excluded on purpose: the pillars would read "" for a path that no
      # longer exists, scanning nothing while counting it as covered.
      refute "removed.ex" in files
    end

    test "includes a file renamed in the same commit that edits it" do
      # The second defect fixed on 2026-08-16: `--diff-filter=ACM` dropped `R`,
      # so `git mv` + edit produced a single R entry that no pillar ever saw.
      repo = scratch_repo()
      body = Enum.map_join(1..20, "\n", &"  def f#{&1}, do: #{&1}")

      File.write!(Path.join(repo, "before.ex"), "defmodule Renamed do\n#{body}\nend\n")
      {_, 0} = git_in(repo, ["add", "--", "before.ex"])
      {_, 0} = git_in(repo, ["commit", "-m", "base"])

      {_, 0} = git_in(repo, ["mv", "before.ex", "after.ex"])
      # Edited too, but kept similar enough that git still calls it a rename.
      File.write!(Path.join(repo, "after.ex"), "defmodule Renamed do\n#{body}\n  # edit\nend\n")
      {_, 0} = git_in(repo, ["add", "--", "after.ex"])

      # Pin rename detection on for the helper's own bare `git` call, so the
      # assertion tests the diff-filter rather than the developer's
      # `diff.renames` setting. Env config, not a `git config` write.
      files =
        with_env(
          [
            {"GIT_CONFIG_COUNT", "1"},
            {"GIT_CONFIG_KEY_0", "diff.renames"},
            {"GIT_CONFIG_VALUE_0", "true"}
          ],
          fn -> File.cd!(repo, &Helpers.staged_files/0) end
        )

      assert "after.ex" in files, "a renamed-and-edited file must still be checked"
    end
  end

  describe "staged_files/0 failure path" do
    # MUTATION CHECK — restore the original `_ -> []` branch and this test
    # reports: "expected exception Mix.Tasks.Check.Doctrines.Helpers.GitCommandError
    # but nothing was raised". It fails, which is the point: the success-path
    # tests above pass either way, because the pre-fix code was indistinguishable
    # from a healthy run whenever git worked. Only this test can tell the two
    # apart, so it is the one that has to stay red under the mutation.
    test "raises instead of reporting an empty staged set" do
      not_a_repo =
        Path.join(
          System.tmp_dir!(),
          "staged_files_not_a_repo_#{:erlang.unique_integer([:positive])}"
        )

      File.mkdir_p!(not_a_repo)
      on_exit(fn -> File.rm_rf!(not_a_repo) end)

      # GIT_DIR overrides repository discovery for every git call regardless of
      # cwd — exactly the shape of the 2026-08-16 incident, where a hook exported
      # it and the gate went on reporting green.
      error =
        with_env([{"GIT_DIR", not_a_repo}], fn ->
          assert_raise GitCommandError, fn -> Helpers.staged_files() end
        end)

      assert error.exit_status != 0
      assert error.command =~ "diff --cached"

      # Git's own diagnosis must survive into the message; the pre-fix `_ -> []`
      # branch discarded it entirely.
      assert error.output != ""
      assert error.message =~ "could not determine its input set"
      assert error.message =~ "no pillar has been checked"
      assert error.message =~ String.trim(hd(String.split(error.output, "\n")))
    end

    test "the empty staged set and the failed one are distinguishable" do
      # An honestly empty index must still return [] — the fix must not turn
      # "nothing staged" into an error, or every pre-commit run on an empty index
      # would block.
      repo = scratch_repo()

      assert File.cd!(repo, &Helpers.staged_files/0) == []
    end
  end
end
