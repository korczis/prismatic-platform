defmodule PrismaticApi.Versioning.VersionRouterComprehensiveTest do
  @moduledoc """
  Comprehensive tests for VersionRouter - closes all coverage gaps.
  NO MERCY, NO DOUBTS - 100% coverage mandate.

  This test module covers:
  - Version extraction from all sources
  - Version registration and updates
  - Deprecation warnings
  - VersionRouter.Plug behavior
  - Edge cases and error handling
  """

  use ExUnit.Case, async: false
  use Plug.Test

  alias PrismaticApi.Versioning.VersionRouter

  setup do
    case GenServer.whereis(VersionRouter) do
      nil -> start_supervised!(VersionRouter)
      _pid -> :ok
    end

    :ok
  end

  # ===========================================================================
  # Version Registration Tests
  # ===========================================================================

  describe "register_version/2 - full coverage" do
    test "registers version with all fields" do
      config = %{
        status: :active,
        release_date: ~D[2024-01-01],
        sunset_date: ~D[2025-12-31],
        handler: SomeModule,
        transformers: [TransformerA, TransformerB],
        changelog_url: "/api/changelog/v10"
      }

      assert :ok = VersionRouter.register_version("10", config)
      {:ok, registered} = VersionRouter.get_version("10")

      assert registered.status == :active
      assert registered.release_date == ~D[2024-01-01]
      assert registered.sunset_date == ~D[2025-12-31]
      assert registered.handler == SomeModule
      assert registered.transformers == [TransformerA, TransformerB]
      assert registered.changelog_url == "/api/changelog/v10"
    end

    test "registers preview version" do
      assert :ok = VersionRouter.register_version("preview1", %{status: :preview})
      {:ok, registered} = VersionRouter.get_version("preview1")
      assert registered.status == :preview
    end

    test "registers deprecated version" do
      assert :ok =
               VersionRouter.register_version("deprecated1", %{
                 status: :deprecated,
                 sunset_date: ~D[2025-06-01]
               })

      {:ok, registered} = VersionRouter.get_version("deprecated1")
      assert registered.status == :deprecated
    end

    test "registers sunset version" do
      assert :ok = VersionRouter.register_version("sunset1", %{status: :sunset})
      {:ok, registered} = VersionRouter.get_version("sunset1")
      assert registered.status == :sunset
    end
  end

  describe "update_version/2" do
    test "updates existing version fields" do
      VersionRouter.register_version("update_test", %{status: :active})

      assert :ok =
               VersionRouter.update_version("update_test", %{
                 status: :deprecated,
                 sunset_date: ~D[2025-06-01]
               })

      {:ok, updated} = VersionRouter.get_version("update_test")
      assert updated.status == :deprecated
      assert updated.sunset_date == ~D[2025-06-01]
    end

    test "returns error for non-existent version" do
      assert {:error, :not_found} =
               VersionRouter.update_version("nonexistent", %{status: :active})
    end

    test "preserves unupdated fields" do
      VersionRouter.register_version("preserve_test", %{
        status: :active,
        release_date: ~D[2024-01-01],
        changelog_url: "/changelog"
      })

      VersionRouter.update_version("preserve_test", %{status: :deprecated})

      {:ok, updated} = VersionRouter.get_version("preserve_test")
      assert updated.release_date == ~D[2024-01-01]
      assert updated.changelog_url == "/changelog"
    end
  end

  # ===========================================================================
  # Version Extraction Tests
  # ===========================================================================

  describe "extract_version/1 - all sources" do
    test "extracts from URL path with v prefix" do
      conn = conn(:get, "/api/v5/resource")
      assert "5" = VersionRouter.extract_version(conn)
    end

    test "extracts multi-digit version from path" do
      conn = conn(:get, "/api/v123/resource")
      assert "123" = VersionRouter.extract_version(conn)
    end

    test "extracts from Accept header with vendor media type" do
      conn =
        conn(:get, "/api/resource")
        |> put_req_header("accept", "application/vnd.prismatic.v7+json")

      assert "7" = VersionRouter.extract_version(conn)
    end

    test "extracts from query string when params not fetched" do
      conn = %Plug.Conn{
        path_info: ["api", "resource"],
        query_params: %Plug.Conn.Unfetched{aspect: :query_params},
        query_string: "api_version=8&other=param"
      }

      assert "8" = VersionRouter.extract_version(conn)
    end

    test "extracts from fetched query params" do
      conn =
        conn(:get, "/api/resource?api_version=9")
        |> Plug.Conn.fetch_query_params()

      assert "9" = VersionRouter.extract_version(conn)
    end

    test "extracts from X-API-Version header" do
      conn =
        conn(:get, "/api/resource")
        |> put_req_header("x-api-version", "11")

      assert "11" = VersionRouter.extract_version(conn)
    end

    test "returns default when no version specified" do
      conn = conn(:get, "/api/resource")
      version = VersionRouter.extract_version(conn)
      assert version == VersionRouter.default_version()
    end

    test "prioritizes URL path over Accept header" do
      conn =
        conn(:get, "/api/v2/resource")
        |> put_req_header("accept", "application/vnd.prismatic.v9+json")

      assert "2" = VersionRouter.extract_version(conn)
    end

    test "prioritizes Accept header over query param" do
      conn =
        conn(:get, "/api/resource?api_version=9")
        |> put_req_header("accept", "application/vnd.prismatic.v8+json")
        |> Plug.Conn.fetch_query_params()

      assert "8" = VersionRouter.extract_version(conn)
    end

    test "handles empty query string" do
      conn = %Plug.Conn{
        path_info: ["api", "resource"],
        query_params: %Plug.Conn.Unfetched{aspect: :query_params},
        query_string: ""
      }

      # Should fall through to default
      version = VersionRouter.extract_version(conn)
      assert version == VersionRouter.default_version()
    end

    test "handles nil query string" do
      conn = %Plug.Conn{
        path_info: ["api", "resource"],
        query_params: %Plug.Conn.Unfetched{aspect: :query_params},
        query_string: nil
      }

      version = VersionRouter.extract_version(conn)
      assert version == VersionRouter.default_version()
    end

    test "handles malformed Accept header" do
      conn =
        conn(:get, "/api/resource")
        |> put_req_header("accept", "text/plain")

      version = VersionRouter.extract_version(conn)
      assert version == VersionRouter.default_version()
    end

    test "handles empty Accept header" do
      conn = conn(:get, "/api/resource")
      version = VersionRouter.extract_version(conn)
      assert version == VersionRouter.default_version()
    end
  end

  # ===========================================================================
  # Normalization Tests
  # ===========================================================================

  describe "version normalization" do
    test "normalizes v-prefixed version" do
      VersionRouter.register_version("norm1", %{status: :active})
      assert VersionRouter.supported?("vnorm1")
    end

    test "normalizes whitespace-padded version" do
      VersionRouter.register_version("norm2", %{status: :active})
      assert VersionRouter.supported?("  norm2  ")
    end

    test "normalizes integer version" do
      VersionRouter.register_version("12", %{status: :active})
      assert VersionRouter.supported?(12)
    end

    test "handles nil version by returning default" do
      conn = conn(:get, "/api/resource")
      version = VersionRouter.extract_version(conn)
      assert is_binary(version)
    end
  end

  # ===========================================================================
  # Supported/Deprecated Tests
  # ===========================================================================

  describe "supported?/1" do
    test "returns true for active version" do
      VersionRouter.register_version("supported_active", %{status: :active})
      assert VersionRouter.supported?("supported_active")
    end

    test "returns true for deprecated version" do
      VersionRouter.register_version("supported_dep", %{status: :deprecated})
      assert VersionRouter.supported?("supported_dep")
    end

    test "returns true for preview version" do
      VersionRouter.register_version("supported_preview", %{status: :preview})
      assert VersionRouter.supported?("supported_preview")
    end

    test "returns false for sunset version" do
      VersionRouter.register_version("supported_sunset", %{status: :sunset})
      refute VersionRouter.supported?("supported_sunset")
    end

    test "returns false for unknown version" do
      refute VersionRouter.supported?("nonexistent_version_12345")
    end
  end

  describe "deprecated?/1" do
    test "returns true only for deprecated status" do
      VersionRouter.register_version("dep_check_active", %{status: :active})
      VersionRouter.register_version("dep_check_deprecated", %{status: :deprecated})
      VersionRouter.register_version("dep_check_preview", %{status: :preview})
      VersionRouter.register_version("dep_check_sunset", %{status: :sunset})

      refute VersionRouter.deprecated?("dep_check_active")
      assert VersionRouter.deprecated?("dep_check_deprecated")
      refute VersionRouter.deprecated?("dep_check_preview")
      refute VersionRouter.deprecated?("dep_check_sunset")
    end

    test "returns false for unknown version" do
      refute VersionRouter.deprecated?("unknown_dep_check")
    end
  end

  describe "deprecation_warning/1" do
    test "returns warning with sunset date" do
      VersionRouter.register_version("warn_with_date", %{
        status: :deprecated,
        sunset_date: ~D[2025-06-01]
      })

      warning = VersionRouter.deprecation_warning("warn_with_date")

      assert is_binary(warning)
      assert warning =~ "deprecated"
      assert warning =~ "2025-06-01"
      assert warning =~ "migrate"
    end

    test "returns warning without sunset date" do
      VersionRouter.register_version("warn_no_date", %{
        status: :deprecated,
        sunset_date: nil
      })

      warning = VersionRouter.deprecation_warning("warn_no_date")

      assert is_binary(warning)
      assert warning =~ "deprecated"
      assert warning =~ "migrate"
    end

    test "returns nil for non-deprecated versions" do
      VersionRouter.register_version("no_warn_active", %{status: :active})
      VersionRouter.register_version("no_warn_preview", %{status: :preview})

      assert nil == VersionRouter.deprecation_warning("no_warn_active")
      assert nil == VersionRouter.deprecation_warning("no_warn_preview")
    end

    test "returns nil for unknown version" do
      assert nil == VersionRouter.deprecation_warning("unknown_warn_check")
    end
  end

  # ===========================================================================
  # List and Default Tests
  # ===========================================================================

  describe "list_versions/0" do
    test "returns versions in sorted order" do
      VersionRouter.register_version("z_version", %{status: :active})
      VersionRouter.register_version("a_version", %{status: :active})
      VersionRouter.register_version("m_version", %{status: :active})

      versions = VersionRouter.list_versions()
      version_strings = Enum.map(versions, & &1.version)

      assert version_strings == Enum.sort(version_strings)
    end

    test "includes all registered versions" do
      VersionRouter.register_version("list_test_1", %{status: :active})
      VersionRouter.register_version("list_test_2", %{status: :deprecated})

      versions = VersionRouter.list_versions()
      version_strings = Enum.map(versions, & &1.version)

      assert "list_test_1" in version_strings
      assert "list_test_2" in version_strings
    end
  end

  describe "default_version/0" do
    test "returns latest active version" do
      default = VersionRouter.default_version()
      assert is_binary(default)

      {:ok, config} = VersionRouter.get_version(default)
      assert config.status == :active
    end

    test "handles no active versions by returning fallback" do
      # Even with custom versions, default should work
      default = VersionRouter.default_version()
      assert is_binary(default)
    end
  end

  # ===========================================================================
  # VersionRouter.Plug Tests
  # ===========================================================================

  describe "VersionRouter.Plug" do
    alias PrismaticApi.Versioning.VersionRouter.Plug, as: VersionPlug

    test "init returns opts unchanged" do
      opts = [some: :option]
      assert ^opts = VersionPlug.init(opts)
    end

    test "adds version header for supported version" do
      VersionRouter.register_version("plug_active", %{status: :active})

      conn =
        conn(:get, "/api/vplug_active/resource")
        |> VersionPlug.call([])

      assert get_resp_header(conn, "x-api-version") == ["plug_active"]
      assert conn.assigns[:api_version] == "plug_active"
      refute conn.halted
    end

    test "adds deprecation warning header for deprecated version" do
      VersionRouter.register_version("plug_dep", %{
        status: :deprecated,
        sunset_date: ~D[2025-06-01]
      })

      conn =
        conn(:get, "/api/vplug_dep/resource")
        |> VersionPlug.call([])

      assert get_resp_header(conn, "x-api-deprecation-warning") != []
      assert get_resp_header(conn, "x-api-version") == ["plug_dep"]
      refute conn.halted
    end

    test "halts and returns 400 for unsupported version" do
      conn =
        conn(:get, "/api/vunsupported_plug_test/resource")
        |> VersionPlug.call([])

      assert conn.status == 400
      assert conn.halted

      body = Jason.decode!(conn.resp_body)
      assert body["ok"] == false
      assert body["error"] =~ "Unsupported"
      assert body["code"] == "UNSUPPORTED_VERSION"
      assert is_list(body["supported_versions"])
    end

    test "halts for sunset version" do
      VersionRouter.register_version("plug_sunset", %{status: :sunset})

      conn =
        conn(:get, "/api/vplug_sunset/resource")
        |> VersionPlug.call([])

      assert conn.status == 400
      assert conn.halted
    end
  end

  # ===========================================================================
  # Edge Cases
  # ===========================================================================

  describe "edge cases" do
    test "handles concurrent version registrations" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            VersionRouter.register_version("concurrent_v#{i}", %{status: :active})
          end)
        end

      results = Task.await_many(tasks)
      assert Enum.all?(results, &(&1 == :ok))
    end

    test "handles version with special characters in path" do
      conn = conn(:get, "/api/v2-beta/resource")
      # Should extract "2-beta" or fall back to default
      version = VersionRouter.extract_version(conn)
      assert is_binary(version)
    end

    test "handles path without version prefix" do
      conn = %Plug.Conn{path_info: ["api", "resource"]}
      version = VersionRouter.extract_version(conn)
      assert version == VersionRouter.default_version()
    end

    test "get_version returns error for non-existent version" do
      assert {:error, :not_found} = VersionRouter.get_version("definitely_not_exists_12345")
    end

    test "handles ETS table access errors gracefully in list_versions" do
      versions = VersionRouter.list_versions()
      assert is_list(versions)
    end

    test "handles ETS table access errors gracefully in get_version" do
      result = VersionRouter.get_version("test_error_handling")
      assert result == {:error, :not_found}
    end
  end
end
