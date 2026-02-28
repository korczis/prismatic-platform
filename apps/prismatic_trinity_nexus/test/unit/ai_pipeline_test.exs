defmodule PrismaticTrinityNexus.AIPipelineTest do
  use ExUnit.Case, async: false

  alias PrismaticTrinityNexus.{AIPipeline, Investigation}

  import PrismaticTrinityNexus.TestHelpers

  describe "start_analysis/1" do
    test "starts analysis for valid investigation" do
      investigation = build_investigation(target: "ai-test.com", type: :domain)

      result = AIPipeline.start_analysis(investigation)
      assert result == :ok

      AIPipeline.stop_analysis(investigation)
    end

    test "starts analysis for comprehensive investigation" do
      investigation = build_investigation(
        target: "comprehensive.com",
        type: :comprehensive,
        ai_models: [:claude_sonnet, :gpt4, :ollama_mistral]
      )

      result = AIPipeline.start_analysis(investigation)
      assert result == :ok

      AIPipeline.stop_analysis(investigation)
    end
  end

  describe "stop_analysis/1" do
    test "stops analysis for investigation" do
      investigation = build_investigation(target: "stop-ai.com")
      :ok = AIPipeline.start_analysis(investigation)

      result = AIPipeline.stop_analysis(investigation)
      assert result == :ok
    end
  end

  describe "get_analysis_status/1" do
    test "returns analysis status for active investigation" do
      investigation = build_investigation(target: "status-ai.com")
      :ok = AIPipeline.start_analysis(investigation)

      status = AIPipeline.get_analysis_status(investigation.id)
      assert is_list(status)

      AIPipeline.stop_analysis(investigation)
    end

    test "returns empty for unknown investigation" do
      status = AIPipeline.get_analysis_status("unknown-ai-id")
      assert is_list(status)
      assert status == []
    end
  end

  describe "process_osint_data/3" do
    test "processes OSINT data for investigation" do
      investigation = build_investigation(target: "process-ai.com")
      :ok = AIPipeline.start_analysis(investigation)

      result = AIPipeline.process_osint_data(
        investigation.id,
        "whois",
        %{domain: "process-ai.com", registrar: "Test Registrar"}
      )

      assert result == :ok

      AIPipeline.stop_analysis(investigation)
    end
  end

  describe "subscribe_insights/1" do
    test "subscribes to AI insights" do
      result = AIPipeline.subscribe_insights("sub-ai-test-id")
      assert result == :ok
    end
  end
end
