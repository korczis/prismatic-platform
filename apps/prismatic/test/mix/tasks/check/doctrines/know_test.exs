# TACH:EXEMPT - Enforcement infrastructure test
defmodule Mix.Tasks.Check.Doctrines.KnowTest do
  @moduledoc """
  Subprocess-bound regression guard for the KNOW pillar.

  `Know.check/2` used to spawn `git diff --cached --diff-filter=A --name-only`
  INSIDE its `Enum.filter` closure — the identical, unparameterized command
  re-executed once per candidate file (~6.9k subprocesses on a full scan).
  Same N+1 process class as the per-file comment-only probe behind the
  2026-08-30 CI timeout; that probe is gone (#2055), and
  helpers_comment_only_test.exs now guards that the pillars that used it spawn
  no per-file git process in a full scan.

  The staged-added list is invariant for a run, so it must be discovered once:
  these tests pin the git subprocess count at exactly 1 regardless of how many
  files the pillar is asked to judge.

  Why `async: false`: the spawn counter works by prepending a PATH wrapper for
  the whole VM; a concurrently running test would see (and pollute) it too.
  """
  use ExUnit.Case, async: false

  alias Mix.Tasks.Check.Doctrines.Know

  @moduletag :unit

  # A GIT_DIR or GIT_WORK_TREE inherited from a hook would point `git -C <scratch>` at the
  # real repository, and the scratch `commit` would land on the developer's branch.
  @scratch_git_env [{"GIT_INDEX_FILE", nil}, {"GIT_DIR", nil}, {"GIT_WORK_TREE", nil}]

  # PATH wrapper that counts every git subprocess spawned while `fun` runs.
  defp count_git_spawns(fun) do
    real_git = System.find_executable("git")

    dir = Path.join(System.tmp_dir!(), "gitcount_know_#{:erlang.unique_integer([:positive])}")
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

  # Paths that pass Helpers.lib_files_only/1 but can never appear in the
  # staged-added list, so the check's verdict is :ok independent of whatever
  # the developer running this suite happens to have staged.
  defp probe_files(n) do
    for i <- 1..n, do: "apps/know_probe_app/lib/know_probe_#{i}.ex"
  end

  # The umbrella application boots during tests and its background services
  # (telemetry, resource monitors) may spawn their own git subprocesses inside
  # the measured window. The bound therefore counts only THIS code path's
  # signature command — still an exact bound, immune to unrelated VM noise.
  @know_signature "diff --cached --diff-filter=A --name-only"

  defp know_spawns(spawns), do: Enum.filter(spawns, &String.contains?(&1, @know_signature))

  describe "check/2 subprocess bound" do
    test "spawns exactly one git subprocess regardless of file count" do
      {result, spawns} = count_git_spawns(fn -> Know.check(probe_files(500), []) end)

      assert result == :ok
      assert length(know_spawns(spawns)) == 1
    end

    test "subprocess count is identical for 1, 100, and 1000 files" do
      counts =
        for n <- [1, 100, 1000] do
          {_, spawns} = count_git_spawns(fn -> Know.check(probe_files(n), []) end)
          length(know_spawns(spawns))
        end

      assert counts == [1, 1, 1]
    end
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

  describe "added-file membership (#2050)" do
    # Once the pillars see umbrella-root files, a root `lib/x.ex` is a substring
    # of every added `apps/<app>/lib/x.ex`. Substring membership judged the
    # modified root file as new and charged it with a KNOW violation.
    setup do
      # The code under test runs git with the VM's environment, so a GIT_DIR,
      # GIT_WORK_TREE or GIT_INDEX_FILE inherited from a hook must not reach it.
      previous = Map.new(@scratch_git_env, fn {var, _} -> {var, System.get_env(var)} end)
      Enum.each(previous, fn {var, _} -> System.delete_env(var) end)

      repo = Path.join(System.tmp_dir!(), "know_repo_#{:erlang.unique_integer([:positive])}")
      File.mkdir_p!(Path.join(repo, "lib/probe"))
      File.mkdir_p!(Path.join(repo, "apps/probe_app/lib/probe"))

      on_exit(fn ->
        File.rm_rf!(repo)

        Enum.each(previous, fn
          {var, nil} -> System.delete_env(var)
          {var, value} -> System.put_env(var, value)
        end)
      end)

      {_, 0} = scratch_git(repo, ["init", "-q", "-b", "main"])
      {:ok, repo: repo}
    end

    test "a modified root file is not new when an app file shares its suffix", %{repo: repo} do
      root_rel = "lib/probe/widget.ex"
      app_rel = "apps/probe_app/lib/probe/widget.ex"

      # Tracked root module in a domain no glossary covers, then modified.
      File.write!(Path.join(repo, root_rel), "defmodule Knowprobe.Qzxv do\nend\n")
      {_, 0} = scratch_git(repo, ["add", "--", root_rel])
      {_, 0} = scratch_git(repo, ["commit", "-q", "-m", "base"])
      modified = "defmodule Knowprobe.Qzxv do\n  def a, do: 1\nend\n"
      File.write!(Path.join(repo, root_rel), modified)
      {_, 0} = scratch_git(repo, ["add", "--", root_rel])

      # The genuinely new app file carries its own exemption, so any violation
      # can only come from the root file being misjudged as added.
      app_source = "# KNOW:EXEMPT\ndefmodule Knowprobe.Qzxv2 do\nend\n"
      File.write!(Path.join(repo, app_rel), app_source)
      {_, 0} = scratch_git(repo, ["add", "--", app_rel])

      assert File.cd!(repo, fn -> Know.check([root_rel, app_rel], []) end) == :ok
    end

    test "a genuinely added root module is still judged", %{repo: repo} do
      # Positive control: exact matching must not hide real additions.
      root_rel = "lib/probe/gadget.ex"
      File.write!(Path.join(repo, root_rel), "defmodule Knowprobe.Qzxv do\nend\n")
      {_, 0} = scratch_git(repo, ["add", "--", root_rel])

      assert {:violations, [%{file: ^root_rel, check: "MISSING_GLOSSARY"}]} =
               File.cd!(repo, fn -> Know.check([root_rel], []) end)
    end
  end
end
