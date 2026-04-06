defmodule PrismaticHealth.IntelligenceIntegrationTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Tests for PrismaticHealth.IntelligenceIntegration.
  """

  alias PrismaticHealth.IntelligenceIntegration

  describe "intelligence_health/0" do
    test "returns ok tuple with health data map containing all subsystems" do
      {:ok, health} = IntelligenceIntegration.intelligence_health()

      assert is_map(health)
      assert Map.has_key?(health, :osint_tools)
      assert Map.has_key?(health, :agents)
      assert Map.has_key?(health, :workflows)
      assert Map.has_key?(health, :ai_systems)
      assert Map.has_key?(health, :data_pipelines)
    end
  end

  describe "check_osint_tools_health/0" do
    test "returns a map with status key" do
      result = IntelligenceIntegration.check_osint_tools_health()

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert result.status in [:healthy, :degraded, :unhealthy, :unavailable]
    end
  end

  describe "check_agents_health/0" do
    test "returns a map with status and details" do
      result = IntelligenceIntegration.check_agents_health()

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :details)
    end
  end

  describe "check_ai_systems_health/0" do
    test "returns a map with claude, ollama, and mcp subkeys" do
      result = IntelligenceIntegration.check_ai_systems_health()

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :claude)
      assert Map.has_key?(result, :ollama)
      assert Map.has_key?(result, :mcp)
    end
  end
end
