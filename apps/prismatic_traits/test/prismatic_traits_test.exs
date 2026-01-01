defmodule PrismaticTraitsTest do
  use ExUnit.Case, async: true

  describe "categories/0" do
    test "returns list of trait categories" do
      categories = PrismaticTraits.categories()

      assert is_list(categories)
      assert length(categories) > 40
      assert :cognitive in categories
      assert :emotional in categories
      assert :behavioral in categories
    end
  end

  describe "stats/0" do
    test "returns statistics map" do
      stats = PrismaticTraits.stats()

      assert is_map(stats)
      assert stats.total_categories > 40
      assert stats.total_traits > 900
      assert stats.version == "0.1.0"
    end
  end
end
