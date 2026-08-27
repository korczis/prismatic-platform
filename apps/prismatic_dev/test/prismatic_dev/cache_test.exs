defmodule Prismatic.Dev.CacheTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache

  doctest Prismatic.Dev.Cache.Layout
  doctest Prismatic.Dev.Cache.Trust
  doctest Prismatic.Dev.Cache.ResultCache

  @kind "beam-build-seed"

  test "root honours PRISMATIC_CACHE_ROOT", %{cache_root: root} do
    assert Cache.root() == root
  end

  test "facade round-trip: publish, lookup, verify, restore", %{tmp_dir: tmp} do
    k = key(:facade)
    {:ok, _} = Cache.publish(@kind, k, fixture_tree(tmp, "src"), fields())
    assert {:hit, _} = Cache.lookup(@kind, k)
    assert :ok = Cache.verify(@kind, k)
    assert {:ok, _} = Cache.restore(@kind, k, Path.join(tmp, "out"))
    assert File.read!(Path.join(tmp, "out/a.txt")) == "alpha"
    assert %{evict: []} = Cache.gc_plan()
    assert %{status: :ok} = Cache.doctor()
  end

  describe "explain_miss/4" do
    test "names each changed and unchanged component in readable lines" do
      now = %{
        toolchain: %{elixir: "1.19.0", otp: "28"},
        dependencies: key(:deps2),
        compile_config: key(:cfg),
        project: key(:proj),
        source_tree: %{tree: key(:t2), dirty?: true, dirty_hash: key(:d)},
        mix_env: :dev
      }

      was = %{
        toolchain: %{elixir: "1.19.0", otp: "28"},
        dependencies: key(:deps1),
        compile_config: key(:cfg),
        project: key(:proj),
        source_tree: %{tree: key(:t1), dirty?: false, dirty_hash: nil},
        mix_env: :dev
      }

      result = Cache.explain_miss(@kind, key(:x), now, was)
      assert result.changed == [:dependencies, :source_tree]
      assert result.unchanged == [:compile_config, :mix_env, :project, :toolchain]

      [header | lines] = result.lines
      assert header =~ "2 of 6 components changed"
      assert Enum.any?(lines, &(&1 =~ ~r/^  dependencies: CHANGED \w{12}… -> \w{12}…$/))
      assert Enum.any?(lines, &(&1 =~ "  toolchain: unchanged ({elixir=1.19.0,otp=28})"))

      assert Enum.any?(
               lines,
               &(&1 =~ "  source_tree: CHANGED {dirty?=false,dirty_hash=nil,tree=")
             )
    end

    test "with no recorded manifest every component is reported as unknown" do
      result = Cache.explain_miss(@kind, key(:x), %{toolchain: "a", project: "b"}, nil)
      assert result.changed == [:project, :toolchain]
      assert hd(result.lines) =~ "nothing recorded for this key"
      assert Enum.all?(tl(result.lines), &(&1 =~ "no recorded artifact"))
    end

    test "components absent on one side are flagged" do
      result = Cache.explain_miss(@kind, key(:x), %{a: "1"}, %{a: "1", b: "2"})
      assert result.changed == [:b]
      assert Enum.any?(result.lines, &(&1 == "  b: CHANGED 2 -> <absent>"))
    end
  end
end
