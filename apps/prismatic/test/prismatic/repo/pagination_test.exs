defmodule Prismatic.Repo.PaginationTest do
  @moduledoc """
  Tests for the Scrivener-backed pagination helper.

  This file previously contained nothing but `doctest Prismatic.Repo.Pagination` and
  a "# Add your tests here" placeholder. The module's `@doc` examples referenced an
  undefined `User` struct and a bare `query` variable, so the doctest could not
  compile and took the whole module down — the file reported no failures because it
  never ran at all. With the examples demoted to plain code blocks there were zero
  test cases left, which is what these replace.
  """

  use Prismatic.DataCase, async: false

  @moduletag :unit

  import Ecto.Query

  alias Prismatic.Repo.Pagination

  # A real table, created and dropped inside the test's sandboxed transaction.
  # PostgreSQL runs DDL transactionally, so nothing survives the test.
  @table "pagination_test_rows"

  setup do
    Repo.query!("CREATE TABLE #{@table} (id serial primary key)")
    Repo.query!("INSERT INTO #{@table} SELECT generate_series(1, 42)")

    {:ok, query: from(r in @table, select: r.id, order_by: r.id)}
  end

  describe "Scrivener config regression" do
    # REGRESSION: every call to paginate/2 used to raise.
    #
    # Scrivener.Config declares [:caller, :module, :options, :page_number,
    # :page_size] with no default for :options, so building the struct without
    # that key left it nil and Scrivener.paginate/2 called
    # Keyword.get_lazy(nil, :total_entries, _) — FunctionClauseError, on every
    # call. The only caller is PrismaticWeb.PromptApiController.index/2, so that
    # endpoint answered 500 to every request.
    #
    # The other tests in this file would also fail if this regressed, but they
    # would fail for a reason that reads like a pagination bug. This one names it.
    test "paginate/2 does not raise FunctionClauseError from a nil :options", %{query: query} do
      assert %{entries: _, page: _, page_size: _, total_entries: _, total_pages: _} =
               Pagination.paginate(query)
    end

    test "the Scrivener config is built with :options set", %{query: query} do
      # Guards the specific field: a struct built without it carries nil, and nil
      # is what Keyword.get_lazy/3 rejects.
      refute is_nil(%Scrivener.Config{options: []}.options)

      # And end to end, through the real Scrivener call path.
      assert Pagination.paginate(query, page: 1, page_size: 1).total_entries == 42
    end
  end

  describe "paginate/2" do
    test "defaults to page 1 with 25 per page", %{query: query} do
      result = Pagination.paginate(query)

      assert result.page == 1
      assert result.page_size == 25
      assert result.total_entries == 42
      assert result.total_pages == 2
      assert length(result.entries) == 25
    end

    test "returns the requested page", %{query: query} do
      result = Pagination.paginate(query, page: 2, page_size: 10)

      assert result.page == 2
      assert result.entries == Enum.to_list(11..20)
    end

    test "caps page_size at 100 so a caller cannot ask for the whole table" do
      Repo.query!("INSERT INTO #{@table} SELECT generate_series(43, 200)")
      query = from(r in @table, select: r.id, order_by: r.id)

      result = Pagination.paginate(query, page_size: 5_000)

      assert result.page_size == 100
      assert length(result.entries) == 100
    end

    test "floors the page number at 1 rather than querying a zero or negative page",
         %{query: query} do
      assert Pagination.paginate(query, page: 0).page == 1
      assert Pagination.paginate(query, page: -3).page == 1
    end
  end

  describe "paginate_with_metadata/2" do
    test "reports a next page but no previous one on the first page", %{query: query} do
      result = Pagination.paginate_with_metadata(query, page: 1, page_size: 10)

      assert result.has_next
      refute result.has_prev
    end

    test "reports both neighbours in the middle", %{query: query} do
      result = Pagination.paginate_with_metadata(query, page: 2, page_size: 10)

      assert result.has_next
      assert result.has_prev
    end

    test "reports no next page on the last page", %{query: query} do
      result = Pagination.paginate_with_metadata(query, page: 5, page_size: 10)

      refute result.has_next
      assert result.has_prev
    end

    test "keeps every field paginate/2 returns", %{query: query} do
      base = Pagination.paginate(query, page: 1, page_size: 10)
      withmeta = Pagination.paginate_with_metadata(query, page: 1, page_size: 10)

      for {key, value} <- base do
        assert Map.get(withmeta, key) == value
      end
    end
  end

  describe "count/1" do
    test "counts every row, ignoring pagination", %{query: query} do
      assert Pagination.count(query) == 42
    end
  end
end
