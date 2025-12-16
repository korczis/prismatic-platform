defmodule PrismaticClaude.UtilTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.Util

  describe "uuid4/0" do
    test "generates valid UUID v4" do
      uuid = Util.uuid4()
      assert is_binary(uuid)
      assert String.length(uuid) == 36
      assert String.match?(uuid, ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i)
    end

    test "generates unique UUIDs" do
      uuids = for _ <- 1..100, do: Util.uuid4()
      unique_uuids = Enum.uniq(uuids)
      assert length(unique_uuids) == 100
    end
  end

  describe "deep_merge/2" do
    test "merges flat maps" do
      map1 = %{a: 1, b: 2}
      map2 = %{b: 3, c: 4}
      result = Util.deep_merge(map1, map2)
      assert result == %{a: 1, b: 3, c: 4}
    end

    test "merges nested maps" do
      map1 = %{a: %{b: 1, c: 2}}
      map2 = %{a: %{c: 3, d: 4}}
      result = Util.deep_merge(map1, map2)
      assert result == %{a: %{b: 1, c: 3, d: 4}}
    end

    test "handles empty maps" do
      assert Util.deep_merge(%{}, %{a: 1}) == %{a: 1}
      assert Util.deep_merge(%{a: 1}, %{}) == %{a: 1}
      assert Util.deep_merge(%{}, %{}) == %{}
    end
  end
end
