defmodule PrismaticWeb.Repo do
  use Ecto.Repo,
    otp_app: :prismatic_web,
    adapter: Ecto.Adapters.Postgres

  import Ecto.Query

  @doc """
  Paginates a query.

  ## Options

  - `:page` - Page number (default: 1)
  - `:page_size` - Items per page (default: 20)

  ## Examples

      iex> Repo.paginate(MyQuery, page: 2, page_size: 10)
      [%MySchema{}, ...]

  """
  def paginate(query, opts \\ []) do
    page = Keyword.get(opts, :page, 1)
    page_size = Keyword.get(opts, :page_size, 20)

    offset = (page - 1) * page_size

    query
    |> limit(^page_size)
    |> offset(^offset)
    |> all()
  end

  # Debug log to print the DB URL at startup for Fly.io deploy troubleshooting
  @impl true
  def init(_type, config) do
    url = Keyword.get(config, :url)
    IO.puts("[DEBUG] PrismaticWeb.Repo starting with DB URL: #{url}")
    {:ok, config}
  end
end
