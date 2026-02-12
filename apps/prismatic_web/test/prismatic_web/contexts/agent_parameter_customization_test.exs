defmodule PrismaticWeb.Contexts.AgentParameterCustomizationTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.AgentExecutionContext

  @base_case_data %{
    subject: "TestCorp s.r.o.",
    subject_type: :organization,
    investigation_type: "due_diligence",
    priority: :normal,
    keywords: ["fintech"],
    findings: []
  }

  @base_agent %{
    agent_id: "financial-analyst",
    category: :financial,
    name: "Financial Analyst",
    execution_time: "30-60 minutes"
  }

  describe "build/3 with custom parameter overrides" do
    test "applies custom search_depth override" do
      context = AgentExecutionContext.build(@base_case_data, @base_agent,
        search_depth: :comprehensive
      )

      assert context.parameters.search_depth == :comprehensive
    end

    test "applies custom focus_areas override" do
      custom_areas = ["compliance", "fraud_detection", "revenue"]

      context = AgentExecutionContext.build(@base_case_data, @base_agent,
        focus_areas: custom_areas
      )

      assert context.parameters.focus_areas == custom_areas
    end

    test "applies custom min_confidence override" do
      context = AgentExecutionContext.build(@base_case_data, @base_agent,
        min_confidence: 0.9
      )

      assert context.constraints.min_confidence == 0.9
    end

    test "applies custom max_findings override" do
      context = AgentExecutionContext.build(@base_case_data, @base_agent,
        max_findings: 100
      )

      assert context.constraints.max_findings == 100
    end

    test "applies custom timeout_minutes override" do
      context = AgentExecutionContext.build(@base_case_data, @base_agent,
        timeout_minutes: 90
      )

      assert context.constraints.timeout_minutes == 90
    end

    test "applies multiple overrides simultaneously" do
      context = AgentExecutionContext.build(@base_case_data, @base_agent,
        search_depth: :quick,
        min_confidence: 0.5,
        max_findings: 10,
        timeout_minutes: 15,
        focus_areas: ["revenue"]
      )

      assert context.parameters.search_depth == :quick
      assert context.parameters.focus_areas == ["revenue"]
      assert context.constraints.min_confidence == 0.5
      assert context.constraints.max_findings == 10
      assert context.constraints.timeout_minutes == 15
    end

    test "preserves category-specific params when overriding base params" do
      context = AgentExecutionContext.build(@base_case_data, @base_agent,
        search_depth: :quick
      )

      # Financial category params should still be present
      assert context.parameters.include_public_filings == true
      assert context.parameters.financial_years == 3
      assert context.parameters.search_depth == :quick
    end

    test "uses defaults when no overrides provided" do
      context = AgentExecutionContext.build(@base_case_data, @base_agent)

      # Normal priority -> standard depth
      assert context.parameters.search_depth == :standard
      assert context.constraints.min_confidence == 0.7
      assert context.constraints.max_findings == 50
      assert context.constraints.timeout_minutes == 60
    end

    test "high priority case defaults to comprehensive depth" do
      high_priority = Map.put(@base_case_data, :priority, :high)
      context = AgentExecutionContext.build(high_priority, @base_agent)

      assert context.parameters.search_depth == :comprehensive
    end

    test "custom search_depth overrides priority-based default" do
      high_priority = Map.put(@base_case_data, :priority, :high)

      context = AgentExecutionContext.build(high_priority, @base_agent,
        search_depth: :quick
      )

      assert context.parameters.search_depth == :quick
    end
  end

  describe "build/3 with different agent categories" do
    test "osint agent with custom params" do
      osint_agent = %{agent_id: "osint-scout", category: :osint, execution_time: "15-30 minutes"}

      context = AgentExecutionContext.build(@base_case_data, osint_agent,
        search_depth: :comprehensive,
        focus_areas: ["dark_web", "social_media"]
      )

      assert context.parameters.search_depth == :comprehensive
      assert context.parameters.focus_areas == ["dark_web", "social_media"]
      # OSINT-specific params
      assert context.parameters.include_social_media == true
    end

    test "security agent with custom params" do
      security_agent = %{agent_id: "sec-scanner", category: :security, execution_time: "20-40 minutes"}

      context = AgentExecutionContext.build(@base_case_data, security_agent,
        timeout_minutes: 30,
        min_confidence: 0.8
      )

      assert context.constraints.timeout_minutes == 30
      assert context.constraints.min_confidence == 0.8
      # Security-specific params
      assert context.parameters.scan_type == :passive
    end
  end

  describe "validate/1 with custom params" do
    test "validates context with custom parameters" do
      context = AgentExecutionContext.build(@base_case_data, @base_agent,
        search_depth: :comprehensive,
        min_confidence: 0.95,
        max_findings: 200,
        timeout_minutes: 120
      )

      assert :ok = AgentExecutionContext.validate(context)
    end
  end

  describe "serialize/1 with custom params" do
    test "serializes context with custom parameters correctly" do
      context = AgentExecutionContext.build(@base_case_data, @base_agent,
        search_depth: :quick,
        focus_areas: ["compliance"]
      )

      serialized = AgentExecutionContext.serialize(context)

      assert serialized["parameters"]["search_depth"] == "quick"
      assert "compliance" in serialized["parameters"]["focus_areas"]
      assert is_binary(serialized["context_id"])
      assert serialized["agent_id"] == "financial-analyst"
    end
  end
end
