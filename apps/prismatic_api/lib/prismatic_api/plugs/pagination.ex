defmodule PrismaticApi.Plugs.Pagination do
  @moduledoc """
  Plug for extracting pagination parameters from query params.

  Extracts `page` and `page_size` from query parameters and passes them
  as `[pagination: %{page: N, page_size: M}]` in the opts keyword list.

  ## Defaults
  - page: 1
  - page_size: 50
  - max_page_size: 1000

  ## Usage

  Add to your router pipeline:

      plug PrismaticApi.Plugs.Pagination

  Or with custom options:

      plug PrismaticApi.Plugs.Pagination, default_page_size: 25, max_page_size: 500

  The pagination info is stored in `conn.assigns.pagination`.
  """

  @behaviour Plug

  @default_page 1
  @default_page_size 50
  @max_page_size 1000

  @type pagination :: %{
          page: pos_integer(),
          page_size: pos_integer(),
          offset: non_neg_integer()
        }

  @impl true
  @spec init(keyword()) :: map()
  def init(opts) do
    %{
      default_page_size: Keyword.get(opts, :default_page_size, @default_page_size),
      max_page_size: Keyword.get(opts, :max_page_size, @max_page_size)
    }
  end

  @impl true
  @spec call(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def call(conn, opts) do
    pagination = extract_pagination(conn, opts)
    Plug.Conn.assign(conn, :pagination, pagination)
  end

  @doc """
  Extract pagination from query parameters.

  ## Examples

      iex> extract_pagination(conn, %{default_page_size: 50, max_page_size: 1000})
      %{page: 1, page_size: 50, offset: 0}

  """
  @spec extract_pagination(Plug.Conn.t(), map()) :: pagination()
  def extract_pagination(conn, opts) do
    query_params = conn.query_params || %{}

    page = parse_page(query_params)
    page_size = parse_page_size(query_params, opts)

    %{
      page: page,
      page_size: page_size,
      offset: (page - 1) * page_size
    }
  end

  @doc """
  Build pagination opts for passing to functions that accept opts keyword list.

  ## Examples

      iex> to_opts(%{page: 2, page_size: 50, offset: 50})
      [pagination: %{page: 2, page_size: 50, offset: 50}]

  """
  @spec to_opts(pagination()) :: keyword()
  def to_opts(pagination) do
    [pagination: pagination]
  end

  @doc """
  Merge pagination into an existing opts keyword list.

  ## Examples

      iex> merge_opts([foo: "bar"], %{page: 2, page_size: 50, offset: 50})
      [foo: "bar", pagination: %{page: 2, page_size: 50, offset: 50}]

  """
  @spec merge_opts(keyword(), pagination()) :: keyword()
  def merge_opts(opts, pagination) do
    Keyword.put(opts, :pagination, pagination)
  end

  @doc """
  Check if pagination is requested via query params.
  """
  @spec pagination_requested?(Plug.Conn.t()) :: boolean()
  def pagination_requested?(conn) do
    query_params = conn.query_params || %{}
    Map.has_key?(query_params, "page") or Map.has_key?(query_params, "page_size")
  end

  @doc """
  Build pagination response metadata.

  ## Examples

      iex> response_metadata(%{page: 2, page_size: 50, offset: 50}, 150)
      %{
        page: 2,
        page_size: 50,
        total_items: 150,
        total_pages: 3,
        has_next: true,
        has_prev: true
      }

  """
  @spec response_metadata(pagination(), non_neg_integer()) :: map()
  def response_metadata(pagination, total_items) do
    total_pages = ceil(total_items / pagination.page_size)

    %{
      page: pagination.page,
      page_size: pagination.page_size,
      total_items: total_items,
      total_pages: total_pages,
      has_next: pagination.page < total_pages,
      has_prev: pagination.page > 1
    }
  end

  # Private helpers

  defp parse_page(query_params) do
    case Map.get(query_params, "page") do
      nil -> @default_page
      value -> parse_positive_integer(value, @default_page)
    end
  end

  defp parse_page_size(query_params, opts) do
    default = opts.default_page_size
    max = opts.max_page_size

    case Map.get(query_params, "page_size") do
      nil ->
        default

      value ->
        parsed = parse_positive_integer(value, default)
        min(parsed, max)
    end
  end

  defp parse_positive_integer(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} when int > 0 -> int
      _ -> default
    end
  end

  defp parse_positive_integer(value, _default) when is_integer(value) and value > 0, do: value
  defp parse_positive_integer(_value, default), do: default
end
