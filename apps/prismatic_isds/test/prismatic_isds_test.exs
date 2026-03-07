defmodule PrismaticIsdsTest do
  use ExUnit.Case, async: true

  test "configured? returns false without credentials" do
    refute PrismaticIsds.configured?()
  end
end
