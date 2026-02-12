defmodule PrismaticTrinityNexus.AgentOrchestratorTest do
  use ExUnit.Case, async: false

  alias PrismaticTrinityNexus.AgentOrchestrator

  import PrismaticTrinityNexus.TestHelpers

  describe "deploy_investigation_team/1" do
    test "deploys team for comprehensive investigation" do
      investigation = build_investigation(type: :comprehensive, target: "deploy-test.com")

      {:ok, deployment} = AgentOrchestrator.deploy_investigation_team(investigation)
      assert is_map(deployment)

      AgentOrchestrator.stop_agents(investigation)
    end

    test "deploys team for domain investigation" do
      investigation = build_investigation(type: :domain, target: "domain-deploy.com")

      {:ok, deployment} = AgentOrchestrator.deploy_investigation_team(investigation)
      assert is_map(deployment)

      AgentOrchestrator.stop_agents(investigation)
    end
  end

  describe "deploy_agents/1" do
    test "deploys agents successfully" do
      investigation = build_investigation(type: :email, target: "agent-test@test.com")

      result = AgentOrchestrator.deploy_agents(investigation)
      assert result == :ok

      AgentOrchestrator.stop_agents(investigation)
    end
  end

  describe "stop_agents/1" do
    test "stops deployed agents" do
      investigation = build_investigation(target: "stop-agents.com")
      :ok = AgentOrchestrator.deploy_agents(investigation)

      result = AgentOrchestrator.stop_agents(investigation)
      assert result == :ok
    end
  end

  describe "get_deployment_status/0" do
    test "returns deployment status" do
      status = AgentOrchestrator.get_deployment_status()
      assert is_map(status)
    end
  end

  describe "execute_coordinated_task/3" do
    test "executes task for investigation" do
      investigation = build_investigation(target: "task-test.com")
      :ok = AgentOrchestrator.deploy_agents(investigation)

      {:ok, result} = AgentOrchestrator.execute_coordinated_task(
        investigation.id,
        "domain_analysis",
        %{depth: 1}
      )

      assert is_map(result)

      AgentOrchestrator.stop_agents(investigation)
    end
  end

  describe "get_agent_metrics/0" do
    test "returns agent metrics" do
      metrics = AgentOrchestrator.get_agent_metrics()
      assert is_map(metrics)
    end
  end
end
