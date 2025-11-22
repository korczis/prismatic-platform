defmodule PrismaticToolingTest do
  use ExUnit.Case, async: false

  @moduletag :integration

  describe "health/0" do
    test "returns ok tuple with health result" do
      assert {:ok, health} = PrismaticTooling.health()
      assert is_map(health)
    end

    test "includes overall_status in result" do
      {:ok, health} = PrismaticTooling.health()
      assert health.overall_status in [:healthy, :degraded, :unhealthy, :critical]
    end

    test "includes quality_score in result" do
      {:ok, health} = PrismaticTooling.health()
      assert is_integer(health.quality_score)
      assert health.quality_score >= 0
      assert health.quality_score <= 100
    end

    test "includes required health fields" do
      {:ok, health} = PrismaticTooling.health()

      assert Map.has_key?(health, :overall_status)
      assert Map.has_key?(health, :quality_score)
      assert Map.has_key?(health, :quality_verdict)
      assert Map.has_key?(health, :mcp_status)
      assert Map.has_key?(health, :mcp_servers_healthy)
      assert Map.has_key?(health, :context_health)
      assert Map.has_key?(health, :active_sessions)
      assert Map.has_key?(health, :timestamp)
      assert Map.has_key?(health, :details)
    end
  end

  describe "verdict/0" do
    test "returns :ok or :error" do
      verdict = PrismaticTooling.verdict()
      assert verdict in [:ok, :error]
    end
  end

  describe "status/0" do
    test "returns status map with required fields" do
      status = PrismaticTooling.status()

      assert is_map(status)
      assert Map.has_key?(status, :platform)
      assert Map.has_key?(status, :quality)
      assert Map.has_key?(status, :mcp)
      assert Map.has_key?(status, :context)
      assert Map.has_key?(status, :timestamp)
    end
  end
end
