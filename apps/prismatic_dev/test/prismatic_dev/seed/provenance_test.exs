defmodule Prismatic.Dev.Seed.ProvenanceTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Cache.Manifest
  alias Prismatic.Dev.Env
  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.Seed.Provenance
  alias Prismatic.Dev.SeedFixture

  doctest Provenance

  @moduletag :tmp_dir

  defp fingerprint(root), do: Fingerprint.compute(root, :dev)

  defp env(root) do
    {:ok, env} = Env.resolve(cwd: root, mix_env: :dev)
    env
  end

  describe "summary/1" do
    test "every component is a non-empty string and the keys match the fingerprint", %{
      tmp_dir: tmp
    } do
      root = SeedFixture.init_repo!(Path.join(tmp, "repo"))
      fp = fingerprint(root)
      s = Provenance.summary(fp)

      assert s.key == fp.key
      assert s.build_seed_key == Fingerprint.build_seed_key(fp)
      assert s.mix_env == "dev"
      assert s.tree == fp.components.source_tree.tree
      assert s.dependency_fingerprint == fp.components.dependencies

      for field <- [:toolchain_fingerprint, :compile_config_fingerprint, :project_fingerprint] do
        assert is_binary(Map.fetch!(s, field)) and Map.fetch!(s, field) != ""
      end
    end

    test "absent components become \"none\"" do
      fp = Fingerprint.from_components(%{mix_env: :test})
      s = Provenance.summary(fp)
      assert s.dependency_fingerprint == "none"
      assert s.compile_config_fingerprint == "none"
      assert s.tree == "none"
      assert s.mix_env == "test"
    end
  end

  describe "manifest_fields/3 and manifest_summary/1" do
    test "round-trip through a validated manifest", %{tmp_dir: tmp} do
      root = SeedFixture.init_repo!(Path.join(tmp, "repo"))
      fp = fingerprint(root)
      env = env(root)
      build_dir = Path.join([root, "_build", "dev"])

      fields = Provenance.manifest_fields(fp, env, build_dir: build_dir, level: "LOCAL_VALIDATED")
      assert fields.build_root == root
      assert fields.seed.build_dir == build_dir
      assert fields.source.base_sha == env.head_sha
      assert fields.source.repository == env.main_root
      assert fields.producer.validation_level == "LOCAL_VALIDATED"

      manifest =
        fields
        |> Map.merge(%{
          kind: Provenance.kind(),
          key: fp.key,
          payload: %{checksum: String.duplicate("0", 64), logical_bytes: 1, file_count: 1}
        })
        |> Manifest.new()

      assert {:ok, ^manifest} = Manifest.validate(manifest)
      assert {:ok, decoded} = manifest |> Manifest.encode() |> Manifest.decode()
      assert decoded.build_root == root
      assert Provenance.manifest_summary(decoded) == Provenance.summary(fp)
    end

    test "a manifest without a seed section has no summary" do
      assert Provenance.manifest_summary(%Manifest{}) == nil
    end
  end

  describe "as_fingerprint/1 + Fingerprint.diff/2" do
    test "names the changed component", %{tmp_dir: tmp} do
      root = SeedFixture.init_repo!(Path.join(tmp, "repo"))
      now = Provenance.summary(fingerprint(root))
      was = %{now | compile_config_fingerprint: "other"}

      diff = Fingerprint.diff(Provenance.as_fingerprint(now), Provenance.as_fingerprint(was))
      assert diff[:compile_config] == :changed
      assert diff[:toolchain] == :unchanged
      assert diff[:source_tree] == :unchanged
    end
  end

  describe "git helpers" do
    test "ancestor?/3 and distance/3 follow the commit graph", %{tmp_dir: tmp} do
      root = SeedFixture.init_repo!(Path.join(tmp, "repo"))
      c1 = Prismatic.Dev.GitFixture.git!(root, ["rev-parse", "HEAD"])
      c2 = SeedFixture.commit!(root, "a.txt", "a")
      c3 = SeedFixture.commit!(root, "b.txt", "b")

      assert Provenance.ancestor?(root, c1, c3)
      assert Provenance.ancestor?(root, c3, c3)
      refute Provenance.ancestor?(root, c3, c1)
      refute Provenance.ancestor?(root, "none", c3)
      assert Provenance.distance(root, c1, c3) == 2
      assert Provenance.distance(root, c2, c3) == 1
      assert Provenance.distance(root, c3, c3) == 0
      assert Provenance.distance(root, "none", c3) == nil
    end

    test "repository/1 prefers the origin URL", %{tmp_dir: tmp} do
      root = SeedFixture.init_repo!(Path.join(tmp, "repo"))
      env = env(root)
      assert Provenance.repository(env) == env.main_root

      Prismatic.Dev.GitFixture.git!(root, [
        "remote",
        "add",
        "origin",
        "https://example.invalid/fx.git"
      ])

      assert Provenance.repository(env) == "https://example.invalid/fx.git"
    end
  end

  describe "build_dir?/1" do
    test "requires a lib/ subdirectory", %{tmp_dir: tmp} do
      refute Provenance.build_dir?(tmp)
      SeedFixture.write_build!(Path.join(tmp, "b"), "/x")
      assert Provenance.build_dir?(Path.join(tmp, "b"))
    end
  end

  describe "build_dir/1" do
    # #2077: a worktree's build_path is a root like the main checkout's; dev
    # and test must never resolve to the same directory.
    test "a worktree gets one directory per Mix env" do
      wt =
        Env.build(%{
          repo_root: "/w/wt",
          main_root: "/m",
          worktree_id: "wt",
          branch: "wt/x",
          head_sha: "abc",
          mix_env: :dev
        })

      assert Provenance.build_dir(wt) == "/m/tmp/worktrees/wt/_build/dev"
      assert Provenance.build_dir(%{wt | mix_env: :test}) == "/m/tmp/worktrees/wt/_build/test"
    end
  end
end
