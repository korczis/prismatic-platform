defmodule PrismaticApi.Versioning.VersionRouterTest do
  @moduledoc """
  Tests for multi-version API routing.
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

  describe "register_version/2" do
    test "registers a new version" do
      config = %{
        status: :active,
        release_date: ~D[2024-01-01],
        sunset_date: nil,
        handler: nil,
        transformers: []
      }

      assert :ok = VersionRouter.register_version("2", config)
      assert {:ok, registered} = VersionRouter.get_version("2")
      assert registered.status == :active
    end

    test "updates existing version" do
      VersionRouter.register_version("3", %{status: :preview})
      VersionRouter.update_version("3", %{status: :active})

      {:ok, updated} = VersionRouter.get_version("3")
      assert updated.status == :active
    end
  end

  describe "extract_version/1" do
    test "extracts version from URL path" do
      conn = conn(:get, "/api/v2/storage/list")

      version = VersionRouter.extract_version(conn)
      assert version == "2"
    end

    test "extracts version from Accept header" do
      conn =
        conn(:get, "/api/storage/list")
        |> put_req_header("accept", "application/vnd.prismatic.v3+json")

      version = VersionRouter.extract_version(conn)
      assert version == "3"
    end

    test "extracts version from query parameter" do
      conn = conn(:get, "/api/storage/list?api_version=4")

      version = VersionRouter.extract_version(conn)
      assert version == "4"
    end

    test "extracts version from custom header" do
      conn =
        conn(:get, "/api/storage/list")
        |> put_req_header("x-api-version", "5")

      version = VersionRouter.extract_version(conn)
      assert version == "5"
    end

    test "returns default version when no version specified" do
      conn = conn(:get, "/api/storage/list")

      version = VersionRouter.extract_version(conn)
      assert version == VersionRouter.default_version()
    end
  end

  describe "supported?/1" do
    test "returns true for active versions" do
      VersionRouter.register_version("supported", %{status: :active})

      assert VersionRouter.supported?("supported")
    end

    test "returns true for deprecated versions" do
      VersionRouter.register_version("deprecated", %{status: :deprecated})

      assert VersionRouter.supported?("deprecated")
    end

    test "returns true for preview versions" do
      VersionRouter.register_version("preview", %{status: :preview})

      assert VersionRouter.supported?("preview")
    end

    test "returns false for sunset versions" do
      VersionRouter.register_version("sunset", %{status: :sunset})

      refute VersionRouter.supported?("sunset")
    end

    test "returns false for unknown versions" do
      refute VersionRouter.supported?("unknown_version")
    end

    test "normalizes version input" do
      VersionRouter.register_version("6", %{status: :active})

      assert VersionRouter.supported?("v6")
      assert VersionRouter.supported?("6")
      assert VersionRouter.supported?(6)
    end
  end

  describe "deprecated?/1" do
    test "returns true for deprecated versions" do
      VersionRouter.register_version("dep", %{status: :deprecated})

      assert VersionRouter.deprecated?("dep")
    end

    test "returns false for active versions" do
      VersionRouter.register_version("active", %{status: :active})

      refute VersionRouter.deprecated?("active")
    end
  end

  describe "deprecation_warning/1" do
    test "returns warning message for deprecated versions" do
      VersionRouter.register_version("old", %{
        status: :deprecated,
        sunset_date: ~D[2025-01-01]
      })

      warning = VersionRouter.deprecation_warning("old")

      assert is_binary(warning)
      assert String.contains?(warning, "deprecated")
      assert String.contains?(warning, "2025-01-01")
    end

    test "returns nil for non-deprecated versions" do
      VersionRouter.register_version("current", %{status: :active})

      assert nil == VersionRouter.deprecation_warning("current")
    end
  end

  describe "list_versions/0" do
    test "lists all registered versions" do
      VersionRouter.register_version("list_test", %{status: :active})

      versions = VersionRouter.list_versions()

      assert is_list(versions)
      assert Enum.any?(versions, &(&1.version == "list_test"))
    end

    test "returns versions sorted by version string" do
      versions = VersionRouter.list_versions()

      version_strings = Enum.map(versions, & &1.version)
      assert version_strings == Enum.sort(version_strings)
    end
  end

  describe "default_version/0" do
    test "returns the latest active version" do
      default = VersionRouter.default_version()

      assert is_binary(default)
      {:ok, config} = VersionRouter.get_version(default)
      assert config.status == :active
    end
  end
end
