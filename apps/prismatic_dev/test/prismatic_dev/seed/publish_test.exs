defmodule Prismatic.Dev.Seed.PublishTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache
  alias Prismatic.Dev.Cache.{Checksum, Layout, Lock, Manifest, Materialize}
  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.GitFixture
  alias Prismatic.Dev.Seed.{Provenance, Publish}
  alias Prismatic.Dev.SeedFixture

  @kind "beam-build-seed"

  setup %{tmp_dir: tmp} do
    root = SeedFixture.init_repo!(Path.join(tmp, "repo"))
    build = SeedFixture.write_build!(Path.join([root, "_build", "dev"]), root)
    {:ok, root: root, build: build}
  end

  test "publishes <repo>/_build/dev under the full fingerprint key with seed provenance", %{
    root: root,
    build: build
  } do
    fp = Fingerprint.compute(root, :dev)

    assert {:ok, result} = Publish.publish(root, level: "LOCAL_VALIDATED")
    assert result.key == fp.key
    assert result.build_seed_key == Fingerprint.build_seed_key(fp)
    assert result.build_dir == build
    assert %Manifest{} = manifest = result.manifest

    assert manifest.build_root == root
    assert manifest.seed.build_dir == build
    assert manifest.seed.build_seed_key == result.build_seed_key
    assert manifest.source.base_sha == GitFixture.git!(root, ["rev-parse", "HEAD"])
    assert manifest.source.tree == fp.components.source_tree.tree
    assert manifest.environment.mix_env == "dev"
    assert manifest.producer.validation_level == "LOCAL_VALIDATED"
    # 4 build files + the .prismatic-seed/symlinks.json sidecar
    assert manifest.payload.file_count == 5
    assert result.detached_symlinks == 0

    assert {:hit, %Manifest{build_root: ^root}} = Cache.lookup(@kind, fp.key)

    assert SeedFixture.recorded_cwd!(Layout.payload_dir(@kind, fp.key)) ==
             Path.join([root, "apps", "app"])

    assert Lock.status(@kind, fp.key) == :free
  end

  test "publishing twice is already_published", %{root: root} do
    assert {:ok, %{manifest: %Manifest{}}} = Publish.publish(root)
    assert {:ok, %{manifest: :already_published}} = Publish.publish(root)
  end

  test "refuses a dirty tree unless allow_dirty", %{root: root} do
    File.write!(Path.join(root, "mix.exs"), "# changed\n")
    assert {:error, :dirty_tree} = Publish.publish(root)
    assert {:ok, %{manifest: %Manifest{}}} = Publish.publish(root, allow_dirty: true)
  end

  test "refuses when the build directory does not exist", %{root: root, build: build} do
    File.rm_rf!(build)
    assert {:error, {:build_missing, ^build}} = Publish.publish(root)
    assert Cache.list(@kind) == []
  end

  test "honours an explicit build_dir and mix_env", %{root: root, tmp_dir: tmp} do
    other = SeedFixture.write_build!(Path.join(tmp, "elsewhere"), root)
    assert {:ok, result} = Publish.publish(root, build_dir: other, mix_env: :test)
    assert result.build_dir == other
    assert result.manifest.environment.mix_env == "test"
    assert result.key == Fingerprint.compute(root, :test).key
  end

  test "waits for a concurrent publisher and reports already_published", %{root: root} do
    fp = Fingerprint.compute(root, :dev)
    {:ok, lock} = Lock.acquire(@kind, fp.key)

    task =
      Task.async(fn ->
        Publish.publish(root, lock_timeout_ms: 5_000)
      end)

    # While the lock is held, the artifact appears (as if the holder published
    # it). This writes the artifact directly instead of going through
    # `Cache.publish/5` because this test process already holds the very lock
    # `Cache.publish/5` would need to install under — calling it here would
    # have this process contend with itself for its own lock. Holding `lock`
    # is still what makes the Task wait: no one else can install this key
    # while it stands, exactly as if a real concurrent publisher held it.
    Process.sleep(100)

    fields =
      Provenance.manifest_fields(fp, elem(Prismatic.Dev.Env.resolve(cwd: root, mix_env: :dev), 1),
        build_dir: "x"
      )

    install_artifact_directly!(@kind, fp.key, Path.join([root, "_build", "dev"]), fields)

    Lock.release(lock)

    assert {:ok, %{manifest: :already_published}} = Task.await(task, 10_000)
  end

  test "a held lock that never releases is a lock timeout, not a hang", %{root: root} do
    fp = Fingerprint.compute(root, :dev)
    {:ok, lock} = Lock.acquire(@kind, fp.key)
    assert {:error, {:lock, :timeout}} = Publish.publish(root, lock_timeout_ms: 200)
    Lock.release(lock)
  end

  # Installs an artifact the same way `Cache.Store` does internally (stage,
  # checksum, manifest, atomic rename), but without taking the per-key install
  # lock — for tests that already hold that lock themselves and would
  # otherwise deadlock against their own `Cache.publish/5` call.
  defp install_artifact_directly!(kind, key, src_dir, fields) do
    :ok = Layout.ensure()
    dest = Layout.artifact_dir(kind, key)
    payload = Path.join(dest, "payload")

    {:ok, _report} = Materialize.materialize(src_dir, payload)
    {:ok, summary} = Checksum.compute(payload)

    manifest =
      fields
      |> Map.new(fn {k, v} -> {to_string(k), v} end)
      |> Map.merge(%{
        "kind" => kind,
        "key" => key,
        "payload" => %{
          checksum: summary.checksum,
          logical_bytes: summary.logical_bytes,
          file_count: summary.file_count
        }
      })
      |> Manifest.new()

    {:ok, manifest} = Manifest.validate(manifest)
    File.write!(Layout.manifest_path(kind, key), Manifest.encode(manifest))
    manifest
  end
end
