defmodule Prismatic.DocsPortalTest do
  @moduledoc """
  Tests for the ExDoc developer documentation portal runtime configuration
  guard.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias Prismatic.DocsPortal

  setup do
    # Store original config and restore after test
    original = Application.get_env(:prismatic, :docs_portal)
    on_exit(fn -> Application.put_env(:prismatic, :docs_portal, original) end)
    :ok
  end

  describe "enabled?/0" do
    test "returns false by default" do
      Application.delete_env(:prismatic, :docs_portal)
      refute DocsPortal.enabled?()
    end

    test "returns true when enabled with map config" do
      Application.put_env(:prismatic, :docs_portal, %{enabled: true})
      assert DocsPortal.enabled?()
    end

    test "returns true when enabled with keyword config" do
      Application.put_env(:prismatic, :docs_portal, enabled: true)
      assert DocsPortal.enabled?()
    end

    test "returns false for empty config" do
      Application.put_env(:prismatic, :docs_portal, %{})
      refute DocsPortal.enabled?()
    end
  end

  describe "require_auth?/0" do
    test "returns true by default (secure by default)" do
      Application.delete_env(:prismatic, :docs_portal)
      assert DocsPortal.require_auth?()
    end

    test "returns false when explicitly disabled" do
      Application.put_env(:prismatic, :docs_portal, %{require_auth: false})
      refute DocsPortal.require_auth?()
    end

    test "returns true when explicitly enabled via keyword config" do
      Application.put_env(:prismatic, :docs_portal, require_auth: true)
      assert DocsPortal.require_auth?()
    end
  end

  describe "web_path/0" do
    test "returns the default /docs when unconfigured" do
      Application.delete_env(:prismatic, :docs_portal)
      assert DocsPortal.web_path() == "/docs"
    end

    test "returns a custom configured path" do
      Application.put_env(:prismatic, :docs_portal, %{path: "/developer-docs"})
      assert DocsPortal.web_path() == "/developer-docs"
    end

    test "accepts a nested custom path" do
      Application.put_env(:prismatic, :docs_portal, %{path: "/internal/docs"})
      assert DocsPortal.web_path() == "/internal/docs"
    end

    test "falls back to default and logs when path does not start with /" do
      Application.put_env(:prismatic, :docs_portal, %{path: "docs"})

      log =
        capture_log(fn ->
          assert DocsPortal.web_path() == "/docs"
        end)

      assert log =~ "invalid :docs_portal path"
    end

    test "falls back to default and logs when root / is configured" do
      Application.put_env(:prismatic, :docs_portal, %{path: "/"})

      log =
        capture_log(fn ->
          assert DocsPortal.web_path() == "/docs"
        end)

      assert log =~ "root path / is forbidden"
    end

    test "falls back to default and logs on trailing slash" do
      Application.put_env(:prismatic, :docs_portal, %{path: "/docs/"})

      log =
        capture_log(fn ->
          assert DocsPortal.web_path() == "/docs"
        end)

      assert log =~ "trailing"
    end

    test "falls back to default and logs on path traversal" do
      Application.put_env(:prismatic, :docs_portal, %{path: "/docs/../etc"})

      log =
        capture_log(fn ->
          assert DocsPortal.web_path() == "/docs"
        end)

      assert log =~ "traversal"
    end

    test "falls back to default and logs on query string characters" do
      Application.put_env(:prismatic, :docs_portal, %{path: "/docs?x=1"})

      log =
        capture_log(fn ->
          assert DocsPortal.web_path() == "/docs"
        end)

      assert log =~ "query string"
    end

    test "falls back to default and logs on reserved-prefix collision" do
      Application.put_env(:prismatic, :docs_portal, %{path: "/api"})

      log =
        capture_log(fn ->
          assert DocsPortal.web_path() == "/docs"
        end)

      assert log =~ "reserved"
    end

    test "falls back to default and logs when path is not a string" do
      Application.put_env(:prismatic, :docs_portal, %{path: 123})

      log =
        capture_log(fn ->
          assert DocsPortal.web_path() == "/docs"
        end)

      assert log =~ "must be a string"
    end
  end

  describe "config/0" do
    test "returns default config when unconfigured" do
      Application.delete_env(:prismatic, :docs_portal)

      assert DocsPortal.config() == %{
               enabled: false,
               require_auth: true,
               path: "/docs"
             }
    end

    test "merges partial config with defaults" do
      Application.put_env(:prismatic, :docs_portal, %{enabled: true})

      config = DocsPortal.config()
      assert config.enabled == true
      assert config.require_auth == true
      assert config.path == "/docs"
    end

    test "converts keyword list to map" do
      Application.put_env(:prismatic, :docs_portal, enabled: true, path: "/api-docs")
      config = DocsPortal.config()
      assert config.enabled == true
      assert config.path == "/api-docs"
    end
  end
end
