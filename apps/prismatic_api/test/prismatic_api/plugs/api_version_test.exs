defmodule PrismaticApi.Plugs.ApiVersionTest do
  @moduledoc """
  Tests for the ApiVersion plug which extracts and validates API version from request path.
  """

  use ExUnit.Case, async: true
  use Plug.Test

  alias PrismaticApi.Plugs.ApiVersion

  describe "init/1" do
    test "returns default options when none provided" do
      opts = ApiVersion.init([])

      assert opts.supported_versions == ["v1"]
      assert opts.default_version == "v1"
    end

    test "allows custom supported versions" do
      opts = ApiVersion.init(supported_versions: ["v1", "v2", "v3"])

      assert opts.supported_versions == ["v1", "v2", "v3"]
    end

    test "allows custom default version" do
      opts = ApiVersion.init(default_version: "v2")

      assert opts.default_version == "v2"
    end

    test "combines custom options" do
      opts = ApiVersion.init(supported_versions: ["v2", "v3"], default_version: "v2")

      assert opts.supported_versions == ["v2", "v3"]
      assert opts.default_version == "v2"
    end
  end

  describe "call/2 - version extraction" do
    test "extracts v1 from path" do
      conn =
        conn(:get, "/api/v1/some/endpoint")
        |> ApiVersion.call(ApiVersion.init([]))

      assert conn.assigns.api_version == "v1"
      refute conn.halted
    end

    test "extracts v2 from path when supported" do
      opts = ApiVersion.init(supported_versions: ["v1", "v2"])

      conn =
        conn(:get, "/api/v2/some/endpoint")
        |> ApiVersion.call(opts)

      assert conn.assigns.api_version == "v2"
      refute conn.halted
    end

    test "sets x-api-version response header" do
      conn =
        conn(:get, "/api/v1/endpoint")
        |> ApiVersion.call(ApiVersion.init([]))

      assert Plug.Conn.get_resp_header(conn, "x-api-version") == ["v1"]
    end
  end

  describe "call/2 - default version" do
    test "uses default version when path has no version prefix" do
      conn =
        conn(:get, "/some/other/path")
        |> ApiVersion.call(ApiVersion.init([]))

      assert conn.assigns.api_version == "v1"
      refute conn.halted
    end

    test "uses default version for non-versioned api paths" do
      conn =
        conn(:get, "/api/health")
        |> ApiVersion.call(ApiVersion.init([]))

      # "health" doesn't start with "v", so no version extracted
      assert conn.assigns.api_version == "v1"
    end

    test "uses custom default version" do
      opts = ApiVersion.init(supported_versions: ["v2"], default_version: "v2")

      conn =
        conn(:get, "/some/path")
        |> ApiVersion.call(opts)

      assert conn.assigns.api_version == "v2"
    end
  end

  describe "call/2 - unsupported versions" do
    test "rejects unsupported version with 400 status" do
      conn =
        conn(:get, "/api/v999/endpoint")
        |> ApiVersion.call(ApiVersion.init([]))

      assert conn.halted
      assert conn.status == 400
    end

    test "returns JSON error body for unsupported version" do
      conn =
        conn(:get, "/api/v2/endpoint")
        |> ApiVersion.call(ApiVersion.init([]))

      assert conn.halted
      body = Jason.decode!(conn.resp_body)

      assert body["ok"] == false
      assert body["error"] =~ "Unsupported API version"
      assert body["code"] == "UNSUPPORTED_API_VERSION"
      assert body["supported_versions"] == ["v1"]
    end

    test "lists all supported versions in error response" do
      opts = ApiVersion.init(supported_versions: ["v1", "v2", "v3"])

      conn =
        conn(:get, "/api/v99/endpoint")
        |> ApiVersion.call(opts)

      body = Jason.decode!(conn.resp_body)
      assert body["supported_versions"] == ["v1", "v2", "v3"]
    end

    test "sets application/json content type for error response" do
      conn =
        conn(:get, "/api/v5/endpoint")
        |> ApiVersion.call(ApiVersion.init([]))

      assert Plug.Conn.get_resp_header(conn, "content-type") == [
               "application/json; charset=utf-8"
             ]
    end
  end

  describe "call/2 - edge cases" do
    test "handles empty path" do
      conn =
        conn(:get, "/")
        |> ApiVersion.call(ApiVersion.init([]))

      assert conn.assigns.api_version == "v1"
      refute conn.halted
    end

    test "handles path with only api segment" do
      conn =
        conn(:get, "/api")
        |> ApiVersion.call(ApiVersion.init([]))

      # No version segment after "api"
      assert conn.assigns.api_version == "v1"
      refute conn.halted
    end

    test "is case-sensitive for version prefix" do
      conn =
        conn(:get, "/api/V1/endpoint")
        |> ApiVersion.call(ApiVersion.init([]))

      # "V1" doesn't start with lowercase "v", so no version extracted
      # This behavior means uppercase V will fail validation
      assert conn.assigns.api_version == "v1"
    end

    test "handles numeric-only path segment after api" do
      conn =
        conn(:get, "/api/123/endpoint")
        |> ApiVersion.call(ApiVersion.init([]))

      # "123" doesn't start with "v", so default version used
      assert conn.assigns.api_version == "v1"
    end
  end
end
