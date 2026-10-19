defmodule Mix.Tasks.Dev.CacheTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Mix.Tasks.Dev.Cache, as: Task

  @kind "beam-build-seed"

  setup do
    previous = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(previous) end)
    :ok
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

  test "usage errors exit 2" do
    assert {2, out} = run([])
    assert out =~ "usage: mix dev.cache"
    assert {2, out} = run(["lookup", "--bogus"])
    assert out =~ "invalid options"
    assert {2, out} = run(["lookup", "--kind", @kind])
    assert out =~ "--key is required"
    assert {2, out} = run(["doctor", "sideways"])
    assert out =~ "unknown doctor mode"
    k = String.duplicate("ab", 32)
    assert {2, out} = run(["publish", "--kind", @kind, "--key", k])
    assert out =~ "--src is required"
    assert {2, out} = run(["restore", "--kind", @kind, "--key", k])
    assert out =~ "--dest is required"
  end

  test "publish / lookup / verify / restore / gc / doctor round-trip with --format json", %{
    tmp_dir: tmp
  } do
    src = fixture_tree(tmp, "src")
    k = key(:cli)

    assert {1, out} = run(["lookup", "--kind", @kind, "--key", k, "--format", "json"])
    assert %{"result" => "miss"} = JSON.decode!(out)

    assert {0, out} =
             run([
               "publish",
               "--kind",
               @kind,
               "--key",
               k,
               "--src",
               src,
               "--level",
               "LOCAL_VALIDATED",
               "--format",
               "json"
             ])

    assert %{
             "result" => "published",
             "manifest" => %{"producer" => %{"validation_level" => "LOCAL_VALIDATED"}}
           } = JSON.decode!(out)

    assert {0, out} =
             run(["publish", "--kind", @kind, "--key", k, "--src", src, "--format", "json"])

    assert %{"result" => "already_published"} = JSON.decode!(out)

    assert {0, out} = run(["lookup", "--kind", @kind, "--key", k, "--format", "json"])
    assert %{"result" => "hit", "manifest" => %{"key" => ^k}} = JSON.decode!(out)

    assert {0, out} = run(["verify", "--kind", @kind, "--key", k])
    assert out =~ "ok"

    dest = Path.join(tmp, "restored")

    assert {0, out} =
             run(["restore", "--kind", @kind, "--key", k, "--dest", dest, "--format", "json"])

    assert %{"result" => "restored", "materialize" => %{"strategy" => strategy}} =
             JSON.decode!(out)

    assert strategy in ~w(clone reflink copy)
    assert File.read!(Path.join(dest, "a.txt")) == "alpha"

    assert {0, out} = run(["gc", "--max-bytes", "0", "--format", "json"])
    assert %{"result" => "dry_run", "evict" => [ref]} = JSON.decode!(out)
    assert ref == "#{@kind}/#{k}"
    assert {0, _} = run(["verify", "--kind", @kind, "--key", k])

    assert {0, out} =
             run(["gc", "--max-bytes", "0", "--protect", k, "--execute", "--format", "json"])

    assert %{"result" => "executed", "evict" => []} = JSON.decode!(out)

    assert {0, out} = run(["doctor", "--format", "json"])
    assert %{"result" => "ok", "checks" => checks} = JSON.decode!(out)
    assert length(checks) == 7

    assert {0, out} = run(["doctor", "deep", "--format", "json"])
    assert %{"checks" => checks} = JSON.decode!(out)
    assert length(checks) == 8

    assert {0, out} = run(["gc", "--max-bytes", "0", "--execute", "--format", "json"])
    assert %{"result" => "executed", "evict" => [^ref]} = JSON.decode!(out)
    assert {1, _} = run(["verify", "--kind", @kind, "--key", k])
  end

  # #2072: a restored build is not relocated, so the producer's `mix format`
  # subdirectory cache (absolute paths into the producer checkout) must not
  # survive the restore.
  test "restore removes the producer's mix format cache from the destination", %{tmp_dir: tmp} do
    src =
      fixture_tree(tmp, "src-with-format-cache", %{
        "lib/app/ebin/app.app" => "app",
        ".mix/cached_dot_formatter" => "written by /other/checkout"
      })

    k = key(:format_cache)
    assert {0, _} = run(["publish", "--kind", @kind, "--key", k, "--src", src])

    dest = Path.join(tmp, "restored-build")

    assert {0, out} =
             run(["restore", "--kind", @kind, "--key", k, "--dest", dest, "--format", "json"])

    assert %{"result" => "restored", "format_cache" => "removed"} = JSON.decode!(out)
    assert File.read!(Path.join([dest, "lib", "app", "ebin", "app.app"])) == "app"
    refute File.exists?(Path.join([dest, ".mix", "cached_dot_formatter"]))
  end

  test "doctor repair and a failing doctor exit 1" do
    assert {1, out} = run(["doctor", "--format", "json"])
    assert %{"result" => "fail"} = JSON.decode!(out)
    assert {1, out} = run(["doctor", "repair", "--format", "json"])
    assert %{"result" => "repaired", "stale_locks_removed" => []} = JSON.decode!(out)
  end

  test "publish --src and restore --dest reject a path outside cwd/cache-root/home", %{
    tmp_dir: tmp
  } do
    src = fixture_tree(tmp, "src")
    k = key(:outside_boundary)

    # Genuinely outside cwd/cache-root/home on every platform this task
    # supports: a filesystem root has no parent to be "under", so it can
    # never satisfy under_root?/2 for any of the three allowed roots
    # (each of which is itself a strict descendant of some root).
    outside = "/dev-cache-boundary-#{System.unique_integer([:positive])}"

    assert {2, out} =
             run(["publish", "--kind", @kind, "--key", k, "--src", outside, "--format", "json"])

    assert %{"result" => "usage", "reason" => reason} = JSON.decode!(out)
    assert reason =~ "resolves outside the allowed roots"

    assert {1, _} = run(["lookup", "--kind", @kind, "--key", k])

    assert {0, _} = run(["publish", "--kind", @kind, "--key", k, "--src", src])

    assert {2, out} =
             run(["restore", "--kind", @kind, "--key", k, "--dest", outside, "--format", "json"])

    assert %{"result" => "usage", "reason" => reason} = JSON.decode!(out)
    assert reason =~ "resolves outside the allowed roots"
    refute File.exists?(outside)
  end
end
