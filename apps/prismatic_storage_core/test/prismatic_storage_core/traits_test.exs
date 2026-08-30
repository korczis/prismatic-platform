defmodule PrismaticStorageCore.TraitsTest do
  @moduledoc """
  Tests for the storage trait catalogue.

  This file previously held only `doctest PrismaticStorageCore.Traits` and a
  "# Add your tests here" placeholder — and this app's test_helper does
  `ExUnit.start(exclude: [:doctest])`, so it ran ZERO tests. That is also why the
  module's doctests were allowed to go stale: `all/0` gained `Exportable` and the
  documented count stayed at six for as long as nobody could see it.

  These assertions do not depend on the doctest tag, so they hold whether or not
  the exclusion is lifted (see #2047).
  """

  use ExUnit.Case, async: true

  @moduletag :unit

  alias PrismaticStorageCore.Traits

  describe "all/0" do
    test "is the union of the category lists, with no duplicates" do
      all = Traits.all()

      assert length(all) == length(Enum.uniq(all)), "all/0 contains duplicates: #{inspect(all)}"

      categorised =
        (Traits.basic() ++ Traits.advanced() ++ Traits.portability()) |> Enum.uniq()

      assert MapSet.new(categorised) |> MapSet.subset?(MapSet.new(all)),
             "a categorised trait is missing from all/0: " <>
               inspect(MapSet.difference(MapSet.new(categorised), MapSet.new(all)))
    end

    test "every listed trait is a module that exists" do
      for trait <- Traits.all() do
        assert Code.ensure_loaded?(trait), "#{inspect(trait)} is listed but not loadable"
      end
    end

    test "includes Exportable" do
      # Regression: Exportable was added to all/0 without the docs following, and
      # the stale doctest asserting six entries could not fire because doctests
      # are excluded app-wide.
      assert PrismaticStorageCore.Traits.Exportable in Traits.all()
    end
  end

  describe "category lists" do
    test "basic/0 holds the two foundational traits" do
      assert Traits.basic() == [
               PrismaticStorageCore.Traits.Storable,
               PrismaticStorageCore.Traits.Identifiable
             ]
    end

    test "portability/0 holds the movement traits" do
      assert Traits.portability() == [
               PrismaticStorageCore.Traits.Streamable,
               PrismaticStorageCore.Traits.Exportable
             ]
    end

    test "basic and advanced do not overlap" do
      assert MapSet.disjoint?(MapSet.new(Traits.basic()), MapSet.new(Traits.advanced()))
    end

    test "every category entry also appears in all/0" do
      for {name, list} <- [
            basic: Traits.basic(),
            advanced: Traits.advanced(),
            portability: Traits.portability()
          ],
          trait <- list do
        assert trait in Traits.all(),
               "#{inspect(trait)} is in #{name}/0 but missing from all/0"
      end
    end
  end
end
