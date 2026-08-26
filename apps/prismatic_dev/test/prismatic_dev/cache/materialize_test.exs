defmodule Prismatic.Dev.Cache.MaterializeTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache.{Checksum, Layout, Materialize}

  setup do
    :ok = Layout.ensure()
    :ok
  end

  test "detected strategy is one of the three and the copy is content-identical", %{tmp_dir: tmp} do
    src =
      fixture_tree(tmp, "src", %{"a.txt" => "alpha", "sub/b.bin" => <<0, 1, 2>>, "e/.keep" => ""})

    File.mkdir_p!(Path.join(src, "empty"))
    dest = Path.join(tmp, "dest")

    assert {:ok, %{strategy: strategy, duration_ms: ms, logical_bytes: bytes}} =
             Materialize.materialize(src, dest)

    assert strategy in [:clone, :reflink, :copy]
    assert is_integer(ms) and ms >= 0
    assert bytes == 5 + 3
    assert File.dir?(Path.join(dest, "empty"))

    {:ok, %{checksum: a}} = Checksum.compute(src)
    {:ok, %{checksum: b}} = Checksum.compute(dest)
    assert a == b

    # On this machine (macOS/APFS primary) the probe is expected to clone.
    case :os.type() do
      {:unix, :darwin} -> assert Materialize.probe(Layout.tmp_dir()) in [:clone, :copy]
      _ -> :ok
    end
  end

  test "every strategy preserves symlinks as symlinks and never follows them", %{tmp_dir: tmp} do
    src = fixture_tree(tmp, "src", %{"real.txt" => "content"})
    File.ln_s!("real.txt", Path.join(src, "link"))
    File.ln_s!("/definitely/not/there", Path.join(src, "dangling"))

    for strategy <- [:copy, Materialize.detect()] |> Enum.uniq() do
      dest = Path.join(tmp, "dest-#{strategy}")
      assert {:ok, %{strategy: used}} = Materialize.materialize(src, dest, strategy: strategy)
      assert used in [:clone, :reflink, :copy]
      assert {:ok, ~c"real.txt"} = :file.read_link(String.to_charlist(Path.join(dest, "link")))

      assert {:ok, ~c"/definitely/not/there"} =
               :file.read_link(String.to_charlist(Path.join(dest, "dangling")))

      {:ok, %{checksum: a}} = Checksum.compute(src)
      {:ok, %{checksum: b}} = Checksum.compute(dest)
      assert a == b
    end
  end

  test "refuses an existing destination and a missing source", %{tmp_dir: tmp} do
    src = fixture_tree(tmp, "src")
    dest = Path.join(tmp, "dest")
    File.mkdir_p!(dest)
    assert {:error, {:destination_exists, ^dest}} = Materialize.materialize(src, dest)

    assert {:error, {:source_not_a_directory, _}} =
             Materialize.materialize(Path.join(tmp, "nope"), Path.join(tmp, "d2"))
  end

  test "probe never leaves files behind in the probe dir" do
    dir = Layout.tmp_dir()
    _ = Materialize.probe(dir)
    assert File.ls!(dir) == []
  end
end
