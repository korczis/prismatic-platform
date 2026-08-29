defmodule PrismaticTest.FixturesTest do
  @moduledoc """
  Tests for the shared test-data fixtures.

  This file was a generated stub — the malformed module name `Support.FixturesTest`
  for a module actually called `PrismaticTest.Fixtures`, a `doctest`, and a
  "# Add your tests here" placeholder. Two of the documented examples called
  `kuzudb_connection()` and `meilisearch_adapter()` unqualified, and those helpers
  live in *other* modules (`PrismaticTest.KuzudbHelpers`,
  `PrismaticTest.MeilisearchHelpers`), so the doctest could not compile and took
  this whole module down. Both are now illustrative blocks, since they also need a
  live backend, and these are the real tests.
  """

  use ExUnit.Case, async: true

  @moduletag :unit

  doctest PrismaticTest.Fixtures

  alias PrismaticTest.Fixtures

  describe "unique_key/1" do
    test "is unique across calls" do
      keys = for _ <- 1..100, do: Fixtures.unique_key()
      assert length(Enum.uniq(keys)) == 100
    end

    test "honours the prefix" do
      assert String.starts_with?(Fixtures.unique_key("custom"), "custom")
    end
  end

  describe "test_batch/3" do
    test "produces the requested number of distinct keys" do
      batch = Fixtures.test_batch(25)

      assert length(batch) == 25

      keys = Enum.map(batch, fn {k, _v} -> k end)
      assert length(Enum.uniq(keys)) == 25
    end

    # REGRESSION: `Enum.map(1..count, ...)` without an explicit step builds a
    # DESCENDING range when count < 1, so test_batch(0) returned [{...}, {...}] —
    # two items for a request of none.
    test "returns an empty batch for zero or negative counts" do
      assert Fixtures.test_batch(0) == []
      assert Fixtures.test_batch(-3) == []
    end
  end

  describe "user_fixture/1 and product_fixture/1" do
    test "user carries the documented keys" do
      user = Fixtures.user_fixture()

      for key <- [:name, :email] do
        assert Map.has_key?(user, key), "user fixture missing #{inspect(key)}"
      end
    end

    test "supplied attributes override the defaults" do
      assert Fixtures.user_fixture(%{name: "Overridden"}).name == "Overridden"
    end

    test "product carries the documented keys" do
      assert Map.has_key?(Fixtures.product_fixture(), :name)
    end
  end

  describe "graph fixtures" do
    test "a relationship records both endpoints" do
      rel = Fixtures.graph_relationship_fixture("from-1", "to-2")

      # The fixture names these :from/:to, not :from_id/:to_id.
      assert rel.from == "from-1"
      assert rel.to == "to-2"
      assert is_binary(rel.type)
    end

    test "person and company fixtures are distinct maps" do
      assert is_map(Fixtures.graph_person_fixture())
      assert is_map(Fixtures.graph_company_fixture())
    end
  end
end
