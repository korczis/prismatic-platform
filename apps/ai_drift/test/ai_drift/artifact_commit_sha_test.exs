defmodule AiDrift.ArtifactCommitShaTest do
  @moduledoc """
  Regression guard for `AiDrift.Artifact` commit-sha detection when `git` cannot
  be run at all.

  `detect_commit_sha/0` shells out to `git rev-parse HEAD`. A non-zero exit is
  handled by its `case`, but `System.cmd/3` also *raises* when the executable is
  not on PATH — `ErlangError` with `:enoent`. Stamping an artifact outside a git
  checkout, or in a container without git installed, is an ordinary situation and
  must yield `commit_sha: nil` rather than crashing the caller.

  That clause used to be a bare `rescue _ ->`, which caught every exception
  raised anywhere in the function and reported all of them as "no commit sha".
  It is now typed to `[ErlangError, SystemLimitError, ArgumentError]` — the set
  reachable from that call site with its fixed arguments.

  `SystemLimitError` earns its place and is the easy one to leave out:
  `System.cmd/3` shells out through `:erlang.open_port`, which raises it under
  port or process exhaustion. `stamp/2` calls `detect_commit_sha/0`
  unconditionally on every artifact, so omitting it would turn a graceful
  `commit_sha: nil` into a crash on a hot path precisely when the system is
  already under pressure — a strictly worse outcome than the bare rescue it
  replaced.

  Scope, stated plainly: these tests pin the *behaviour that must not change* —
  git-absent still returns nil, and stamping never raises. They do NOT prove the
  narrowing, because there is no way to inject an unrelated exception into
  `System.cmd/3` from outside the module. The narrowing is enforced by the ZERO
  bare-rescue ratchet, which is what fails if someone widens it back. Written
  this way deliberately rather than with an assertion that would look stronger
  than it is.

  `async: false` because these tests mutate PATH, which is process-global.
  """
  use ExUnit.Case, async: false

  alias AiDrift.Test.GoldenData
  alias AiDrift.{Artifact, Policy}

  defp make_policy do
    {:ok, policy} = Policy.new(GoldenData.default_policy_attrs())
    policy
  end

  # Point PATH at an empty directory so `git` cannot be resolved. This produces
  # the real ErlangError(:enoent) from System.cmd/3 rather than simulating it,
  # so the test exercises the actual rescue clause.
  defp without_git(fun) do
    original = System.get_env("PATH")
    empty = Path.join(System.tmp_dir!(), "ai-drift-no-git-#{System.unique_integer([:positive])}")
    File.mkdir_p!(empty)

    try do
      System.put_env("PATH", empty)
      fun.()
    after
      if original, do: System.put_env("PATH", original), else: System.delete_env("PATH")
      File.rm_rf(empty)
    end
  end

  describe "detect_commit_sha/0 via stamp/2 when git is unavailable" do
    test "stamping succeeds and reports no commit sha instead of raising" do
      policy = make_policy()

      assert {:ok, artifact} = without_git(fn -> Artifact.stamp(policy) end)
      assert artifact.commit_sha == nil
    end

    test "the rest of the artifact is still populated" do
      policy = make_policy()

      assert {:ok, artifact} = without_git(fn -> Artifact.stamp(policy) end)
      assert artifact.policy_version == policy.version
      assert is_binary(artifact.config_hash)
      assert %DateTime{} = artifact.timestamp
    end

    test "an explicit commit_sha is unaffected by git being absent" do
      policy = make_policy()

      assert {:ok, artifact} =
               without_git(fn -> Artifact.stamp(policy, commit_sha: "deadbee") end)

      assert artifact.commit_sha == "deadbee"
    end
  end

  describe "detect_commit_sha/0 via stamp/2 with git available" do
    test "returns either a sha or nil, and never raises" do
      policy = make_policy()

      assert {:ok, artifact} = Artifact.stamp(policy)
      assert artifact.commit_sha == nil or is_binary(artifact.commit_sha)
    end
  end
end
