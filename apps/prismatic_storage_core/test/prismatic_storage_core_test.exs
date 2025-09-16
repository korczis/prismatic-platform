defmodule PrismaticStorageCoreTest do
  use ExUnit.Case
  doctest PrismaticStorageCore

  test "validates config" do
    assert PrismaticStorageCore.validate_config([]) == {:ok, []}
  end
end
