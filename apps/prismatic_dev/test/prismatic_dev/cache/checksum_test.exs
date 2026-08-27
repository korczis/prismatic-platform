defmodule Prismatic.Dev.Cache.ChecksumTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Cache.Checksum

  @moduletag :tmp_dir

  defp tree!(dir) do
    File.mkdir_p!(Path.join(dir, "sub/deeper"))
    File.write!(Path.join(dir, "a.txt"), "alpha")
    File.write!(Path.join(dir, "sub/b.bin"), <<0, 1, 2>>)
    File.write!(Path.join(dir, "sub/deeper/c.txt"), "gamma")
    File.ln_s!("../a.txt", Path.join(dir, "sub/link"))
    dir
  end

  test "compute/1 is deterministic and independent of path or mtime", %{tmp_dir: tmp} do
    a = tree!(Path.join(tmp, "a"))
    b = tree!(Path.join(tmp, "b"))
    File.touch!(Path.join(b, "a.txt"), {{2000, 1, 1}, {0, 0, 0}})

    assert {:ok, %{checksum: sum} = result} = Checksum.compute(a)
    assert {:ok, %{checksum: ^sum}} = Checksum.compute(a)
    assert {:ok, %{checksum: ^sum}} = Checksum.compute(b)
    assert sum =~ ~r/^[a-f0-9]{64}$/
    assert result.file_count == 3
  end

  test "one changed byte, a renamed file, or a changed mode changes the checksum", %{tmp_dir: tmp} do
    dir = tree!(Path.join(tmp, "t"))

    sum = fn ->
      {:ok, %{checksum: c}} = Checksum.compute(dir)
      c
    end

    base = sum.()

    File.write!(Path.join(dir, "a.txt"), "alphb")
    assert sum.() != base
    File.write!(Path.join(dir, "a.txt"), "alpha")
    assert sum.() == base

    File.rename!(Path.join(dir, "sub/b.bin"), Path.join(dir, "sub/b2.bin"))
    assert sum.() != base
    File.rename!(Path.join(dir, "sub/b2.bin"), Path.join(dir, "sub/b.bin"))

    File.chmod!(Path.join(dir, "a.txt"), 0o755)
    assert sum.() != base
  end

  test "entries/2 record symlinks by target and never follow them", %{tmp_dir: tmp} do
    dir = tree!(Path.join(tmp, "s"))
    {:ok, entries} = Checksum.entries(dir)
    link = Enum.find(entries, &(&1.path == "sub/link"))
    assert link.type == :symlink
    assert link.target == "../a.txt"

    File.rm!(Path.join(dir, "sub/link"))
    File.ln_s!("/etc/passwd", Path.join(dir, "sub/link"))
    {:ok, entries2} = Checksum.entries(dir)
    link2 = Enum.find(entries2, &(&1.path == "sub/link"))
    assert link2.type == :symlink
    assert link2.target == "/etc/passwd"
  end

  test "summarize/1 counts files and logical bytes", %{tmp_dir: tmp} do
    dir = tree!(Path.join(tmp, "z"))
    {:ok, entries} = Checksum.entries(dir)
    summary = Checksum.summarize(entries)
    assert summary.file_count == 3
    # Symlinks contribute the length of their target ("../a.txt" = 8): the
    # link itself is materialized, so it counts toward logical bytes.
    assert summary.logical_bytes == byte_size("alpha") + 3 + byte_size("gamma") + 8
  end

  test "file_sha256/1 matches :crypto", %{tmp_dir: tmp} do
    path = Path.join(tmp, "f")
    File.write!(path, "payload")
    expected = :crypto.hash(:sha256, "payload") |> Base.encode16(case: :lower)
    assert {:ok, ^expected} = Checksum.file_sha256(path)
    assert {:error, _} = Checksum.file_sha256(Path.join(tmp, "missing"))
  end
end
