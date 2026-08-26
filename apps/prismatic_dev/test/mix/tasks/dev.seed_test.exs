defmodule Mix.Tasks.Dev.SeedTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Mix.Tasks.Dev.Seed, as: Task
  alias Prismatic.Dev.GitFixture
  alias Prismatic.Dev.SeedFixture

  setup %{tmp_dir: tmp} do
    previous = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    cwd = File.cwd!()
    on_exit(fn -> Mix.shell(previous) end)
    on_exit(fn -> File.cd!(cwd) end)

    main = SeedFixture.init_repo!(Path.join(tmp, "main"))
    SeedFixture.write_build!(Path.join([main, "_build", "dev"]), main)
    wt = GitFixture.add_worktree!(main, Path.join(tmp, "wt"), "wt/cli")
    {:ok, main: main, wt: wt}
  end

  defp run(argv) do
    try do
      Task.run(argv)
      {0, drain()}
    catch
      :exit, {:shutdown, code} -> {code, drain()}
    end
  end

  defp drain(acc \\ []) do
    receive do
      {:mix_shell, :info, [msg]} -> drain([msg | acc])
      {:mix_shell, :error, [msg]} -> drain([msg | acc])
    after
      0 -> acc |> Enum.reverse() |> Enum.join("\n")
    end
  end

  test "usage errors exit 2", %{main: main} do
    File.cd!(main)
    assert {2, out} = run([])
    assert out =~ "usage: mix dev.seed"
    assert {2, out} = run(["publish", "--bogus"])
    assert out =~ "invalid options"
    assert {2, out} = run(["select", "--env", "prod"])
    assert out =~ "--env must be dev or test"
  end

  test "publish in main, select/explain/restore in a worktree, json output", %{
    main: main,
    wt: wt,
    tmp_dir: tmp
  } do
    File.cd!(wt)
    assert {1, out} = run(["select", "--format", "json"])
    assert %{"result" => "miss"} = JSON.decode!(out)

    File.cd!(main)
    assert {0, out} = run(["publish", "--level", "LOCAL_VALIDATED", "--format", "json"])

    assert %{"result" => "published", "key" => key, "manifest" => %{"build_root" => ^main}} =
             JSON.decode!(out)

    assert {0, out} = run(["publish", "--format", "json"])
    assert %{"result" => "already_published", "key" => ^key} = JSON.decode!(out)

    File.cd!(wt)
    assert {0, out} = run(["select", "--format", "json"])
    assert %{"result" => "exact", "key" => ^key} = JSON.decode!(out)

    assert {0, out} = run(["explain"])
    assert out =~ "exact"
    assert out =~ "=> exact"

    dest = Path.join(tmp, "restored")

    assert {0, out} =
             run([
               "restore",
               "--dest",
               dest,
               "--tmp-dir",
               Path.join(tmp, "rt"),
               "--format",
               "json"
             ])

    assert %{"result" => "hit", "cache" => %{"status" => "hit"}, "build" => %{"ready" => true}} =
             JSON.decode!(out)

    assert SeedFixture.recorded_cwd!(dest) == Path.join([wt, "apps", "app"])

    assert {1, out} = run(["restore", "--dest", dest, "--format", "json"])
    assert %{"result" => "error", "reason" => reason} = JSON.decode!(out)
    assert reason =~ "destination_exists"
  end
end
