defmodule AppIdeTest do
  use ExUnit.Case, async: true

  describe "config/0" do
    test "returns configuration map with expected keys" do
      config = AppIde.config()

      assert is_map(config)
      assert Map.has_key?(config, :max_sessions)
      assert Map.has_key?(config, :session_timeout_ms)
      assert Map.has_key?(config, :workspace_allowlist)
      assert Map.has_key?(config, :max_job_duration_ms)
      assert Map.has_key?(config, :audit_enabled)
    end

    test "returns configured values" do
      config = AppIde.config()

      assert config.max_sessions == 10
      assert is_integer(config.session_timeout_ms)
      assert is_integer(config.max_job_duration_ms)
      assert is_boolean(config.audit_enabled)
    end
  end

  describe "workspace_allowed?/1" do
    test "returns false when allowlist is empty" do
      refute AppIde.workspace_allowed?("/some/random/path")
    end

    test "returns false for paths not in allowlist" do
      Application.put_env(:app_ide, :workspace_allowlist, ["/allowed/path"])

      refute AppIde.workspace_allowed?("/not/allowed/path")

      Application.delete_env(:app_ide, :workspace_allowlist)
    end

    test "returns true for paths within allowlist" do
      Application.put_env(:app_ide, :workspace_allowlist, ["/allowed/path"])

      assert AppIde.workspace_allowed?("/allowed/path")
      assert AppIde.workspace_allowed?("/allowed/path/subdir")

      Application.delete_env(:app_ide, :workspace_allowlist)
    end

    test "normalizes paths before comparison" do
      Application.put_env(:app_ide, :workspace_allowlist, ["/allowed/path"])

      assert AppIde.workspace_allowed?("/allowed/path/./subdir")

      Application.delete_env(:app_ide, :workspace_allowlist)
    end
  end
end
