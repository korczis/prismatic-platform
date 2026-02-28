defmodule PrismaticOsintCoreTest do
  use ExUnit.Case
  doctest PrismaticOsintCore

  test "returns application version" do
    assert is_binary(PrismaticOsintCore.version())
  end
end
