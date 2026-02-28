defmodule PrismaticSystemTest do
  use ExUnit.Case
  doctest PrismaticSystem

  test "greets the world" do
    assert PrismaticSystem.hello() == :world
  end
end
