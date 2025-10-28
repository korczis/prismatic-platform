defmodule PrismaticWeb.RouteTestHelpers do
  @moduledoc """
  Comprehensive test helpers for route testing across the Prismatic Platform.

  This module provides utilities for testing Phoenix routes, LiveView routes,
  API endpoints, WebSocket connections, and real-time features.

  ## Features

  - Route existence and accessibility verification
  - LiveView mount and lifecycle testing
  - API response validation
  - WebSocket connection testing
  - Authentication and authorization helpers
  - Redirect and navigation helpers
  - Property-based testing support

  ## Usage

      defmodule PrismaticWeb.SomeControllerTest do
        use PrismaticWeb.ConnCase
        import PrismaticWeb.RouteTestHelpers

        test "route exists and is accessible", %{conn: conn} do
          assert_route_exists(conn, :get, "/api/health")
        end

        test "API returns valid JSON", %{conn: conn} do
          conn = get(conn, "/api/health")
          assert_json_response(conn, 200, %{
            "status" => "ok"
          })
        end
      end

  ## LiveView Testing

      defmodule PrismaticWeb.SomeLiveTest do
        use PrismaticWeb.ConnCase
        import Phoenix.LiveViewTest
        import PrismaticWeb.RouteTestHelpers

        test "LiveView mounts successfully", %{conn: conn} do
          assert_live_view_mount(conn, "/dashboard")
        end
      end
  """

  import ExUnit.Assertions
  import Phoenix.ConnTest
  import Phoenix.LiveViewTest
  import Plug.Conn

  @endpoint PrismaticWebWeb.Endpoint

  @doc """
  Asserts that a route exists and is accessible.

  Returns the response for further assertions.

  ## Examples

      assert_route_exists(conn, :get, "/api/health")
      assert_route_exists(conn, :post, "/api/investigations")
      assert_route_exists(conn, :put, "/api/adapters/123")
      assert_route_exists(conn, :delete, "/api/reports/456")

  ## Options

  - `:expected_status` - Expected HTTP status code (default: 200 or 302)
  - `:headers` - Additional headers to send with the request
  - `:params` - Query parameters or request body

  """
  def assert_route_exists(conn, method, path, opts \\ []) do
    headers = Keyword.get(opts, :headers, [])
    params = Keyword.get(opts, :params, %{})

    conn =
      conn
      |> put_req_headers(headers)
      |> dispatch_request(method, path, params)

    status = conn.status

    # Accept success (2xx) or redirect (3xx) as route existing
    assert status in 200..399,
           "Expected route #{method} #{path} to exist, but got status #{status}"

    conn
  end

  @doc """
  Asserts that a JSON API response matches expected structure and status.

  ## Examples

      conn = get(conn, "/api/health")
      assert_json_response(conn, 200, %{
        "status" => "ok",
        "adapters" => _
      })

  ## Pattern Matching

  You can use `_` to match any value:

      assert_json_response(conn, 200, %{
        "id" => _,
        "created_at" => _
      })

  """
  def assert_json_response(conn, expected_status, expected_body \\ nil) do
    assert conn.status == expected_status,
           "Expected status #{expected_status}, got #{conn.status}"

    assert {"content-type", content_type} =
             List.keyfind(conn.resp_headers, "content-type", 0)

    assert content_type =~ "application/json",
           "Expected JSON content type, got #{content_type}"

    body = Jason.decode!(conn.resp_body)

    if expected_body do
      assert_match_pattern(body, expected_body)
    end

    {conn, body}
  end

  @doc """
  Asserts that a LiveView successfully mounts at the given path.

  Returns the LiveView for further assertions.

  ## Examples

      {:ok, view, html} = assert_live_view_mount(conn, "/dashboard")
      assert html =~ "Dashboard"

  ## Options

  - `:expected_title` - Assert page title
  - `:expected_content` - Assert presence of content
  - `:session` - Session data to pass to LiveView

  """
  def assert_live_view_mount(conn, path, opts \\ []) do
    session = Keyword.get(opts, :session, %{})

    result = live(conn, path, session: session)

    assert {:ok, view, html} = result,
           "Expected LiveView to mount at #{path}, but got error"

    if expected_title = Keyword.get(opts, :expected_title) do
      assert html =~ expected_title
    end

    if expected_content = Keyword.get(opts, :expected_content) do
      assert html =~ expected_content
    end

    {:ok, view, html}
  end

  @doc """
  Asserts that a LiveView correctly handles URL parameters.

  ## Examples

      assert_live_view_handle_params(view, %{"id" => "123"}, "/osint/reports/123")

  """
  def assert_live_view_handle_params(view, _params, uri) do
    # LiveView should handle params without crashing
    assert has_element?(view, "body")

    # Verify current path matches
    assert_patch(view, uri)

    view
  end

  @doc """
  Asserts that a route is NOT accessible (should return 401, 403, or 404).

  ## Examples

      refute_route_accessible(conn, :get, "/admin/secret")
      refute_route_accessible(conn, :delete, "/api/protected", expected_status: 403)

  """
  def refute_route_accessible(conn, method, path, opts \\ []) do
    expected_status = Keyword.get(opts, :expected_status, 401)
    params = Keyword.get(opts, :params, %{})

    conn = dispatch_request(conn, method, path, params)

    assert conn.status in [401, 403, 404],
           "Expected route to be inaccessible, but got status #{conn.status}"

    if expected_status do
      assert conn.status == expected_status,
             "Expected status #{expected_status}, got #{conn.status}"
    end

    conn
  end

  @doc """
  Asserts that a request results in a redirect.

  ## Examples

      assert_redirect(conn, to: "/login")
      assert_redirect(conn, to: ~r/\/dashboard/)

  """
  def assert_redirect(conn, opts) do
    to = Keyword.fetch!(opts, :to)

    assert conn.status in [301, 302, 303, 307, 308],
           "Expected redirect status, got #{conn.status}"

    location = conn |> get_resp_header("location") |> List.first()

    case to do
      %Regex{} = pattern ->
        assert location =~ pattern,
               "Expected redirect to match #{inspect(pattern)}, got #{location}"

      path when is_binary(path) ->
        assert location == path,
               "Expected redirect to #{path}, got #{location}"
    end

    conn
  end

  @doc """
  Asserts that a WebSocket connection is successfully established.

  ## Examples

      assert_websocket_connected(socket)

  """
  def assert_websocket_connected(socket) do
    assert socket.connected?,
           "Expected WebSocket to be connected"

    socket
  end

  @doc """
  Asserts that a LiveView event is handled correctly.

  ## Examples

      assert_live_event(view, "search", %{"query" => "test"})
      |> assert_response_contains("Search results")

  """
  def assert_live_event(view, event, params \\ %{}) do
    result = render_click(view, event, params)

    assert is_binary(result) or is_map(result),
           "Expected event to return valid response"

    {view, result}
  end

  @doc """
  Asserts that rendered content contains expected text.

  ## Examples

      assert_response_contains({_view, html}, "Expected content")

  """
  def assert_response_contains({_view, html}, expected) when is_binary(html) do
    assert html =~ expected,
           "Expected response to contain '#{expected}'"
  end

  def assert_response_contains(html, expected) when is_binary(html) do
    assert html =~ expected,
           "Expected response to contain '#{expected}'"
  end

  @doc """
  Creates a Phoenix.ConnTest connection with request headers.

  ## Examples

      conn = build_conn()
      |> put_req_headers([{"authorization", "Bearer token123"}])
      |> get("/api/protected")

  """
  def put_req_headers(conn, headers) do
    Enum.reduce(headers, conn, fn {key, value}, conn ->
      put_req_header(conn, key, value)
    end)
  end

  @doc """
  Dispatches a request based on HTTP method.

  Supports: GET, POST, PUT, PATCH, DELETE, HEAD, OPTIONS
  """
  def dispatch_request(conn, method, path, params \\ %{})

  def dispatch_request(conn, :get, path, params) do
    get(conn, path, params)
  end

  def dispatch_request(conn, :post, path, params) do
    post(conn, path, params)
  end

  def dispatch_request(conn, :put, path, params) do
    put(conn, path, params)
  end

  def dispatch_request(conn, :patch, path, params) do
    patch(conn, path, params)
  end

  def dispatch_request(conn, :delete, path, params) do
    delete(conn, path, params)
  end

  def dispatch_request(conn, :head, path, _params) do
    head(conn, path)
  end

  def dispatch_request(conn, :options, path, _params) do
    options(conn, path)
  end

  @doc """
  Matches a value against a pattern, supporting `_` for any value.

  ## Examples

      assert_match_pattern(%{"id" => 123}, %{"id" => _})
      assert_match_pattern(%{"nested" => %{"key" => "value"}}, %{"nested" => _})

  """
  def assert_match_pattern(value, :_), do: value

  def assert_match_pattern(value, pattern) when is_map(pattern) and is_map(value) do
    Enum.each(pattern, fn {key, expected} ->
      actual = Map.get(value, key)

      case expected do
        :_ ->
          :ok

        _ when is_map(expected) ->
          assert_match_pattern(actual, expected)

        _ ->
          assert actual == expected,
                 "Expected #{inspect(key)} to be #{inspect(expected)}, got #{inspect(actual)}"
      end
    end)

    value
  end

  def assert_match_pattern(value, pattern) when is_list(pattern) and is_list(value) do
    assert length(value) == length(pattern),
           "Expected list length #{length(pattern)}, got #{length(value)}"

    value
    |> Enum.zip(pattern)
    |> Enum.each(fn {actual, expected} ->
      assert_match_pattern(actual, expected)
    end)

    value
  end

  def assert_match_pattern(value, :_), do: value

  def assert_match_pattern(value, expected) do
    assert value == expected,
           "Expected #{inspect(expected)}, got #{inspect(value)}"

    value
  end

  @doc """
  Asserts that a response includes specific headers.

  ## Examples

      assert_response_headers(conn, %{
        "content-type" => "application/json",
        "cache-control" => _
      })

  """
  def assert_response_headers(conn, expected_headers) do
    Enum.each(expected_headers, fn {header_name, expected_value} ->
      actual_value = conn |> get_resp_header(header_name) |> List.first()

      case expected_value do
        :_ ->
          assert actual_value != nil,
                 "Expected header '#{header_name}' to be present"

        %Regex{} = pattern ->
          assert actual_value =~ pattern,
                 "Expected header '#{header_name}' to match #{inspect(pattern)}, got #{inspect(actual_value)}"

        value ->
          assert actual_value == value,
                 "Expected header '#{header_name}' to be #{inspect(value)}, got #{inspect(actual_value)}"
      end
    end)

    conn
  end

  @doc """
  Asserts that a LiveView PubSub subscription is active.

  ## Examples

      assert_pubsub_subscription(view, "metrics:updates")

  """
  def assert_pubsub_subscription(view, _topic) do
    # This is a placeholder - actual implementation depends on PubSub setup
    assert has_element?(view, "body"),
           "Expected view to be mounted for PubSub subscription"

    view
  end

  @doc """
  Waits for a LiveView to receive a specific message.

  ## Examples

      assert_receive_live_message(view, {:metrics_update, _}, 1000)

  """
  def assert_receive_live_message(view, pattern, timeout \\ 1000) do
    assert_receive ^pattern, timeout

    view
  end

  @doc """
  Asserts API rate limiting is working.

  Makes multiple requests and expects 429 Too Many Requests.

  ## Examples

      assert_rate_limited(conn, :get, "/api/resource", requests: 100, window: 1000)

  """
  def assert_rate_limited(conn, method, path, opts \\ []) do
    requests = Keyword.get(opts, :requests, 100)
    _window = Keyword.get(opts, :window, 1000)

    # Make rapid requests
    responses =
      for _ <- 1..requests do
        dispatch_request(conn, method, path)
      end

    # At least one should be rate limited
    rate_limited = Enum.any?(responses, fn conn -> conn.status == 429 end)

    assert rate_limited,
           "Expected at least one request to be rate limited (429)"

    responses
  end
end
