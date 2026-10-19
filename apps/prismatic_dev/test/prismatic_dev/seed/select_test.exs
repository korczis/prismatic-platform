defmodule Prismatic.Dev.Seed.SelectTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache
  alias Prismatic.Dev.Env
  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.GitFixture
  alias Prismatic.Dev.Seed.{Provenance, Select}
  alias Prismatic.Dev.SeedFixture

  @kind "beam-build-seed"

  # Commit graph:
  #
  #   c1 -- c2 -- c3 (main, HEAD)
  #     \
  #      c4 (side; newer than c3 by clock, unrelated by ancestry)
  setup %{tmp_dir: tmp} do
    root = SeedFixture.init_repo!(Path.join(tmp, "repo"))
    c1 = GitFixture.git!(root, ["rev-parse", "HEAD"])
    c2 = SeedFixture.commit!(root, "notes/a.txt", "a")
    c3 = SeedFixture.commit!(root, "notes/b.txt", "b")
    GitFixture.git!(root, ["checkout", "-q", "-b", "side", c1])
    c4 = SeedFixture.commit!(root, "notes/c.txt", "c")
    GitFixture.git!(root, ["checkout", "-q", "main"])

    {:ok, env} = Env.resolve(cwd: root, mix_env: :dev)
    fp = Fingerprint.compute(root, :dev)
    src = SeedFixture.write_build!(Path.join(tmp, "src-build"), root)

    {:ok,
     root: root,
     env: env,
     fp: fp,
     now: Provenance.summary(fp),
     src: src,
     c1: c1,
     c2: c2,
     c3: c3,
     c4: c4}
  end

  # Publish a seed whose provenance is controlled field by field.
  defp seed!(ctx, key, overrides) do
    s = Map.merge(ctx.now, Map.new(Keyword.get(overrides, :summary, [])))

    fields = %{
      source: %{
        repository: "fixture",
        base_sha: Keyword.get(overrides, :base_sha, ctx.c3),
        tree: s.tree
      },
      environment: %{
        mix_env: s.mix_env,
        toolchain_fingerprint: s.toolchain_fingerprint,
        dependency_fingerprint: s.dependency_fingerprint,
        compile_config_fingerprint: s.compile_config_fingerprint
      },
      producer: %{context: "local", validation_level: "LOCAL_UNVERIFIED"},
      build_root: ctx.root,
      seed:
        %{
          build_dir: ctx.src,
          build_seed_key: Keyword.get(overrides, :build_seed_key, s.build_seed_key),
          project_fingerprint: s.project_fingerprint
        }
        |> put_version(Keyword.get(overrides, :fingerprint_version, s.fingerprint_version))
    }

    {:ok, _} = Cache.publish(@kind, key, ctx.src, fields)
    key
  end

  # `:absent` publishes a manifest written before the version was recorded.
  defp put_version(seed, :absent), do: seed
  defp put_version(seed, version), do: Map.put(seed, :fingerprint_version, version)

  test "empty store is a miss with an empty explanation", ctx do
    assert :miss = Select.select(ctx.root)
    assert {:ok, report} = Select.explain(ctx.root)
    assert report.candidates == []
    assert report.selected == nil
    assert List.last(report.lines) == "=> miss"
  end

  test "tier 1: the exact fingerprint key wins over everything", ctx do
    seed!(ctx, key(:ancestor), base_sha: ctx.c2)
    exact = seed!(ctx, ctx.fp.key, base_sha: ctx.c1)

    assert {:ok, selection} = Select.select(ctx.root)
    assert selection.key == exact
    assert selection.reason == :exact
    refute selection.partial
  end

  test "tier 2: same baseline from the nearest ancestor; a newer unrelated commit is never chosen",
       ctx do
    far = seed!(ctx, key(:far), base_sha: ctx.c1)
    near = seed!(ctx, key(:near), base_sha: ctx.c2)
    unrelated = seed!(ctx, key(:unrelated), base_sha: ctx.c4)

    assert {:ok, selection} = Select.select(ctx.root)
    assert selection.key == near
    assert selection.reason == :ancestor
    assert selection.distance == 1

    {:ok, report} = Select.explain(ctx.root)
    by_key = Map.new(report.candidates, &{&1.key, &1})
    assert by_key[far].verdict == :ancestor and by_key[far].distance == 2
    assert by_key[unrelated].verdict == :rejected
    assert by_key[unrelated].reason =~ "not an ancestor"
  end

  test "tier 2 requires the same baseline: a different project fingerprint drops to deps-only",
       ctx do
    other_key = key(:other_baseline)

    partial =
      seed!(ctx, key(:partial),
        base_sha: ctx.c2,
        build_seed_key: other_key,
        summary: [project_fingerprint: key(:project_changed)]
      )

    assert {:ok, selection} = Select.select(ctx.root)
    assert selection.key == partial
    assert selection.reason == :deps_only
    assert selection.partial
    assert selection.explanation =~ "project"
  end

  test "tier 3 needs matching toolchain and dependencies; otherwise miss with a component diff",
       ctx do
    rejected =
      seed!(ctx, key(:deps_changed),
        build_seed_key: key(:bsk),
        summary: [dependency_fingerprint: key(:other_lock)]
      )

    assert :miss = Select.select(ctx.root)
    {:ok, report} = Select.explain(ctx.root)
    [candidate] = report.candidates
    assert candidate.key == rejected
    assert candidate.verdict == :rejected
    assert candidate.diff[:dependencies] == :changed
    assert candidate.diff[:toolchain] == :unchanged
    assert candidate.reason =~ "dependencies"
  end

  # Differs from HEAD in the project fingerprint only, so apart from the
  # version it lands in the deps-only tier, the one tier that compares no keys.
  defp deps_only_seed!(ctx, name, version) do
    seed!(ctx, key(name),
      base_sha: ctx.c2,
      build_seed_key: key(:other_baseline),
      summary: [project_fingerprint: key(:project_changed)],
      fingerprint_version: version
    )
  end

  describe "fingerprint algorithm version (#2077)" do
    test "positive control: the current version reaches the deps-only tier", ctx do
      current = deps_only_seed!(ctx, :current, ctx.now.fingerprint_version)

      assert {:ok, selection} = Select.select(ctx.root)
      assert selection.key == current
      assert selection.reason == :deps_only
    end

    test "a seed without a recorded version (v1, flat tree) is rejected in every tier", ctx do
      legacy = deps_only_seed!(ctx, :legacy, :absent)
      exact_v1 = seed!(ctx, ctx.fp.key, fingerprint_version: :absent)

      assert :miss = Select.select(ctx.root)
      {:ok, report} = Select.explain(ctx.root)
      by_key = Map.new(report.candidates, &{&1.key, &1})

      for k <- [legacy, exact_v1] do
        assert by_key[k].verdict == :rejected
        assert by_key[k].reason =~ "fingerprint algorithm version 1"
      end
    end

    test "a seed recorded under another version is rejected", ctx do
      deps_only_seed!(ctx, :older, "1")
      assert :miss = Select.select(ctx.root)
    end
  end

  test "a different mix env never satisfies the deps-only tier", ctx do
    seed!(ctx, key(:test_env), build_seed_key: key(:bsk), summary: [mix_env: "test"])
    assert :miss = Select.select(ctx.root)
  end

  test "seeds published without a seed section are rejected, corrupt manifests are reported",
       ctx do
    {:ok, _} = Cache.publish(@kind, key(:plain), ctx.src, fields())
    corrupt = key(:corrupt)
    {:ok, _} = Cache.publish(@kind, corrupt, ctx.src, fields())
    File.write!(Prismatic.Dev.Cache.Layout.manifest_path(@kind, corrupt), "{")

    assert :miss = Select.select(ctx.root)
    {:ok, report} = Select.explain(ctx.root)
    verdicts = report.candidates |> Enum.map(& &1.verdict) |> Enum.sort()
    assert verdicts == [:corrupt, :rejected]
  end

  test "choose/1 ties break on distance then key, never on recency" do
    mk = fn key, verdict, distance ->
      %{
        key: key,
        verdict: verdict,
        reason: "",
        distance: distance,
        partial: false,
        diff: nil,
        manifest: nil
      }
    end

    assert Select.choose([mk.("b", :ancestor, 3), mk.("a", :ancestor, 3), mk.("c", :ancestor, 1)]).key ==
             "c"

    assert Select.choose([mk.("b", :ancestor, 3), mk.("a", :ancestor, 3)]).key == "a"
    assert Select.choose([mk.("z", :deps_only, nil), mk.("y", :deps_only, 5)]).key == "y"
    assert Select.choose([mk.("z", :exact, nil), mk.("a", :ancestor, 0)]).key == "z"
    assert Select.choose([mk.("x", :rejected, nil)]) == nil
  end
end
