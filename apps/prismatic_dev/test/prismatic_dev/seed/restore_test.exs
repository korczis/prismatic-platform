defmodule Prismatic.Dev.Seed.RestoreTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache
  alias Prismatic.Dev.Env
  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.GitFixture
  alias Prismatic.Dev.Seed.{Provenance, Publish, Restore}
  alias Prismatic.Dev.SeedFixture

  @kind "beam-build-seed"

  setup %{tmp_dir: tmp} do
    main = SeedFixture.init_repo!(Path.join(tmp, "main"))
    build = SeedFixture.write_build!(Path.join([main, "_build", "dev"]), main)
    File.ln_s!("../../../../apps/app/priv", Path.join([build, "lib", "app", "priv"]))
    {:ok, %{manifest: _}} = Publish.publish(main)

    wt = GitFixture.add_worktree!(main, Path.join(tmp, "wt"), "wt/one")
    {:ok, env} = Env.resolve(cwd: wt, mix_env: :dev)
    {:ok, main: main, wt: wt, env: env}
  end

  test "exact hit: materializes into the worktree's private build and relocates it", %{
    main: main,
    wt: wt,
    env: env
  } do
    dest = Provenance.build_dir(env)
    refute File.exists?(dest)

    assert {:ok, report} = Restore.restore(wt)

    assert report.cache.status == "hit"
    assert report.cache.artifact == Fingerprint.compute(wt, :dev).key
    assert report.cache.materialization in ["clone", "copy", "reflink"]
    assert is_integer(report.cache.materialization_ms)
    assert report.cache.relocation.manifests_rewritten == 1
    assert report.cache.relocation.symlinks_repointed == 0
    assert report.cache.relocation.symlinks_reattached == 1
    assert report.build == %{private_path: dest, ready: true, expected_modules_to_compile: 0}
    assert report.validation == %{reusable_nodes: 0}
    assert report.worktree.path == wt
    assert report.base_sha == env.head_sha

    assert SeedFixture.recorded_cwd!(dest) == Path.join([wt, "apps", "app"])
    refute SeedFixture.recorded_cwd!(dest) =~ main
    assert File.read!(Path.join([dest, "lib", "app", "ebin", "Elixir.App.beam"])) == "beam-bytes"

    link = Path.join([dest, "lib", "app", "priv"])
    {:ok, target} = :file.read_link_all(String.to_charlist(link))

    assert Path.expand(List.to_string(target), Path.dirname(link)) ==
             Path.join([wt, "apps", "app", "priv"])

    readiness = Path.join(env.tmp_dir, "readiness.json")
    assert report.readiness_path == readiness
    assert {:ok, json} = File.read(readiness)

    assert %{"schema" => "prismatic.dev.worktree-readiness/1", "cache" => %{"status" => "hit"}} =
             JSON.decode!(json)
  end

  test "ancestor hit reports status ancestor and unknown module count", %{wt: wt, env: env} do
    SeedFixture.commit!(wt, "notes/new.txt", "new")
    assert {:ok, report} = Restore.restore(wt)
    assert report.cache.status == "ancestor"
    assert report.build.ready
    assert report.build.expected_modules_to_compile == nil
    assert SeedFixture.recorded_cwd!(Provenance.build_dir(env)) == Path.join([wt, "apps", "app"])
  end

  test "miss writes a readiness record and leaves no build behind", %{wt: wt, env: env} do
    GitFixture.write_files!(wt, %{"mix.lock" => "%{changed: 1}\n"})
    GitFixture.git!(wt, ["commit", "-q", "-am", "bump lock"])

    assert {:miss, report} = Restore.restore(wt)
    assert report.cache.status == "miss"
    refute report.build.ready
    refute File.exists?(Provenance.build_dir(env))
    assert File.exists?(Path.join(env.tmp_dir, "readiness.json"))
  end

  test "refuses an existing destination unless force", %{wt: wt, env: env} do
    dest = Provenance.build_dir(env)
    File.mkdir_p!(Path.join(dest, "stale"))

    assert {:error, {:destination_exists, ^dest}} = Restore.restore(wt)
    assert File.dir?(Path.join(dest, "stale"))

    assert {:ok, %{cache: %{status: "hit"}}} = Restore.restore(wt, force: true)
    refute File.exists?(Path.join(dest, "stale"))
    assert File.exists?(Path.join([dest, "lib", "app", "ebin"]))
  end

  test "honours dest_dir and tmp_dir overrides", %{wt: wt, tmp_dir: tmp} do
    dest = Path.join(tmp, "custom-build")

    assert {:ok, report} =
             Restore.restore(wt, dest_dir: dest, tmp_dir: Path.join(tmp, "custom-tmp"))

    assert report.build.private_path == dest
    assert SeedFixture.recorded_cwd!(dest) == Path.join([wt, "apps", "app"])
    assert File.exists?(Path.join([tmp, "custom-tmp", "readiness.json"]))
  end

  test "a failure after materialization removes the partial build", %{
    main: main,
    wt: wt,
    env: env,
    tmp_dir: tmp
  } do
    # Replace the store's only seed with one that has seed provenance but no build_root:
    # materialization succeeds, relocation cannot, and the destination must not survive.
    fp = Fingerprint.compute(wt, :dev)
    :ok = Prismatic.Dev.Cache.Store.delete(@kind, fp.key)
    {:ok, env_main} = Env.resolve(cwd: main, mix_env: :dev)
    fields = Provenance.manifest_fields(fp, env_main, build_dir: "b") |> Map.delete(:build_root)
    plain = SeedFixture.write_build!(Path.join(tmp, "plain-build"), main)
    {:ok, _} = Cache.publish(@kind, fp.key, plain, fields)

    assert {:error, {:manifest_without_build_root, _}} = Restore.restore(wt)
    refute File.exists?(Provenance.build_dir(env))
  end
end
