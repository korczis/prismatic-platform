defmodule Prismatic.Dev.EnvTest do
  # async: false — one test mutates process-global env vars (MIX_BUILD_PATH, GIT_DIR).
  use ExUnit.Case, async: false

  alias Prismatic.Dev.Env
  alias Prismatic.Dev.GitFixture

  doctest Env

  # Reference values recorded by running the bash owner from the repo root:
  #   bash -c 'source scripts/wt/lib.sh; _wt_hash_uint some-id'   → 3904320601
  #   bash -c 'source scripts/wt/lib.sh; wt_port_phx some-id'     → 4701
  #   bash -c 'source scripts/wt/lib.sh; wt_port_live_reload some-id' → 5701
  #   bash -c 'source scripts/wt/lib.sh; wt_port_phx claude-adr-canonicalization-20260819-115706' → 4466
  #   bash -c 'source scripts/wt/lib.sh; _wt_hash_uint ""'        → 2166136261
  describe "port hashing (bit-for-bit with scripts/wt/lib.sh)" do
    test "FNV-1a 32-bit matches _wt_hash_uint" do
      assert Env.hash_uint("some-id") == 3_904_320_601
      assert Env.hash_uint("") == 2_166_136_261
    end

    test "wt_port_phx / wt_port_live_reload reference pairs" do
      assert Env.phx_port("some-id") == 4701
      assert Env.live_reload_port("some-id") == 5701
      assert Env.phx_port("claude-adr-canonicalization-20260819-115706") == 4466
    end

    test "ports always land inside the configured ranges" do
      for id <- ["a", "b", "zzz", String.duplicate("x", 100), "claude-foo-20260820-000000"] do
        assert Env.phx_port(id) in 4100..4899
        assert Env.live_reload_port(id) in 5100..5899
      end
    end
  end

  describe "test_db_suffix/1" do
    test "mirrors tr -c 'a-zA-Z0-9' '_' | cut -c1-32" do
      assert Env.test_db_suffix("agent-a5aa0148b5404a3c0") == "_agent_a5aa0148b5404a3c0"

      assert Env.test_db_suffix("claude-adr-canonicalization-20260819-115706") ==
               "_claude_adr_canonicalization_2026"
    end
  end

  describe "build/1" do
    test "worktree layout lives under <main_root>/tmp/worktrees/<id>" do
      env =
        Env.build(%{
          repo_root: "/wt/claude-x",
          main_root: "/main",
          worktree_id: "claude-x",
          branch: "wt/claude/x",
          head_sha: "deadbeef",
          base_sha: "cafe",
          mix_env: :test
        })

      assert env.tmp_dir == "/main/tmp/worktrees/claude-x"
      assert env.build_path == "/main/tmp/worktrees/claude-x/_build"
      assert env.log_dir == "/main/tmp/worktrees/claude-x/logs"
      assert env.cache_dir == "/main/tmp/worktrees/claude-x/cache"
      assert env.deps_path == "/wt/claude-x/deps"
      assert env.phx_port == Env.phx_port("claude-x")
      assert env.live_reload_port == Env.live_reload_port("claude-x")
      assert env.test_db_suffix == "_claude_x"
      assert env.base_sha == "cafe"
      assert env.mix_env == :test
    end

    test "main root uses the plain _build and assigns no ports" do
      env =
        Env.build(%{
          repo_root: "/main",
          main_root: "/main",
          branch: "main",
          head_sha: "deadbeef",
          mix_env: :dev
        })

      assert env.worktree_id == nil
      assert env.build_path == "/main/_build"
      assert env.phx_port == nil
      assert env.live_reload_port == nil
      assert env.test_db_suffix == nil
    end
  end

  describe "to_exports/1" do
    test "emits exactly the wt env variable set, in wt env order" do
      env =
        Env.build(%{
          repo_root: "/wt/claude-x",
          main_root: "/main",
          worktree_id: "claude-x",
          branch: "wt/claude/x",
          head_sha: "deadbeef",
          mix_env: :dev
        })

      assert Env.to_exports(env) == [
               "PRISMATIC_WORKTREE_ID=claude-x",
               "PRISMATIC_WORKTREE_PATH=/wt/claude-x",
               "PRISMATIC_WORKTREE_BRANCH=wt/claude/x",
               "PRISMATIC_LOG_DIR=/main/tmp/worktrees/claude-x/logs",
               "PRISMATIC_TMP_DIR=/main/tmp/worktrees/claude-x",
               "PRISMATIC_CACHE_DIR=/main/tmp/worktrees/claude-x/cache",
               "PRISMATIC_TEST_DB_SUFFIX=_claude_x",
               "MIX_TEST_PARTITION=_claude_x",
               "MIX_BUILD_ROOT=/main/tmp/worktrees/claude-x/_build",
               "PORT=#{Env.phx_port("claude-x")}",
               "PHX_PORT=#{Env.phx_port("claude-x")}",
               "LIVE_RELOAD_PORT=#{Env.live_reload_port("claude-x")}"
             ]
    end

    # #2077: Mix treats MIX_BUILD_PATH as the final build directory and does
    # not append MIX_ENV, so exporting it made dev and test compile into one
    # lib/ tree. MIX_BUILD_ROOT gets the env appended by Mix.
    test "never exports MIX_BUILD_PATH; the build root goes out as MIX_BUILD_ROOT" do
      worktree =
        Env.build(%{
          repo_root: "/wt/claude-x",
          main_root: "/main",
          worktree_id: "claude-x",
          branch: "wt/claude/x",
          head_sha: "deadbeef",
          mix_env: :test
        })

      main =
        Env.build(%{
          repo_root: "/main",
          main_root: "/main",
          branch: "main",
          head_sha: "deadbeef",
          mix_env: :test
        })

      for env <- [worktree, main] do
        exports = Env.to_exports(env)
        refute Enum.any?(exports, &String.starts_with?(&1, "MIX_BUILD_PATH=")), inspect(exports)
        assert "MIX_BUILD_ROOT=#{env.build_path}" in exports
      end

      assert Env.to_exports(main) == ["MIX_BUILD_ROOT=/main/_build"]
    end
  end

  describe "resolve/1 against real git repositories" do
    @tag :tmp_dir
    test "main root: no worktree id, plain _build, branch + head from git", %{tmp_dir: tmp} do
      main = GitFixture.init_main!(Path.join(tmp, "main"))

      assert {:ok, env} = Env.resolve(cwd: main, mix_env: :test)
      assert env.repo_root == main
      assert env.main_root == main
      assert env.worktree_id == nil
      assert env.branch == "main"
      assert env.head_sha == GitFixture.git!(main, ["rev-parse", "HEAD"])
      assert env.base_sha == nil
      assert env.build_path == Path.join(main, "_build")
      assert env.mix_env == :test
    end

    @tag :tmp_dir
    test "registered worktree: id + base_commit come from the registry", %{tmp_dir: tmp} do
      main = GitFixture.init_main!(Path.join(tmp, "main"))
      id = "claude-epic2-20260820-120000"
      # The registry stores the path the way `wt new` writes it: with a `..`
      # segment that must canonicalize to the worktree toplevel.
      wt_path = Path.join([tmp, "main", "..", "worktrees", id])
      wt = GitFixture.add_worktree!(main, Path.expand(wt_path), "wt/claude/epic2")

      GitFixture.register!(main, id, wt_path,
        base_commit: "0000000000000000000000000000000000000001"
      )

      assert {:ok, env} = Env.resolve(cwd: Path.join(wt, "."), mix_env: :dev)
      assert env.repo_root == wt
      assert env.main_root == main
      assert env.worktree_id == id
      assert env.branch == "wt/claude/epic2"
      assert env.base_sha == "0000000000000000000000000000000000000001"
      assert env.build_path == Path.join([main, "tmp", "worktrees", id, "_build"])
      assert env.phx_port == Env.phx_port(id)
      assert env.test_db_suffix == Env.test_db_suffix(id)
    end

    @tag :tmp_dir
    test "unregistered worktree falls back to the directory basename", %{tmp_dir: tmp} do
      main = GitFixture.init_main!(Path.join(tmp, "main"))
      wt = GitFixture.add_worktree!(main, Path.join(tmp, "worktrees/orphan-wt"), "wt/orphan")

      assert {:ok, env} = Env.resolve(cwd: wt)
      assert env.worktree_id == "orphan-wt"
      assert env.base_sha == nil
      assert env.build_path == Path.join([main, "tmp", "worktrees", "orphan-wt", "_build"])
    end

    @tag :tmp_dir
    test "resolution ignores inherited MIX_BUILD_PATH and GIT_DIR", %{tmp_dir: tmp} do
      main = GitFixture.init_main!(Path.join(tmp, "main"))
      wt = GitFixture.add_worktree!(main, Path.join(tmp, "worktrees/env-wt"), "wt/env")

      previous = %{
        "MIX_BUILD_PATH" => System.get_env("MIX_BUILD_PATH"),
        "GIT_DIR" => System.get_env("GIT_DIR")
      }

      System.put_env("MIX_BUILD_PATH", "/definitely/not/this")
      System.put_env("GIT_DIR", Path.join(main, ".git"))

      try do
        assert {:ok, env} = Env.resolve(cwd: wt)
        assert env.repo_root == wt, "GIT_DIR must not redirect discovery to the main repo"
        assert env.build_path == Path.join([main, "tmp", "worktrees", "env-wt", "_build"])
      after
        Enum.each(previous, fn
          {k, nil} -> System.delete_env(k)
          {k, v} -> System.put_env(k, v)
        end)
      end
    end

    @tag :tmp_dir
    test "outside a git repository returns an error", %{tmp_dir: tmp} do
      # ExUnit tmp dirs live inside this repository, so make the directory a
      # broken repository root: a `.git` file pointing nowhere fails discovery.
      plain = Path.join(tmp, "plain")
      File.mkdir_p!(plain)
      File.write!(Path.join(plain, ".git"), "gitdir: /nonexistent/definitely/missing\n")

      assert {:error, reason} = Env.resolve(cwd: plain)
      assert reason =~ "git rev-parse"
    end
  end

  describe "registry_entry/2" do
    @tag :tmp_dir
    test "a corrupt registry file is skipped and logged, valid entries still match", %{
      tmp_dir: tmp
    } do
      main = GitFixture.init_main!(Path.join(tmp, "main"))
      active_dir = Path.join([main, ".claude", "worktrees", "active"])
      File.mkdir_p!(active_dir)

      # Sorted before "good.json" so the corrupt entry is visited first —
      # proves a decode failure doesn't abort the scan of later files.
      File.write!(Path.join(active_dir, "bad.json"), "{not valid json")

      good_path = Path.join(tmp, "worktrees/good-wt")

      File.write!(
        Path.join(active_dir, "good.json"),
        JSON.encode!(%{"id" => "good-wt", "path" => good_path})
      )

      # Root-umbrella config points the console formatter at
      # `Prismatic.Logger.format/4` (defined in `prismatic_core`, which this
      # standalone dev-tooling app deliberately does not depend on — see
      # `mix.exs`). `with_log/2` forwards any non-`:level` option straight to
      # `Logger.default_formatter/1` as an override, so pass Elixir's plain
      # string format here instead of fighting global logger config.
      {result, log} =
        ExUnit.CaptureLog.with_log([format: "$message\n"], fn ->
          Env.registry_entry(main, Path.expand(good_path))
        end)

      assert result == %{"id" => "good-wt", "path" => good_path}
      assert log =~ "not valid JSON"
      assert log =~ "bad.json"
    end

    @tag :tmp_dir
    test "no registry directory returns nil without logging", %{tmp_dir: tmp} do
      main = GitFixture.init_main!(Path.join(tmp, "main"))

      {result, log} =
        ExUnit.CaptureLog.with_log(fn ->
          Env.registry_entry(main, "/does/not/matter")
        end)

      assert result == nil
      assert log == ""
    end
  end
end
