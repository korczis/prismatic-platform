defmodule Prismatic.Repo.Pagination do
  @moduledoc """
  Minimal pagination contract to decouple from any specific lib.
  """

  @type page_info :: %{
          entries: list(),
          page: pos_integer(),
          page_size: pos_integer(),
          total_entries: non_neg_integer(),
          total_pages: non_neg_integer()
        }

  @spec paginate(Ecto.Queryable.t(), keyword) :: page_info
  def paginate(_queryable, _opts \\ []) do
    raise "Repo.Pagination.paginate/2 NOT IMPLEMENTED"
  end
end