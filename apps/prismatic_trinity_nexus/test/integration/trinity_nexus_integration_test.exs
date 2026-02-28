defmodule PrismaticTrinityNexus.IntegrationTest do
  use ExUnit.Case, async: false

  alias PrismaticTrinityNexus.{Investigation, OSINTEngine, AIPipeline, AgentOrchestrator}

  import PrismaticTrinityNexus.TestHelpers

  @moduletag :integration

  describe "end-to-end investigation workflow" do
    test "create investigation and start all subsystems" do
      # Step 1: Create investigation
      {:ok, investigation} = Investigation.create("integration-test.com", type: :domain)
      assert investigation.status == :initializing

      # Step 2: Start OSINT aggregation
      :ok = OSINTEngine.start_aggregation(investigation)

      # Step 3: Start AI analysis
      :ok = AIPipeline.start_analysis(investigation)

      # Step 4: Deploy agents
      :ok = AgentOrchestrator.deploy_agents(investigation)

      # Step 5: Check statuses
      osint_status = OSINTEngine.get_source_status(investigation.id)
      assert is_list(osint_status)

      ai_status = AIPipeline.get_analysis_status(investigation.id)
      assert is_list(ai_status)

      deployment = AgentOrchestrator.get_deployment_status()
      assert is_map(deployment)

      # Step 6: Clean up
      OSINTEngine.stop_aggregation(investigation)
      AIPipeline.stop_analysis(investigation)
      AgentOrchestrator.stop_agents(investigation)
    end
  end

  describe "OSINT to AI pipeline" do
    test "OSINT data feeds into AI analysis" do
      investigation = build_investigation(target: "pipeline.com")

      :ok = OSINTEngine.start_aggregation(investigation)
      :ok = AIPipeline.start_analysis(investigation)

      # Feed OSINT data to AI
      :ok = AIPipeline.process_osint_data(
        investigation.id,
        "whois",
        %{domain: "pipeline.com", registrar: "Test"}
      )

      # Allow async processing
      Process.sleep(50)

      # Check AI has data
      status = AIPipeline.get_analysis_status(investigation.id)
      assert is_list(status)

      # Clean up
      OSINTEngine.stop_aggregation(investigation)
      AIPipeline.stop_analysis(investigation)
    end
  end
end
