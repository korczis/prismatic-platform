defmodule PrismaticTest.AdapterPropertyTestTest do
  @moduledoc """
  Runs the doctests of `PrismaticTest.AdapterPropertyTest`.

  This file was a generated stub: `doctest PrismaticTest.AdapterPropertyTest`, a
  "# Add your tests here" placeholder, and a malformed module name
  (`Support.AdapterPropertyTesttest`). The doctests it pulled in called
  `map_value()` and `list_value()` unqualified — a doctest is compiled in the
  context of THIS module, not the documented one, so both were undefined and the
  whole file failed to compile. It therefore never ran, and reported no failures
  precisely because of that.
  """

  use ExUnit.Case, async: true

  doctest PrismaticTest.AdapterPropertyTest

  describe "generators used by the doctests" do
    test "map_value/0 generates maps carrying every declared key" do
      value = Enum.at(PrismaticTest.AdapterPropertyTest.map_value(), 0)

      assert is_map(value)

      for key <- [:name, :age, :active, :tags] do
        assert Map.has_key?(value, key), "generated map is missing #{inspect(key)}"
      end

      assert is_binary(value.name)
      assert value.age in 0..120
      assert is_boolean(value.active)
      assert is_list(value.tags)
    end

    test "list_value/0 generates lists of strings and integers" do
      value = Enum.at(PrismaticTest.AdapterPropertyTest.list_value(), 0)

      assert is_list(value)
      assert Enum.all?(value, &(is_binary(&1) or is_integer(&1)))
    end
  end
end
