defmodule PrismaticIsdsTest do
  use ExUnit.Case, async: true

  test "configured? returns boolean based on credential availability" do
    result = PrismaticIsds.configured?()
    assert is_boolean(result)
  end
end
