defmodule Prismatic.Repo.Pagination do
  @moduledoc """
  Pagination helpers for Ecto queries using Scrivener.

  Provides a standardized pagination interface for all queries in the Prismatic platform.
  """

  alias Prismatic.Repo

  @type page_info :: %{
          entries: list(),
          page: pos_integer(),
          page_size: pos_integer(),
          total_entries: non_neg_integer(),
          total_pages: non_neg_integer()
        }

  @doc """
  Paginate an Ecto query using Scrivener.

  ## Options
    * `:page` - Page number (default: 1)
    * `:page_size` - Number of items per page (default: 25, max: 100)

  ## Examples

  Not an `iex>` doctest: `User` is a stand-in schema that does not exist here and
  `[%User{}, ...]` is not valid Elixir, so as an `iex>` block this could not compile
  and took the whole `Prismatic.Repo.PaginationTest` module down with it — every
  test in that file silently stopped running.

      query = from u in User, where: u.active == true
      Pagination.paginate(query, page: 1, page_size: 10)
      #=> %{
      #=>   entries: [%User{}, ...],
      #=>   page: 1,
      #=>   page_size: 10,
      #=>   total_entries: 42,
      #=>   total_pages: 5
      #=> }
  """
  @spec paginate(Ecto.Queryable.t(), keyword) :: page_info
  def paginate(queryable, opts \\ []) do
    page = Keyword.get(opts, :page, 1)
    page_size = min(Keyword.get(opts, :page_size, 25), 100)

    # Use Scrivener.Ecto pagination
    scrivener_config = %Scrivener.Config{
      page_number: max(page, 1),
      page_size: page_size,
      module: Repo,
      # `Scrivener.Config` has no default for :options, so leaving it out left it nil
      # and Scrivener.paginate/2 called Keyword.get_lazy(nil, :total_entries, ...) —
      # every call to paginate/2 raised FunctionClauseError. The only caller,
      # PrismaticWeb.PromptApiController.index/2 (GET /api/.../prompts), therefore
      # returned a 500 on every request. It went unnoticed because this module's test
      # file could not compile: its `doctest` referenced an undefined `User` struct,
      # so no test in it ever ran.
      options: []
    }

    paginated = Scrivener.paginate(queryable, scrivener_config)

    %{
      entries: paginated.entries,
      page: paginated.page_number,
      page_size: paginated.page_size,
      total_entries: paginated.total_entries,
      total_pages: paginated.total_pages
    }
  end

  @doc """
  Paginate an Ecto query with additional metadata.

  Returns the same structure as `paginate/2` but with additional fields:
    * `has_next` - Boolean indicating if there's a next page
    * `has_prev` - Boolean indicating if there's a previous page

  ## Examples

  Not an `iex>` doctest — `query` is a stand-in for a caller-supplied Ecto query
  and has no value here.

      Pagination.paginate_with_metadata(query, page: 2, page_size: 10)
      #=> %{
        entries: [...],
        page: 2,
        page_size: 10,
        total_entries: 42,
        total_pages: 5,
        has_next: true,
        has_prev: true
      }
  """
  @spec paginate_with_metadata(Ecto.Queryable.t(), keyword) :: map
  def paginate_with_metadata(queryable, opts \\ []) do
    result = paginate(queryable, opts)

    Map.merge(result, %{
      has_next: result.page < result.total_pages,
      has_prev: result.page > 1
    })
  end

  @doc """
  Get total count for a query without pagination.

  Useful for displaying total counts in UI.

  ## Examples

  Not an `iex>` doctest — `query` is a stand-in for a caller-supplied Ecto query.

      Pagination.count(query)
      #=> 42
  """
  @spec count(Ecto.Queryable.t()) :: non_neg_integer()
  def count(queryable) do
    Repo.aggregate(queryable, :count)
  end
end
