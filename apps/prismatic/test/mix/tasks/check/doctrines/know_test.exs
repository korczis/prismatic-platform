# TACH:EXEMPT - Enforcement infrastructure test
defmodule Mix.Tasks.Check.Doctrines.KnowTest do
  @moduledoc """
  Subprocess-bound regression guard for the KNOW pillar.

  `Know.check/2` used to spawn `git diff --cached --diff-filter=A --name-only`
  INSIDE its `Enum.filter` closure — the identical, unparameterized command
  re-executed once per candidate file (~6.9k subprocesses on a full scan).
  Same N+1 process class as the `comment_only_changes?/1` amplification behind
  the 2026-08-30 CI timeout; see helpers_comment_only_test.exs for that guard.

  The staged-added list is invariant for a run, so it must be discovered once:
  these tests pin the git subprocess count at exactly 1 regardless of how many
  files the pillar is asked to judge.

  Why `async: false`: the spawn counter works by prepending a PATH wrapper for
  the whole VM; a concurrently running test would see (and pollute) it too.
  """
  use ExUnit.Case, async: false

  alias Mix.Tasks.Check.Doctrines.Know

  @moduletag :unit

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
end
