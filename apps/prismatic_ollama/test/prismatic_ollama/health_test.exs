defmodule PrismaticOllama.HealthTest do
  use ExUnit.Case, async: true

  alias PrismaticOllama.Health

  doctest PrismaticOllama.Health

  # ── check/0 ──────────────────────────────────────────────────────────

  describe "check/0" do
    test "returns {:ok, health} with :healthy status" do
      {:ok, health} = Health.check()
      assert health.status == :healthy
    end

    test "returns version as binary" do
      {:ok, health} = Health.check()
      assert is_binary(health.version)
      assert health.version == "0.5.4"
    end

    test "returns models_count as integer" do
      {:ok, health} = Health.check()
      assert is_integer(health.models_count)
      assert health.models_count == 2
    end

    test "returns base_url as binary" do
      {:ok, health} = Health.check()
      assert is_binary(health.base_url)
    end

    test "base_url matches configured value" do
      {:ok, health} = Health.check()
      assert health.base_url == "http://localhost:0"
    end

    test "returns all expected keys" do
      {:ok, health} = Health.check()
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :version)
      assert Map.has_key?(health, :models_count)
      assert Map.has_key?(health, :base_url)
    end
  end

  # ── check/0 unhealthy paths ──────────────────────────────────────────

  describe "check/0 - unhealthy paths" do
    test "returns unhealthy status when version endpoint fails" do
      Process.put(:mock_get_mode, :error)

      {:ok, health} = Health.check()
      assert health.status == :unhealthy
      assert is_binary(health.error)
      assert health.version == nil
      assert health.models_count == 0
      assert is_binary(health.base_url)
    after
      Process.delete(:mock_get_mode)
    end

    test "returns 'unknown' version for unexpected version format" do
      Process.put(:mock_get_mode, :version_unexpected)

      {:ok, version} = Health.version()
      assert version == "unknown"
    after
      Process.delete(:mock_get_mode)
    end

    test "returns 0 models for unexpected tags format (no models key)" do
      Process.put(:mock_get_mode, :tags_unexpected)

      {:ok, health} = Health.check()
      # get_version succeeds, get_models_count returns {:ok, 0}
      assert health.status == :healthy
      assert health.models_count == 0
    after
      Process.delete(:mock_get_mode)
    end

    test "returns unhealthy when only models endpoint fails (version ok)" do
      Process.put(:mock_get_mode, :tags_error)

      {:ok, health} = Health.check()
      # get_version succeeds, get_models_count fails -> else branch
      assert health.status == :unhealthy
      assert is_binary(health.error)
      assert health.version == nil
      assert health.models_count == 0
    after
      Process.delete(:mock_get_mode)
    end
  end

  # ── version/0 ────────────────────────────────────────────────────────

  describe "version/0" do
    test "returns {:ok, version} as binary" do
      {:ok, version} = Health.version()
      assert is_binary(version)
    end

    test "returns correct version from mock" do
      {:ok, version} = Health.version()
      assert version == "0.5.4"
    end

    test "returns {:error, reason} when HTTP client returns error" do
      Process.put(:mock_get_mode, :error)

      {:error, reason} = Health.version()
      assert reason == "mock_error"
    after
      Process.delete(:mock_get_mode)
    end
  end
end
