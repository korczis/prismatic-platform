# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule Sparkline.Repo do
  @moduledoc """
  Ecto repository for the Sparkline database with pagination support.
  """
  use Ecto.Repo,
    otp_app: :sparkline,
    adapter: Ecto.Adapters.Postgres

  import Ecto.Query

  @doc """
  Paginates query results.
  """
  def paginate(query, opts \\ []) do
    page = Keyword.get(opts, :page, 1) |> max(1)
    page_size = Keyword.get(opts, :page_size, 20) |> min(100) |> max(1)

    offset = (page - 1) * page_size

    # Get total count
    total_entries = query |> exclude(:order_by) |> exclude(:preload) |> aggregate(:count, :id)
    total_pages = ceil(total_entries / page_size)

    # Get paginated results
    results =
      query
      |> limit(^page_size)
      |> offset(^offset)
      |> all()

    %{
      entries: results,
      metadata: %{
        page_number: page,
        page_size: page_size,
        total_pages: total_pages,
        total_entries: total_entries
      }
    }
  end
end
