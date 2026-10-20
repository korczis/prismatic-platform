# TACH:EXEMPT - Enforcement infrastructure test
defmodule Mix.Tasks.Check.Doctrines.HelpersChangedModeTest do
  @moduledoc """
  Exercises the whole `--changed` path, not just the diff arithmetic.

  🇨🇿 Proč samostatný modul a `async: false`: seedování vlastního indexu jde přes
  `GIT_INDEX_FILE`, což je proměnná prostředí celé VM. Kdyby tyhle testy běžely
  souběžně s ostatními, viděly by ty ostatní cizí index — a kontroly, které si
  sahají na `git diff`, by se chovaly nesmyslně. Reálného indexu vývojáře se
  přitom nedotkneme vůbec.
  """
  use ExUnit.Case, async: false

  alias Mix.Tasks.Check.Doctrines.Helpers

  @moduletag :unit

  # Tests run with the app directory as cwd, so a repo-relative path would be
  # created under apps/prismatic/apps/... — that is exactly how the stray nested
  # tree quarantined on 2026-07-27 came to exist. Resolve against the repo root.
  @repo_root (case System.cmd("git", ["rev-parse", "--show-toplevel"], stderr_to_stdout: true) do
                {out, 0} -> String.trim(out)
                _ -> File.cwd!()
              end)

  # Repo-relative, exactly as the doctrine tasks receive paths in production.
  @probe_rel "apps/prismatic/lib/_zero_changed_mode_tmp"
  @probe_dir Path.join(@repo_root, @probe_rel)

  # Production runs the pillars with the repo root as cwd; the helper resolves
  # both file reads and `git show :<path>` relative to it. Calling it from the
  # app directory would silently fall back to working-tree content and let a test
  # pass without exercising the index at all.
  defp from_repo_root(fun), do: File.cd!(@repo_root, fun)

  # A GIT_DIR or GIT_WORK_TREE inherited from a hook would make `git -C <scratch>`
  # and the helper's own git calls act on the real repository: the scratch
  # `commit` would land on the developer's branch and the scratch `config` would
  # be written into the real repository's config. Every scratch git call clears
  # them, and the setup below clears them in the VM for the helper's calls.
  @scratch_git_env [{"GIT_INDEX_FILE", nil}, {"GIT_DIR", nil}, {"GIT_WORK_TREE", nil}]

  setup do
    tmp_index = Path.join(System.tmp_dir!(), "zero_idx_#{:erlang.unique_integer([:positive])}")
    previous = Map.new(@scratch_git_env, fn {var, _} -> {var, System.get_env(var)} end)
    System.delete_env("GIT_DIR")
    System.delete_env("GIT_WORK_TREE")

    File.mkdir_p!(@probe_dir)

    on_exit(fn ->
      File.rm(tmp_index)
      File.rm_rf!(@probe_dir)

      Enum.each(previous, fn
        {var, nil} -> System.delete_env(var)
        {var, value} -> System.put_env(var, value)
      end)
    end)

    {:ok, tmp_index: tmp_index}
  end

  defp stage_into(index, path, content) do
    File.write!(path, content)

    System.put_env("GIT_INDEX_FILE", index)
    {_, 0} = git(["read-tree", "HEAD"])
    # -f: the probe lives under a gitignored test path. Forcing is safe because
    # this is a throwaway index, never the developer's.
    {_, 0} = git(["add", "-f", "--", path])
    :ok
  end

  defp git(args) do
    System.cmd("git", ["-C", @repo_root] ++ args, stderr_to_stdout: true)
  end

  # A throwaway repository with its own HEAD, so a test can control what "already
  # committed" means without touching the developer's tree.
  defp scratch_repo do
    repo = Path.join(System.tmp_dir!(), "zero_repo_#{:erlang.unique_integer([:positive])}")
    File.mkdir_p!(repo)
    on_exit(fn -> File.rm_rf!(repo) end)

    {_, 0} =
      System.cmd("git", ["init", "-q", "-b", "main", repo],
        stderr_to_stdout: true,
        env: @scratch_git_env
      )

    repo
  end

  # Identity and hook path are pinned per-invocation: the scratch repo inherits
  # global config otherwise, and a developer with `core.hooksPath` set would run
  # this repo's gauntlet against a two-line probe file.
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

    System.cmd("git", config ++ args, stderr_to_stdout: true, env: @scratch_git_env)
  end

  describe "scannable_lines/2 in changed mode" do
    test "numbers the added lines as they sit in the file", %{tmp_index: index} do
      rel = Path.join(@probe_rel, "changed_probe.ex")
      path = Path.join(@repo_root, rel)

      stage_into(index, path, """
      defmodule Probe do
        def one, do: 1
        def two, do: 2
      end
      """)

      lines = from_repo_root(fn -> Helpers.scannable_lines(rel, changed: true) end)

      # A brand-new file is added in full, so all four content lines come back.
      # The trailing element that splitting on "\n" produces is not a line the
      # diff added, so it is correctly absent. The numbering must match the file
      # rather than restarting per hunk.
      assert Enum.map(lines, fn {line, _text} -> line end) == Enum.to_list(1..4)
      assert {2, "  def one, do: 1"} in lines
      assert {4, "end"} in lines
    end

    test "returns only the lines the diff actually adds", %{tmp_index: index} do
      rel = Path.join(@probe_rel, "partial_probe.ex")
      path = Path.join(@repo_root, rel)

      # First state, staged and committed into the throwaway index's tree.
      stage_into(index, path, """
      defmodule Partial do
        def untouched, do: :same
      end
      """)

      # Now append a line and restage: only that line is "added".
      File.write!(path, """
      defmodule Partial do
        def untouched, do: :same
        def added_later, do: :new
      end
      """)

      {_, 0} = git(["add", "-f", "--", path])

      lines = from_repo_root(fn -> Helpers.scannable_lines(rel, changed: true) end)
      texts = Enum.map(lines, fn {_line, text} -> text end)

      # The whole file is still new relative to HEAD, so everything is added —
      # what matters is that the numbering is absolute and the new line is at 3.
      assert {3, "  def added_later, do: :new"} in lines
      assert "  def untouched, do: :same" in texts
    end

    test "narrows to the changed lines of an existing file" do
      # The other cases stage brand-new paths, where the diff adds the whole file
      # and narrowing is indistinguishable from returning everything. This one
      # needs a file that already exists in HEAD, so only the touched lines may
      # come back — and at their real positions.
      #
      # 🇨🇿 Proč vlastní repo: `git diff --cached` porovnává index proti HEAD, takže
      # „soubor už v HEADu je" nejde nasimulovat jen přes GIT_INDEX_FILE — musel by
      # se sáhnout na verzovaný soubor v pracovní kopii. To se tu dřív dělalo a je
      # to past: když test spadne tvrdě (nebo běží souběžná session s `git add -A`),
      # zůstane po něm cizí obsah ve verzovaném souboru. Scratch repo má vlastní
      # HEAD, takže se reálného stromu nedotkne vůbec.
      # The helper shells out to git; a GIT_INDEX_FILE left over from a sibling
      # test would point it at the main repo's throwaway index instead of the
      # scratch repo's own. setup/0 restores the original value on exit.
      System.delete_env("GIT_INDEX_FILE")

      repo = scratch_repo()
      rel = "probe.ex"
      path = Path.join(repo, rel)

      base = """
      defmodule Existing do
        def untouched, do: :same
      end
      """

      File.write!(path, base)
      {_, 0} = git_in(repo, ["add", "--", rel])
      {_, 0} = git_in(repo, ["commit", "-m", "base"])

      probe = "  # staged-probe-#{System.unique_integer([:positive])}"

      modified =
        base
        |> String.split("\n")
        |> List.insert_at(1, probe)
        |> Enum.join("\n")

      File.write!(path, modified)
      {_, 0} = git_in(repo, ["add", "--", rel])

      scanned = File.cd!(repo, fn -> Helpers.scannable_lines(rel, changed: true) end)
      texts = Enum.map(scanned, fn {_line, text} -> text end)

      assert probe in texts, "the inserted line must be scanned"
      assert {2, probe} in scanned, "and reported at its real position"

      # Untouched lines must not be scanned — that is the whole point of
      # --changed mode, and returning them would resurrect pre-existing
      # violations in code nobody edited.
      refute "defmodule Existing do" in texts
      refute "  def untouched, do: :same" in texts
      assert length(scanned) == 1
    end

    test "falls back to the whole file when nothing is staged for it" do
      rel = Path.join(@probe_rel, "unstaged_probe.ex")
      path = Path.join(@repo_root, rel)
      File.write!(path, "defmodule Unstaged do\nend\n")

      lines = from_repo_root(fn -> Helpers.scannable_lines(rel, changed: true) end)

      # Scanning nothing would silently disable the pillar for this file.
      assert Enum.any?(lines, fn {_line, text} -> text == "defmodule Unstaged do" end)
    end

    test "scan_source/2 hands back the whole file, index-side in changed mode",
         %{tmp_index: index} do
      # Context-sensitive pillars (SEAL marker scoping, PERF's N+1 tracking) need
      # the full text; narrowing happens afterwards via only_changed_lines/3.
      rel = Path.join(@probe_rel, "scan_source_probe.ex")
      path = Path.join(@repo_root, rel)

      stage_into(index, path, "defmodule Staged do\n  def a, do: 1\nend\n")
      File.write!(path, "defmodule WorkingTree do\nend\n")

      staged = from_repo_root(fn -> Helpers.scan_source(rel, changed: true) end)
      full = from_repo_root(fn -> Helpers.scan_source(rel, []) end)

      # Changed mode judges what is about to be committed, so it must read the
      # index — and it must return every line, not only the added ones.
      assert staged =~ "defmodule Staged do"
      assert staged =~ "  def a, do: 1"
      refute staged =~ "WorkingTree"

      assert full =~ "defmodule WorkingTree do"
      refute full =~ "Staged"
    end

    test "full-scan mode ignores the index entirely", %{tmp_index: index} do
      rel = Path.join(@probe_rel, "full_scan_probe.ex")
      path = Path.join(@repo_root, rel)

      stage_into(index, path, "defmodule Staged do\nend\n")
      # Working tree diverges from what was staged.
      File.write!(path, "defmodule WorkingTree do\n  def extra, do: :yes\nend\n")

      lines = from_repo_root(fn -> Helpers.scannable_lines(rel, []) end)
      texts = Enum.map(lines, fn {_line, text} -> text end)

      assert "defmodule WorkingTree do" in texts
      refute "defmodule Staged do" in texts
    end
  end

  describe "only_changed_lines/3" do
    setup do
      System.delete_env("GIT_INDEX_FILE")
      repo = scratch_repo()
      rel = "narrow.ex"
      path = Path.join(repo, rel)

      File.write!(path, "line1\nline2\nline3\n")
      {_, 0} = git_in(repo, ["add", "--", rel])
      {_, 0} = git_in(repo, ["commit", "-m", "base"])

      # Touch line 2 only.
      File.write!(path, "line1\nline2 edited\nline3\n")
      {_, 0} = git_in(repo, ["add", "--", rel])

      {:ok, repo: repo, rel: rel}
    end

    defp violation_at(file, line), do: Helpers.violation(file, "CHECK", "msg", :seal, line)

    test "keeps violations on touched lines and drops the rest", ctx do
      violations = Enum.map([1, 2, 3], &violation_at(ctx.rel, &1))

      kept =
        File.cd!(ctx.repo, fn ->
          Helpers.only_changed_lines(violations, ctx.rel, changed: true)
        end)

      assert Enum.map(kept, & &1.line) == [2]
    end

    test "keeps file-scope violations, which have no line to match" do
      # A staged file is this commit's responsibility even for findings that do
      # not point at a line; dropping them would silently disable whole checks.
      repo = scratch_repo()
      rel = "filescope.ex"
      File.write!(Path.join(repo, rel), "a\nb\n")
      {_, 0} = git_in(repo, ["add", "--", rel])

      file_scope = Helpers.violation(rel, "CHECK", "msg", :seal, nil)

      kept =
        File.cd!(repo, fn -> Helpers.only_changed_lines([file_scope], rel, changed: true) end)

      assert kept == [file_scope]
    end

    test "full-scan mode keeps everything", ctx do
      violations = Enum.map([1, 2, 3], &violation_at(ctx.rel, &1))

      kept = File.cd!(ctx.repo, fn -> Helpers.only_changed_lines(violations, ctx.rel, []) end)

      assert kept == violations
    end

    test "keeps everything when the file has no staged diff to narrow by", ctx do
      # Unstaged or untracked: narrowing to an empty set would report nothing at
      # all, which reads as "clean" instead of "unknown".
      violations = Enum.map([1, 2, 3], &violation_at("absent.ex", &1))

      kept =
        File.cd!(ctx.repo, fn ->
          Helpers.only_changed_lines(violations, "absent.ex", changed: true)
        end)

      assert kept == violations
    end
  end

  describe "changed_line_numbers/1 under a colouring git config (#2118)" do
    setup do
      System.delete_env("GIT_INDEX_FILE")
      :ok
    end

    test "still finds the hunks when color.diff=always is configured" do
      repo = scratch_repo()
      rel = "colour.ex"
      path = Path.join(repo, rel)

      File.write!(path, "line1\nline2\nline3\n")
      {_, 0} = git_in(repo, ["add", "--", rel])
      {_, 0} = git_in(repo, ["commit", "-m", "base"])

      File.write!(path, "line1\nline2 edited\nline3\n")
      {_, 0} = git_in(repo, ["add", "--", rel])

      # Repository-local, so the helper's own git call reads it exactly as it would
      # read a developer's global setting.
      {_, 0} = git_in(repo, ["config", "color.diff", "always"])

      # Control: the setting really colours this repository's diff, so the
      # assertion below exercises the escape-coded case.
      {coloured, 0} = git_in(repo, ["diff", "--cached", "-U0", "--", rel])
      assert coloured =~ "\e["

      # Without --no-color no `@@` header is recognised and the result is nil,
      # which callers read as "no staged diff" and scan the whole file.
      assert File.cd!(repo, fn -> Helpers.changed_line_numbers(rel) end) == MapSet.new([2])
    end

    test "scratch git calls never reach a repository named by an inherited GIT_DIR" do
      # Stands in for the developer's repository when a hook leaks GIT_DIR.
      decoy = scratch_repo()
      decoy_git_dir = Path.join(decoy, ".git")
      System.put_env("GIT_DIR", decoy_git_dir)

      repo = scratch_repo()
      File.write!(Path.join(repo, "a.ex"), "a\n")
      {_, 0} = git_in(repo, ["add", "--", "a.ex"])
      {_, 0} = git_in(repo, ["commit", "-q", "-m", "base"])
      {_, 0} = git_in(repo, ["config", "color.diff", "always"])

      System.delete_env("GIT_DIR")

      # The commit and the config landed in the scratch repository only.
      assert {_, 0} = git_in(repo, ["rev-parse", "--verify", "HEAD"])
      assert {_, status} = git_in(decoy, ["rev-parse", "--verify", "HEAD"])
      assert status != 0
      assert {_, 1} = git_in(decoy, ["config", "--local", "color.diff"])
    end
  end
end
