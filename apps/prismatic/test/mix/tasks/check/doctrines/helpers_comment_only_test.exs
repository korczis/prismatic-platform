# TACH:EXEMPT - Enforcement infrastructure test
defmodule Mix.Tasks.Check.Doctrines.HelpersCommentOnlyTest do
  @moduledoc """
  Regression guard for the 2026-08-30 `mix check.doctrines` CI timeout.

  The per-file `comment_only_changes?/1` spawns 2 git subprocesses per call and
  sat inside every pillar's per-file loop — a full scan multiplied that into
  `files × pillars × 2` (~138k) processes, all answering `false` against a clean
  CI index. The fix precomputes `comment_only_staged_files/0` once per task
  invocation and hands it to pillars via `opts[:comment_only]`, making the hot
  path a pure in-memory lookup.

  These tests also pin the classifier's semantics. It never matched a real
  comment edit: `String.trim_leading(line, "+-")` strips the literal string
  `"+-"`, not the characters, so `+# comment` counted as code. The staged
  changes it DID call comment-only were all changes the ten skipping pillars
  should have checked: mode-only and binary changes, newly added empty files,
  any diff under `color.ui=always`, content lines beginning `++`/`--` mistaken
  for file headers, and added lines beginning `-` (`+-# x`). #2055 step 1
  closes every one of those, so the classifier now answers false for every
  staged change; whether real comment-only edits should be skipped is the open
  decision on #2055.

  Why `async: false`: the subprocess-bound tests count git processes through a
  PATH wrapper and the equivalence tests seed the index via `GIT_INDEX_FILE` —
  both are VM-wide environment variables that a concurrently running test
  would see too.
  """
  use ExUnit.Case, async: false

  alias Mix.Tasks.Check.Doctrines.Helpers

  @moduletag :unit

  # A GIT_DIR or GIT_WORK_TREE inherited from a hook would point `git -C <scratch>` at the
  # real repository, and the scratch `commit` would land on the developer's branch.
  @scratch_git_env [{"GIT_INDEX_FILE", nil}, {"GIT_DIR", nil}, {"GIT_WORK_TREE", nil}]

  @repo_root (case System.cmd("git", ["rev-parse", "--show-toplevel"], stderr_to_stdout: true) do
                {out, 0} -> String.trim(out)
                _ -> File.cwd!()
              end)

  @probe_rel "apps/prismatic/lib/_comment_only_tmp"
  @probe_dir Path.join(@repo_root, @probe_rel)

  defp from_repo_root(fun), do: File.cd!(@repo_root, fun)

  defp git(args) do
    System.cmd("git", ["-C", @repo_root] ++ args, stderr_to_stdout: true)
  end

  defp with_tmp_index(fun) do
    tmp_index =
      Path.join(System.tmp_dir!(), "comment_only_idx_#{:erlang.unique_integer([:positive])}")

    previous = System.get_env("GIT_INDEX_FILE")
    System.put_env("GIT_INDEX_FILE", tmp_index)

    try do
      {_, 0} = git(["read-tree", "HEAD"])
      fun.()
    after
      File.rm(tmp_index)

      if previous,
        do: System.put_env("GIT_INDEX_FILE", previous),
        else: System.delete_env("GIT_INDEX_FILE")
    end
  end

  defp stage(path, content) do
    File.write!(path, content)
    # -f: the probe lives under a gitignored test path; the index is throwaway.
    {_, 0} = git(["add", "-f", "--", path])
    :ok
  end

  # PATH wrapper that counts every git subprocess spawned while `fun` runs.
  defp count_git_spawns(fun) do
    real_git = System.find_executable("git")

    dir = Path.join(System.tmp_dir!(), "gitcount_#{:erlang.unique_integer([:positive])}")
    log = Path.join(dir, "calls.log")
    File.mkdir_p!(dir)
    File.write!(log, "")

    File.write!(Path.join(dir, "git"), """
    #!/bin/sh
    echo "$@" >> "#{log}"
    exec "#{real_git}" "$@"
    """)

    File.chmod!(Path.join(dir, "git"), 0o755)

    previous_path = System.get_env("PATH")
    System.put_env("PATH", dir <> ":" <> previous_path)

    try do
      result = fun.()
      spawns = log |> File.read!() |> String.split("\n", trim: true)
      {result, spawns}
    after
      System.put_env("PATH", previous_path)
      File.rm_rf!(dir)
    end
  end

  # The umbrella application boots during tests and its background services may
  # spawn their own git subprocesses inside a measured window. Spawn-count
  # assertions therefore match only the signature commands of the code path
  # under test — the bounds stay exact while unrelated VM noise is ignored.
  @candidate_signature "diff --cached --name-only"
  @classifier_signature "diff --cached -U0"
  @reference_signature "ls-files --error-unmatch"

  defp spawns_matching(spawns, signature) do
    Enum.filter(spawns, &String.contains?(&1, signature))
  end

  # A scratch repository whose HEAD holds `files`. Hooks and signing are off so
  # the commit cannot depend on the developer's configuration.
  defp scratch_repo(files) do
    repo =
      Path.join(System.tmp_dir!(), "comment_only_repo_#{:erlang.unique_integer([:positive])}")

    File.mkdir_p!(repo)
    on_exit(fn -> File.rm_rf!(repo) end)

    {_, 0} = System.cmd("git", ["init", "-q", "-b", "main", repo], stderr_to_stdout: true)

    for {name, content} <- files do
      File.write!(Path.join(repo, name), content)
      {_, 0} = scratch_git(repo, ["add", "--", name])
    end

    {_, 0} = scratch_git(repo, ["commit", "-q", "-m", "baseline"])
    repo
  end

  defp scratch_git(repo, args) do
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

  defp stage_in(repo, name, content) do
    File.write!(Path.join(repo, name), content)
    {_, 0} = scratch_git(repo, ["add", "--", name])
    :ok
  end

  # All three entry points must agree that `name` is NOT comment-only: the
  # per-file reference, the precomputed set, and the arity the pillars call.
  defp assert_not_comment_only(repo, name) do
    File.cd!(repo, fn ->
      set = Helpers.comment_only_staged_files()

      refute Helpers.comment_only_changes?(name), "#{name}: reference implementation"
      refute MapSet.member?(set, name), "#{name}: precomputed set"
      refute Helpers.comment_only_changes?(name, comment_only: set), "#{name}: pillar arity"
    end)
  end

  setup do
    # The scratch-repository probes must see their own index, not one a caller
    # (a hook, another test) left in the environment.
    previous_index = System.get_env("GIT_INDEX_FILE")
    System.delete_env("GIT_INDEX_FILE")

    File.mkdir_p!(@probe_dir)

    on_exit(fn ->
      File.rm_rf!(@probe_dir)

      if previous_index,
        do: System.put_env("GIT_INDEX_FILE", previous_index),
        else: System.delete_env("GIT_INDEX_FILE")
    end)

    :ok
  end

  describe "comment_only_changes?/2 with a precomputed set" do
    test "is a pure membership test — consults the set, never git" do
      # A path git has never seen: the reference implementation answers false
      # (untracked), so a `true` here proves the set alone decided.
      phantom = "no/such/dir/phantom_file.ex"

      assert Helpers.comment_only_changes?(phantom, comment_only: MapSet.new([phantom]))
      refute Helpers.comment_only_changes?(phantom, comment_only: MapSet.new())
    end

    test "spawns zero git subprocesses across files × pillars scale" do
      set = MapSet.new(["a.ex", "b.ex"])
      files = for i <- 1..100, do: "lib/file_#{i}.ex"

      {_, spawns} =
        count_git_spawns(fn ->
          # 100 files × 20 simulated pillar consultations
          for _pillar <- 1..20, file <- files do
            Helpers.comment_only_changes?(file, comment_only: set)
          end
        end)

      assert spawns_matching(spawns, @reference_signature) == []
      assert spawns_matching(spawns, @classifier_signature) == []
      assert spawns_matching(spawns, @candidate_signature) == []
    end

    test "falls back to the per-file reference implementation without the key" do
      # Untracked file → reference implementation says false via its ls-files gate.
      refute Helpers.comment_only_changes?("no/such/dir/phantom_file.ex", [])
    end
  end

  describe "comment_only_staged_files/0 subprocess bound" do
    test "clean index costs exactly one git subprocess" do
      {result, spawns} =
        with_tmp_index(fn ->
          count_git_spawns(fn -> from_repo_root(&Helpers.comment_only_staged_files/0) end)
        end)

      assert result == MapSet.new()
      assert length(spawns_matching(spawns, @candidate_signature)) == 1
      # Clean index → no candidates → the per-file classifier never runs.
      assert spawns_matching(spawns, @classifier_signature) == []
    end

    test "cost is 1 + staged files, independent of consumers" do
      comment_file = Path.join(@probe_dir, "comment_only.ex")
      code_file = Path.join(@probe_dir, "code.ex")

      {_result, spawns} =
        with_tmp_index(fn ->
          stage(comment_file, "# only a comment\n")
          stage(code_file, "defmodule CommentOnlyProbe do\nend\n")
          count_git_spawns(fn -> from_repo_root(&Helpers.comment_only_staged_files/0) end)
        end)

      # 1 name-only listing + 1 per-file classifier diff per staged file.
      assert length(spawns_matching(spawns, @candidate_signature)) == 1
      assert length(spawns_matching(spawns, @classifier_signature)) == 2
    end
  end

  describe "semantic equivalence with comment_only_changes?/1" do
    test "comment-only added lines still count as code — both implementations agree" do
      # Pins the latent classifier behavior (see moduledoc): `+# comment` is
      # treated as a code line, so even a purely-comment staged file is NOT
      # comment-only. If someone "fixes" the classifier, this test forces the
      # equivalence question into the open instead of letting the two paths
      # silently diverge.
      comment_rel = Path.join(@probe_rel, "comment_only.ex")
      code_rel = Path.join(@probe_rel, "code.ex")

      with_tmp_index(fn ->
        stage(Path.join(@repo_root, comment_rel), "# only a comment\n\n")
        stage(Path.join(@repo_root, code_rel), "defmodule CommentOnlyProbe do\nend\n")

        from_repo_root(fn ->
          set = Helpers.comment_only_staged_files()

          # Reference implementation (per-file git) as the oracle.
          refute Helpers.comment_only_changes?(comment_rel)
          refute Helpers.comment_only_changes?(code_rel)

          # Precomputed set agrees.
          refute MapSet.member?(set, comment_rel)
          refute MapSet.member?(set, code_rel)

          # And the arity the pillars call agrees too.
          refute Helpers.comment_only_changes?(comment_rel, comment_only: set)
          refute Helpers.comment_only_changes?(code_rel, comment_only: set)
        end)
      end)
    end

    test "comment-only edit inside a tracked file: both say false" do
      # The real comment-only shape. Still not skipped: #2055 step 1 widens
      # nothing, and the decision to skip such edits is still open.
      repo = scratch_repo(%{"probe.ex" => "defmodule Probe do\nend\n"})
      stage_in(repo, "probe.ex", "# a new comment\ndefmodule Probe do\nend\n")

      assert_not_comment_only(repo, "probe.ex")
    end
  end

  describe "#2055 step 1: no-content and rewritten diffs are not comment-only" do
    # Every case below answered `true` before the fix, so all ten pillars that
    # consult the classifier skipped the file. Each probe runs in its own
    # scratch repository so `git diff --cached` has a defined HEAD.

    test "mode-only staged change" do
      repo = scratch_repo(%{"mode_probe.ex" => "defmodule ModeProbe do\nend\n"})
      {_, 0} = scratch_git(repo, ["update-index", "--chmod=+x", "mode_probe.ex"])

      assert_not_comment_only(repo, "mode_probe.ex")
    end

    test "binary content modification" do
      # `Binary files a/x and b/x differ`: a real content change with no hunk.
      repo = scratch_repo(%{"blob.bin" => <<0, 1, 2, 3>>})
      stage_in(repo, "blob.bin", <<0, 9, 8, 7>>)

      assert_not_comment_only(repo, "blob.bin")
    end

    test "newly added empty file" do
      # `new file mode` with no hunk.
      repo = scratch_repo(%{"keep.ex" => "defmodule Keep do\nend\n"})
      stage_in(repo, "empty.ex", "")

      assert_not_comment_only(repo, "empty.ex")
    end

    test "a code change under color.ui=always" do
      # Forced colour prefixes every diff line with an escape sequence, so no
      # line began with `+`/`-` and every staged file read as comment-only.
      repo = scratch_repo(%{"probe.ex" => "defmodule Probe do\nend\n"})
      {_, 0} = scratch_git(repo, ["config", "color.ui", "always"])
      {_, 0} = scratch_git(repo, ["config", "color.diff", "always"])
      stage_in(repo, "probe.ex", "defmodule Probe do\n  def x, do: 1\nend\n")

      assert_not_comment_only(repo, "probe.ex")
    end

    test "a removed line whose text begins with -- is content, not a header" do
      # The diff line is `--- legacy`, which the old prefix filter took for the
      # `--- a/file` header and dropped, leaving nothing to classify.
      repo = scratch_repo(%{"probe.ex" => "-- legacy\ndefmodule Probe do\nend\n"})
      stage_in(repo, "probe.ex", "defmodule Probe do\nend\n")

      assert_not_comment_only(repo, "probe.ex")
    end

    test "an added line whose text begins with - is not a comment" do
      # Diff line `+-# x`: the literal "+-" strip left `# x`, a "comment".
      repo = scratch_repo(%{"probe.ex" => "defmodule Probe do\nend\n"})
      stage_in(repo, "probe.ex", "defmodule Probe do\nend\n-# x\n")

      assert_not_comment_only(repo, "probe.ex")
    end
  end

  describe "semantic equivalence with comment_only_changes?/1 (tracked, unstaged)" do
    test "tracked file with no staged change: both say false" do
      tracked = "apps/prismatic/lib/mix/tasks/check/doctrines/helpers.ex"

      with_tmp_index(fn ->
        from_repo_root(fn ->
          set = Helpers.comment_only_staged_files()
          refute Helpers.comment_only_changes?(tracked)
          refute MapSet.member?(set, tracked)
          refute Helpers.comment_only_changes?(tracked, comment_only: set)
        end)
      end)
    end
  end
end
