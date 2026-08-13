defmodule Prismatic.AIBridge.IDTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.ID

  doctest Prismatic.AIBridge.ID

  test "generates unique valid uuids" do
    ids = for _ <- 1..1000, do: ID.generate()
    assert Enum.all?(ids, &ID.valid?/1)
    assert length(Enum.uniq(ids)) == 1000
  end
end
