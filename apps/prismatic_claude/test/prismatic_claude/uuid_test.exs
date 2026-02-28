defmodule PrismaticClaude.UuidV4Test do
  use ExUnit.Case, async: true

  alias PrismaticClaude.UuidV4

  describe "uuid4/0" do
    test "generates valid UUID v4 format" do
      uuid = UuidV4.uuid4()
      assert is_binary(uuid)
      assert String.length(uuid) == 36
      assert String.match?(uuid, ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i)
    end

    test "generates unique UUIDs" do
      uuids = for _ <- 1..1000, do: UuidV4.uuid4()
      unique_uuids = Enum.uniq(uuids)
      assert length(unique_uuids) == 1000
    end

    test "version nibble is always 4" do
      for _ <- 1..100 do
        uuid = UuidV4.uuid4()
        # The 13th character (0-indexed 12) should be 4
        assert String.at(uuid, 14) == "4"
      end
    end

    test "variant bits are correct" do
      for _ <- 1..100 do
        uuid = UuidV4.uuid4()
        # The 17th character should be 8, 9, a, or b
        variant_char = String.at(uuid, 19)
        assert variant_char in ["8", "9", "a", "b"]
      end
    end
  end
end
