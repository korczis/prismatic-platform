defmodule PrismaticStorageKuzuDB.Adapters.KuzuDBAdapterTest do
  @moduledoc """
  Tests for the co-located `PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter`
  placeholder. Asserts the graceful contract used by the knowledge-graph code:
  `new/1` returns a struct handle and `query/3` returns `{:ok, []}` while the
  real (env-gated) adapter is unavailable in this build.
  """
  use ExUnit.Case, async: true

  alias PrismaticStorageKuzuDB.Adapters.KuzuDBAdapter

  test "new/1 returns a struct handle" do
    assert %KuzuDBAdapter{} = KuzuDBAdapter.new()
    assert %KuzuDBAdapter{} = KuzuDBAdapter.new(url: "ignored")
  end

  test "query/2 and query/3 return {:ok, []}" do
    adapter = KuzuDBAdapter.new()
    assert {:ok, []} = KuzuDBAdapter.query(adapter, %{})
    assert {:ok, []} = KuzuDBAdapter.query(adapter, %{}, %{param: 1})
  end
end
