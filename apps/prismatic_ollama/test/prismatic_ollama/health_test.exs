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
  end
end
