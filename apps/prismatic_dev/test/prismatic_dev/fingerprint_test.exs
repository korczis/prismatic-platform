defmodule Prismatic.Dev.FingerprintTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.GitFixture

  doctest Fingerprint

  @hex64 ~r/^[0-9a-f]{64}$/

  defp fixture_repo!(tmp, extra \\ %{}) do
    files =
      Map.merge(
        %{
          "mix.exs" => "defmodule Root.MixProject do\nend\n",
          "mix.lock" => "%{}\n",
          "apps/b_app/mix.exs" => "defmodule B do\nend\n",
          "apps/a_app/mix.exs" => "defmodule A do\nend\n",
          "config/config.exs" => """
          import Config
          # import_config "commented_out.exs"
          import_config "shared/base.exs"
          import_config "\#{config_env()}.exs"
          """,
          "config/shared/base.exs" => "import Config\nimport_config \"nested.exs\"\n",
          "config/shared/nested.exs" => "import Config\n",
          "config/dev.exs" => "import Config\n",
          "config/test.exs" => "import Config\nimport_config \"test.auto.exs\"\n",
          "config/test.auto.exs" => "import Config\n",
          "config/runtime.exs" => "import Config\n"
        },
        extra
      )

    GitFixture.init_main!(Path.join(tmp, "repo"), files)
  end

  describe "toolchain/0" do
    test "is pure data with the expected shape" do
      t = Fingerprint.toolchain()
      assert t.os =~ "/"
      assert t.arch == to_string(:erlang.system_info(:system_architecture))
      assert t.otp_release == to_string(:erlang.system_info(:otp_release))
      assert t.erts_version == to_string(:erlang.system_info(:version))
      assert t.elixir_version == System.version()
      assert is_nil(t.cc) or is_binary(t.cc)
      assert is_nil(t.rustc) or is_binary(t.rustc)
      assert Fingerprint.toolchain() == t
    end
  end

  describe "dependencies/1" do
    @tag :tmp_dir
    test "hashes mix.lock and changes with it; nil when absent", %{tmp_dir: tmp} do
      root = fixture_repo!(tmp)
      first = Fingerprint.dependencies(root)
      assert first =~ @hex64

      File.write!(Path.join(root, "mix.lock"), "%{\"x\" => 1}\n")
      assert Fingerprint.dependencies(root) != first

      File.rm!(Path.join(root, "mix.lock"))
      assert Fingerprint.dependencies(root) == nil
    end
  end

  describe "compile_config/2" do
    @tag :tmp_dir
    test "walks literal imports recursively, expands config_env, excludes runtime.exs", %{
      tmp_dir: tmp
    } do
      root = fixture_repo!(tmp)

      assert %{hash: hash, files: files} = Fingerprint.compile_config(root, :test)
      assert hash =~ @hex64

      assert files == [
               "config/config.exs",
               "config/shared/base.exs",
               "config/shared/nested.exs",
               "config/test.exs",
               "config/test.auto.exs"
             ]

      refute "config/runtime.exs" in files
      refute "config/commented_out.exs" in files
    end

    @tag :tmp_dir
    test "env selects a different closure and key", %{tmp_dir: tmp} do
      root = fixture_repo!(tmp)
      dev = Fingerprint.compile_config(root, :dev)
      test = Fingerprint.compile_config(root, :test)

      assert "config/dev.exs" in dev.files
      refute "config/test.exs" in dev.files
      assert dev.hash != test.hash
    end

    @tag :tmp_dir
    test "runtime.exs edits do not move the hash; closure edits do", %{tmp_dir: tmp} do
      root = fixture_repo!(tmp)
      before = Fingerprint.compile_config(root, :dev).hash

      File.write!(Path.join(root, "config/runtime.exs"), "import Config\n# changed\n")
      assert Fingerprint.compile_config(root, :dev).hash == before

      File.write!(Path.join(root, "config/shared/nested.exs"), "import Config\n# changed\n")
      assert Fingerprint.compile_config(root, :dev).hash != before
    end

    @tag :tmp_dir
    test "dangling import stays visible in the file list", %{tmp_dir: tmp} do
      root =
        fixture_repo!(tmp, %{"config/dev.exs" => "import Config\nimport_config \"ghost.exs\"\n"})

      assert "config/ghost.exs" in Fingerprint.compile_config(root, :dev).files
    end

    @tag :tmp_dir
    test "missing config/config.exs yields nil hash and no files", %{tmp_dir: tmp} do
      root = fixture_repo!(tmp)
      File.rm_rf!(Path.join(root, "config"))
      assert Fingerprint.compile_config(root, :dev) == %{hash: nil, files: []}
    end

    @tag :tmp_dir
    test "config_env()/Mix.env() interpolation resolves with extra whitespace in the braces",
         %{tmp_dir: tmp} do
      root =
        fixture_repo!(tmp, %{
          "config/config.exs" => """
          import Config
          import_config "\#{ config_env() }.exs"
          """
        })

      assert "config/dev.exs" in Fingerprint.compile_config(root, :dev).files
    end

    @tag :tmp_dir
    test "Mix.env() interpolation (not just config_env()) is also recognized", %{tmp_dir: tmp} do
      root =
        fixture_repo!(tmp, %{
          "config/config.exs" => """
          import Config
          import_config "\#{Mix.env()}.exs"
          """
        })

      assert "config/test.exs" in Fingerprint.compile_config(root, :test).files
    end
  end

  describe "project/1" do
    @tag :tmp_dir
    test "covers root mix.exs and every apps/*/mix.exs, order-independent", %{tmp_dir: tmp} do
      root = fixture_repo!(tmp)
      first = Fingerprint.project(root)
      assert first =~ @hex64

      File.write!(Path.join(root, "apps/a_app/mix.exs"), "defmodule A do\n  # v2\nend\n")
      second = Fingerprint.project(root)
      assert second != first

      GitFixture.write_files!(root, %{"apps/c_app/mix.exs" => "defmodule C do\nend\n"})
      assert Fingerprint.project(root) != second
    end
  end

  describe "source_tree/1" do
    @tag :tmp_dir
    test "clean tree reports the HEAD tree id; dirty tree adds a diff hash", %{tmp_dir: tmp} do
      root = fixture_repo!(tmp)
      tree = GitFixture.git!(root, ["rev-parse", "HEAD^{tree}"])

      assert Fingerprint.source_tree(root) == %{tree: tree, dirty?: false, diff: nil}

      File.write!(Path.join(root, "mix.exs"), "defmodule Root.MixProject do\n  # dirty\nend\n")
      dirty = Fingerprint.source_tree(root)
      assert dirty.tree == tree
      assert dirty.dirty?
      assert dirty.diff =~ @hex64

      GitFixture.git!(root, ["add", "-A"])
      staged = Fingerprint.source_tree(root)
      assert staged.dirty?, "staged-but-uncommitted changes still differ from HEAD"

      GitFixture.git!(root, ["commit", "-q", "-m", "dirty"])
      committed = Fingerprint.source_tree(root)
      refute committed.dirty?
      assert committed.tree != tree
    end
  end

  describe "algorithm_version/0" do
    # #2077: version-1 seeds were published from worktree builds where dev and
    # test shared one lib/ tree. Keys must move so they can never be selected
    # for the per-env layout.
    test "is past the shared-tree layout (version 1)" do
      assert Fingerprint.algorithm_version() >= 2
    end

    test "is part of build_seed_key" do
      fp = Fingerprint.from_components(%{mix_env: :dev, project: "x"})
      v1_input = %{mix_env: :dev, project: "x", algorithm_version: 1}
      v1 = v1_input |> Fingerprint.canonical() |> Fingerprint.sha256()

      # Positive control: the same construction reproduces today's key, so the
      # refute below compares like with like.
      current_input = %{v1_input | algorithm_version: Fingerprint.algorithm_version()}
      current = current_input |> Fingerprint.canonical() |> Fingerprint.sha256()
      assert Fingerprint.build_seed_key(fp) == current

      refute Fingerprint.build_seed_key(fp) == v1
    end
  end

  describe "compute/2, diff/2, build_seed_key/1" do
    @tag :tmp_dir
    test "is deterministic and carries the algorithm version", %{tmp_dir: tmp} do
      root = fixture_repo!(tmp)
      a = Fingerprint.compute(root, :dev)
      b = Fingerprint.compute(root, :dev)

      assert a.version == Fingerprint.algorithm_version()
      assert a.key =~ @hex64
      assert a == b
      assert Fingerprint.diff(a, b) == Enum.map(Fingerprint.components(), &{&1, :unchanged})
    end

    @tag :tmp_dir
    test "source-only change moves key but not build_seed_key", %{tmp_dir: tmp} do
      root = fixture_repo!(tmp)
      before = Fingerprint.compute(root, :dev)

      GitFixture.write_files!(root, %{"lib/foo.ex" => "defmodule Foo do\nend\n"})
      GitFixture.git!(root, ["add", "-A"])
      GitFixture.git!(root, ["commit", "-q", "-m", "source"])
      after_ = Fingerprint.compute(root, :dev)

      assert after_.key != before.key
      assert Fingerprint.build_seed_key(after_) == Fingerprint.build_seed_key(before)

      assert Fingerprint.diff(before, after_) |> Keyword.fetch!(:source_tree) == :changed

      assert Fingerprint.diff(before, after_)
             |> Keyword.delete(:source_tree)
             |> Keyword.values()
             |> Enum.uniq() == [:unchanged]
    end

    @tag :tmp_dir
    test "mix.lock change moves both keys and names the component", %{tmp_dir: tmp} do
      root = fixture_repo!(tmp)
      before = Fingerprint.compute(root, :dev)
      File.write!(Path.join(root, "mix.lock"), "%{\"dep\" => 2}\n")
      after_ = Fingerprint.compute(root, :dev)

      assert after_.key != before.key
      assert Fingerprint.build_seed_key(after_) != Fingerprint.build_seed_key(before)
      assert Fingerprint.diff(before, after_) |> Keyword.fetch!(:dependencies) == :changed
    end

    @tag :tmp_dir
    test "key serialisation contains no absolute paths", %{tmp_dir: tmp} do
      root = fixture_repo!(tmp)
      fp = Fingerprint.compute(root, :dev)
      serialised = fp.components |> Fingerprint.canonical() |> IO.iodata_to_binary()
      refute serialised =~ root
      refute serialised =~ tmp
    end

    test "from_components/1 rejects unknown components" do
      assert_raise ArgumentError, ~r/unknown fingerprint components/, fn ->
        Fingerprint.from_components(%{bogus: 1})
      end
    end

    test "to_map/1 exposes version, key, build_seed_key and components" do
      fp = Fingerprint.from_components(%{mix_env: :dev, project: "p"})
      map = Fingerprint.to_map(fp)
      assert map.version == fp.version
      assert map.key == fp.key
      assert map.build_seed_key == Fingerprint.build_seed_key(fp)
      assert map.components == %{mix_env: :dev, project: "p"}
      assert is_binary(JSON.encode!(map))
    end
  end

  # ── properties ───────────────────────────────────────────────────────────

  defp scalar,
    do: one_of([string(:printable), integer(), boolean(), constant(nil), atom(:alphanumeric)])

  defp component_value do
    tree(scalar(), fn child ->
      one_of([
        list_of(child, max_length: 4),
        map_of(atom(:alphanumeric), child, max_length: 4),
        map_of(string(:alphanumeric, min_length: 1), child, max_length: 4)
      ])
    end)
  end

  defp components_gen do
    fixed_map(%{
      toolchain: component_value(),
      dependencies: component_value(),
      compile_config: component_value(),
      project: component_value(),
      source_tree: component_value(),
      mix_env: member_of([:dev, :test, :prod])
    })
  end

  property "same components always produce the same key and seed key" do
    check all components <- components_gen() do
      a = Fingerprint.from_components(components)
      b = Fingerprint.from_components(components)
      assert a.key == b.key
      assert Fingerprint.build_seed_key(a) == Fingerprint.build_seed_key(b)
    end
  end

  property "changing any single component changes the key" do
    check all components <- components_gen(),
              name <- member_of(Fingerprint.components()),
              replacement <- component_value(),
              replacement != Map.fetch!(components, name) do
      base = Fingerprint.from_components(components)
      changed = Fingerprint.from_components(Map.put(components, name, replacement))

      assert base.key != changed.key
      assert Fingerprint.diff(base, changed) |> Keyword.fetch!(name) == :changed

      if name == :source_tree do
        assert Fingerprint.build_seed_key(base) == Fingerprint.build_seed_key(changed)
      else
        assert Fingerprint.build_seed_key(base) != Fingerprint.build_seed_key(changed)
      end
    end
  end

  property "serialisation is independent of map/keyword insertion order" do
    check all pairs <-
                uniq_list_of({atom(:alphanumeric), scalar()},
                  min_length: 1,
                  max_length: 8,
                  uniq_fun: &elem(&1, 0)
                ),
              seed <- integer() do
      shuffled = Enum.shuffle(pairs)
      _ = seed

      as_keyword = IO.iodata_to_binary(Fingerprint.canonical(pairs))
      as_shuffled_keyword = IO.iodata_to_binary(Fingerprint.canonical(shuffled))
      as_map = IO.iodata_to_binary(Fingerprint.canonical(Map.new(shuffled)))

      assert as_keyword == as_shuffled_keyword
      assert as_keyword == as_map

      a = Fingerprint.from_components(%{project: pairs})
      b = Fingerprint.from_components(%{project: Map.new(shuffled)})
      assert a.key == b.key
    end
  end
end
