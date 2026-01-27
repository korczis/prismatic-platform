defmodule SparklineWeb.Plugs.ReleaseHeadersTest do
  use ExUnit.Case, async: true
  import Plug.Test
  import Plug.Conn

  alias SparklineWeb.Plugs.ReleaseHeaders

  describe "ReleaseHeaders plug" do
    test "adds X-Release-SHA header to response" do
      conn =
        conn(:get, "/")
        |> ReleaseHeaders.call([])

      assert Enum.any?(conn.resp_headers, fn {name, _value} -> name == "x-release-sha" end)
    end

    test "header value is not empty" do
      conn =
        conn(:get, "/")
        |> ReleaseHeaders.call([])

      [header_value] = get_resp_header(conn, "x-release-sha")
      assert header_value != nil
      assert header_value != ""
    end

    test "get_release_sha returns fallback when no RELEASE_SHA env" do
      # Ensure RELEASE_SHA is not set
      System.delete_env("RELEASE_SHA")

      sha = ReleaseHeaders.get_release_sha()
      assert is_binary(sha)
      assert sha != ""
      # Should be application version or "unknown"
      assert sha in ["unknown"] or String.match?(sha, ~r/^\d+\.\d+\.\d+/)
    end

    test "get_release_sha returns env value when RELEASE_SHA is set" do
      test_sha = "abc123def456"
      System.put_env("RELEASE_SHA", test_sha)

      try do
        sha = ReleaseHeaders.get_release_sha()
        assert sha == test_sha
      after
        System.delete_env("RELEASE_SHA")
      end
    end
  end
end
