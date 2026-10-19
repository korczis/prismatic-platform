defmodule Mix.Tasks.DevEnvAndFingerprintTest do
  # async: false — Mix tasks write to the shared Mix shell / stdout.
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Prismatic.Dev.Env
  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.GitFixture

  defp fixture!(tmp) do
    main =
      GitFixture.init_main!(Path.join(tmp, "main"), %{
        "mix.exs" => "defmodule Root do\nend\n",
        "mix.lock" => "%{}\n",
        "config/config.exs" => "import Config\nimport_config \"\#{config_env()}.exs\"\n",
        "config/dev.exs" => "import Config\n",
        "config/test.exs" => "import Config\n",
        "config/runtime.exs" => "import Config\n"
      })

    id = "claude-task-20260820-000000"
    wt = GitFixture.add_worktree!(main, Path.join(tmp, "worktrees/#{id}"), "wt/task")
    GitFixture.register!(main, id, wt)
    {main, wt, id}
  end

  describe "mix dev.env" do
    @tag :tmp_dir
    test "prints the wt env lines, --export prefixes them", %{tmp_dir: tmp} do
      {_main, wt, id} = fixture!(tmp)
      {:ok, env} = Env.resolve(cwd: wt)

      plain = capture_io(fn -> Mix.Tasks.Dev.Env.run(["--cwd", wt]) end)
      assert String.split(plain, "\n", trim: true) == Env.to_exports(env)
      assert plain =~ "PRISMATIC_WORKTREE_ID=#{id}\n"

      exported = capture_io(fn -> Mix.Tasks.Dev.Env.run(["--cwd", wt, "--export"]) end)
      assert String.starts_with?(exported, "export PRISMATIC_WORKTREE_ID=#{id}\n")
      assert exported =~ "\nexport MIX_BUILD_ROOT=#{env.build_path}\n"
      refute exported =~ "MIX_BUILD_PATH="
    end

    @tag :tmp_dir
    test "--format json emits the full struct", %{tmp_dir: tmp} do
      {main, wt, id} = fixture!(tmp)

      out = capture_io(fn -> Mix.Tasks.Dev.Env.run(["--cwd", wt, "--format", "json"]) end)
      assert {:ok, decoded} = JSON.decode(out)
      assert decoded["worktree_id"] == id
      assert decoded["main_root"] == main
      assert decoded["repo_root"] == wt
      assert decoded["phx_port"] == Env.phx_port(id)
      assert is_binary(decoded["base_sha"])
    end

    test "rejects unknown options with exit status 2" do
      assert catch_exit(capture_io(:stderr, fn -> Mix.Tasks.Dev.Env.run(["--bogus"]) end)) ==
               {:shutdown, 2}
    end
  end

  describe "mix dev.fingerprint" do
    @tag :tmp_dir
    test "prints the component table and keys", %{tmp_dir: tmp} do
      {_main, wt, _id} = fixture!(tmp)
      fp = Fingerprint.compute(wt, :dev)

      out = capture_io(fn -> Mix.Tasks.Dev.Fingerprint.run(["--cwd", wt, "--env", "dev"]) end)
      assert out =~ "fingerprint v#{fp.version}"
      assert out =~ "key:            #{fp.key}"
      assert out =~ "build_seed_key: #{Fingerprint.build_seed_key(fp)}"
      assert out =~ "dependencies     #{fp.components.dependencies}"
      assert out =~ "source_tree      #{fp.components.source_tree.tree}"
      refute out =~ "compile-config closure"
    end

    @tag :tmp_dir
    test "--explain lists the config closure, --env switches it", %{tmp_dir: tmp} do
      {_main, wt, _id} = fixture!(tmp)

      out =
        capture_io(fn ->
          Mix.Tasks.Dev.Fingerprint.run(["--cwd", wt, "--env", "test", "--explain"])
        end)

      assert out =~ "compile-config closure (2 files):"
      assert out =~ "  config/config.exs\n"
      assert out =~ "  config/test.exs\n"
      refute out =~ "config/runtime.exs"
      assert out =~ "toolchain:\n"
    end

    @tag :tmp_dir
    test "--format json round-trips the fingerprint", %{tmp_dir: tmp} do
      {_main, wt, _id} = fixture!(tmp)
      fp = Fingerprint.compute(wt, :dev)

      out =
        capture_io(fn ->
          Mix.Tasks.Dev.Fingerprint.run(["--cwd", wt, "--env", "dev", "--format", "json"])
        end)

      assert {:ok, decoded} = JSON.decode(out)
      assert decoded["key"] == fp.key
      assert decoded["build_seed_key"] == Fingerprint.build_seed_key(fp)
      assert decoded["components"]["mix_env"] == "dev"

      assert decoded["components"]["compile_config"]["files"] == [
               "config/config.exs",
               "config/dev.exs"
             ]
    end

    test "rejects an unknown --env with exit status 2" do
      assert catch_exit(
               capture_io(:stderr, fn -> Mix.Tasks.Dev.Fingerprint.run(["--env", "staging"]) end)
             ) == {:shutdown, 2}
    end
  end
end
