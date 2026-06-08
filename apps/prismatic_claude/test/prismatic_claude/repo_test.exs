defmodule PrismaticClaude.RepoTest do
  @moduledoc """
  Tests for the `PrismaticClaude.Repo` placeholder.

  Asserts the graceful no-op contract: list queries return `[]` and
  aggregates return `0`, regardless of the (ignored) query argument, so
  callers degrade safely until real persistence is wired in.
  """
  use ExUnit.Case, async: true

  alias PrismaticClaude.Repo

  describe "all/2" do
    test "returns an empty list and ignores the query" do
      assert Repo.all(:any_query) == []
      assert Repo.all(%{some: :query}, limit: 10) == []
    end
  end

  describe "aggregate/3" do
    test "returns 0 for any aggregate" do
      assert Repo.aggregate(:any_query, :count) == 0
      assert Repo.aggregate(:any_query, :sum, :field) == 0
    end
  end
end
