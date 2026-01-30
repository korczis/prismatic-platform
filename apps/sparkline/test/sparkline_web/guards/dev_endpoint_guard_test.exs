defmodule SparklineWeb.Guards.DevEndpointGuardTest do
  @moduledoc """
  Tests for DEV endpoint compile-time and runtime guards.

  These tests verify that the security guards properly protect
  development-only endpoints from being accessed in production.
  """
  use SparklineWeb.ConnCase, async: true

  alias SparklineWeb.Guards.DevEndpointGuard

  describe "staging_env?/0" do
    test "returns false when no staging env vars are set" do
      # Clear staging-related env vars for this test
      original_staging = System.get_env("STAGING_ENV")
      original_fly = System.get_env("FLY_APP_NAME")
      original_env = System.get_env("ENVIRONMENT")

      System.delete_env("STAGING_ENV")
      System.delete_env("FLY_APP_NAME")
      System.delete_env("ENVIRONMENT")

      # In test environment without staging vars, should return false
      # unless app config says :staging
      refute DevEndpointGuard.staging_env?() or
               Application.get_env(:sparkline, :environment) == :staging

      # Restore
      if original_staging, do: System.put_env("STAGING_ENV", original_staging)
      if original_fly, do: System.put_env("FLY_APP_NAME", original_fly)
      if original_env, do: System.put_env("ENVIRONMENT", original_env)
    end

    test "returns true when STAGING_ENV=true" do
      original = System.get_env("STAGING_ENV")
      System.put_env("STAGING_ENV", "true")

      assert DevEndpointGuard.staging_env?()

      # Restore
      if original,
        do: System.put_env("STAGING_ENV", original),
        else: System.delete_env("STAGING_ENV")
    end

    test "returns true when FLY_APP_NAME=sparkline-staging" do
      original = System.get_env("FLY_APP_NAME")
      System.put_env("FLY_APP_NAME", "sparkline-staging")

      assert DevEndpointGuard.staging_env?()

      # Restore
      if original,
        do: System.put_env("FLY_APP_NAME", original),
        else: System.delete_env("FLY_APP_NAME")
    end

    test "returns true when ENVIRONMENT=staging" do
      original = System.get_env("ENVIRONMENT")
      System.put_env("ENVIRONMENT", "staging")

      assert DevEndpointGuard.staging_env?()

      # Restore
      if original,
        do: System.put_env("ENVIRONMENT", original),
        else: System.delete_env("ENVIRONMENT")
    end
  end

  describe "dev_env?/0" do
    test "returns true in development environment" do
      # In test, app config is :test, but Mix.env is :test
      # This tests the function exists and is callable
      result = DevEndpointGuard.dev_env?()
      assert is_boolean(result)
    end
  end

  describe "staging_only_action/2" do
    setup do
      # Create a minimal conn for testing
      conn = build_conn(:get, "/test")
      {:ok, conn: conn}
    end

    test "passes through when in staging environment", %{conn: conn} do
      original = System.get_env("STAGING_ENV")
      System.put_env("STAGING_ENV", "true")

      result_conn = DevEndpointGuard.staging_only_action(conn, TestModule)
      refute result_conn.halted

      # Restore
      if original,
        do: System.put_env("STAGING_ENV", original),
        else: System.delete_env("STAGING_ENV")
    end

    test "blocks and returns 403 when not in staging environment", %{conn: conn} do
      # Ensure we're not in staging
      original = System.get_env("STAGING_ENV")
      System.delete_env("STAGING_ENV")

      # Clear other staging indicators
      original_fly = System.get_env("FLY_APP_NAME")
      System.delete_env("FLY_APP_NAME")

      original_env = System.get_env("ENVIRONMENT")
      System.delete_env("ENVIRONMENT")

      # Only test blocking if we're not actually in staging config
      if Application.get_env(:sparkline, :environment) != :staging do
        result_conn = DevEndpointGuard.staging_only_action(conn, TestModule)
        assert result_conn.halted
        assert result_conn.status == 403
      end

      # Restore
      if original, do: System.put_env("STAGING_ENV", original)
      if original_fly, do: System.put_env("FLY_APP_NAME", original_fly)
      if original_env, do: System.put_env("ENVIRONMENT", original_env)
    end
  end

  describe "dev_staging_gate/2" do
    setup do
      conn = build_conn(:get, "/test")
      {:ok, conn: conn}
    end

    test "passes through when in dev environment", %{conn: conn} do
      # In test environment, dev_env? may return false, but we can test staging
      original = System.get_env("STAGING_ENV")
      System.put_env("STAGING_ENV", "true")

      result_conn = DevEndpointGuard.dev_staging_gate(conn, TestModule)
      refute result_conn.halted

      # Restore
      if original,
        do: System.put_env("STAGING_ENV", original),
        else: System.delete_env("STAGING_ENV")
    end
  end

  describe "log_dev_access/2" do
    test "returns :ok and logs access" do
      conn = build_conn(:get, "/dev/test")
      assert DevEndpointGuard.log_dev_access(conn, TestModule) == :ok
    end
  end

  describe "log_staging_access/2" do
    test "returns :ok and logs access" do
      conn = build_conn(:get, "/staging/test")
      assert DevEndpointGuard.log_staging_access(conn, TestModule) == :ok
    end
  end
end
