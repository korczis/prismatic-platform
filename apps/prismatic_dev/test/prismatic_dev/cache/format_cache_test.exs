defmodule Prismatic.Dev.Cache.FormatCacheTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Cache.FormatCache

  doctest FormatCache

  @moduletag :tmp_dir

  test "removes a cache written by another checkout", %{tmp_dir: tmp} do
    cache = FormatCache.path(tmp)
    File.mkdir_p!(Path.dirname(cache))
    # The shape Mix 1.19 writes: absolute subdirectories of the producer checkout.
    File.write!(cache, :erlang.term_to_binary({2, {[], [{"/other/checkout/apps/x", []}]}, []}))

    assert FormatCache.purge(tmp) == {:ok, :removed}
    refute File.exists?(cache)
  end

  test "reports a missing cache as absent", %{tmp_dir: tmp} do
    assert FormatCache.purge(tmp) == {:ok, :absent}
  end

  test "returns a typed error naming the file when it cannot be removed", %{tmp_dir: tmp} do
    # A directory in the file's place: File.rm/1 refuses it with a posix reason.
    cache = FormatCache.path(tmp)
    File.mkdir_p!(cache)

    assert {:error, {:format_cache_purge_failed, ^cache, reason}} = FormatCache.purge(tmp)
    assert is_atom(reason)
    assert File.dir?(cache)
  end
end
