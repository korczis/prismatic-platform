defmodule PrismaticApi.Plugs.PaginationTest do
  use ExUnit.Case, async: true

  alias PrismaticApi.Plugs.Pagination

  describe "init/1" do
    test "returns default options" do
      opts = Pagination.init([])

      assert opts.default_page_size == 50
      assert opts.max_page_size == 1000
    end

    test "accepts custom options" do
      opts = Pagination.init(default_page_size: 25, max_page_size: 500)

      assert opts.default_page_size == 25
      assert opts.max_page_size == 500
    end
  end

  describe "extract_pagination/2" do
    test "returns default page and page_size when not provided" do
      conn = %Plug.Conn{query_params: %{}}
      opts = %{default_page_size: 50, max_page_size: 1000}

      result = Pagination.extract_pagination(conn, opts)

      assert result.page == 1
      assert result.page_size == 50
      assert result.offset == 0
    end

    test "extracts page from query params" do
      conn = %Plug.Conn{query_params: %{"page" => "3"}}
      opts = %{default_page_size: 50, max_page_size: 1000}

      result = Pagination.extract_pagination(conn, opts)

      assert result.page == 3
      assert result.offset == 100
    end

    test "extracts page_size from query params" do
      conn = %Plug.Conn{query_params: %{"page_size" => "25"}}
      opts = %{default_page_size: 50, max_page_size: 1000}

      result = Pagination.extract_pagination(conn, opts)

      assert result.page_size == 25
    end

    test "caps page_size at max_page_size" do
      conn = %Plug.Conn{query_params: %{"page_size" => "5000"}}
      opts = %{default_page_size: 50, max_page_size: 1000}

      result = Pagination.extract_pagination(conn, opts)

      assert result.page_size == 1000
    end

    test "calculates correct offset" do
      conn = %Plug.Conn{query_params: %{"page" => "5", "page_size" => "20"}}
      opts = %{default_page_size: 50, max_page_size: 1000}

      result = Pagination.extract_pagination(conn, opts)

      assert result.page == 5
      assert result.page_size == 20
      assert result.offset == 80
    end

    test "uses default for invalid page value" do
      conn = %Plug.Conn{query_params: %{"page" => "invalid"}}
      opts = %{default_page_size: 50, max_page_size: 1000}

      result = Pagination.extract_pagination(conn, opts)

      assert result.page == 1
    end

    test "uses default for negative page value" do
      conn = %Plug.Conn{query_params: %{"page" => "-5"}}
      opts = %{default_page_size: 50, max_page_size: 1000}

      result = Pagination.extract_pagination(conn, opts)

      assert result.page == 1
    end

    test "uses default for zero page value" do
      conn = %Plug.Conn{query_params: %{"page" => "0"}}
      opts = %{default_page_size: 50, max_page_size: 1000}

      result = Pagination.extract_pagination(conn, opts)

      assert result.page == 1
    end
  end

  describe "to_opts/1" do
    test "wraps pagination in keyword list" do
      pagination = %{page: 2, page_size: 50, offset: 50}
      result = Pagination.to_opts(pagination)

      assert Keyword.keyword?(result)
      assert result[:pagination] == pagination
    end
  end

  describe "merge_opts/2" do
    test "merges pagination into existing opts" do
      opts = [foo: "bar", baz: 123]
      pagination = %{page: 2, page_size: 50, offset: 50}

      result = Pagination.merge_opts(opts, pagination)

      assert result[:foo] == "bar"
      assert result[:baz] == 123
      assert result[:pagination] == pagination
    end

    test "replaces existing pagination" do
      opts = [pagination: %{page: 1}]
      pagination = %{page: 2, page_size: 50, offset: 50}

      result = Pagination.merge_opts(opts, pagination)

      assert result[:pagination] == pagination
    end
  end

  describe "pagination_requested?/1" do
    test "returns true when page is present" do
      conn = %Plug.Conn{query_params: %{"page" => "2"}}
      assert Pagination.pagination_requested?(conn)
    end

    test "returns true when page_size is present" do
      conn = %Plug.Conn{query_params: %{"page_size" => "25"}}
      assert Pagination.pagination_requested?(conn)
    end

    test "returns false when neither is present" do
      conn = %Plug.Conn{query_params: %{"other" => "value"}}
      refute Pagination.pagination_requested?(conn)
    end

    test "returns false for empty query params" do
      conn = %Plug.Conn{query_params: %{}}
      refute Pagination.pagination_requested?(conn)
    end
  end

  describe "response_metadata/2" do
    test "calculates total_pages correctly" do
      pagination = %{page: 1, page_size: 10, offset: 0}
      result = Pagination.response_metadata(pagination, 95)

      assert result.total_pages == 10
      assert result.total_items == 95
    end

    test "sets has_next correctly" do
      pagination = %{page: 1, page_size: 10, offset: 0}
      result = Pagination.response_metadata(pagination, 25)

      assert result.has_next == true

      pagination2 = %{page: 3, page_size: 10, offset: 20}
      result2 = Pagination.response_metadata(pagination2, 25)

      assert result2.has_next == false
    end

    test "sets has_prev correctly" do
      pagination = %{page: 1, page_size: 10, offset: 0}
      result = Pagination.response_metadata(pagination, 25)

      assert result.has_prev == false

      pagination2 = %{page: 2, page_size: 10, offset: 10}
      result2 = Pagination.response_metadata(pagination2, 25)

      assert result2.has_prev == true
    end

    test "handles single page" do
      pagination = %{page: 1, page_size: 50, offset: 0}
      result = Pagination.response_metadata(pagination, 10)

      assert result.total_pages == 1
      assert result.has_next == false
      assert result.has_prev == false
    end

    test "handles empty results" do
      pagination = %{page: 1, page_size: 50, offset: 0}
      result = Pagination.response_metadata(pagination, 0)

      assert result.total_pages == 0
      assert result.has_next == false
      assert result.has_prev == false
    end
  end
end
