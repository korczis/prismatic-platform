defmodule SparklineWeb.Schemas.AnalysisApiTest do
  use ExUnit.Case, async: true

  alias SparklineWeb.Schemas.AnalysisApi

  describe "schema definitions" do
    test "PlatformIntelligence schema has required fields" do
      schema = AnalysisApi.PlatformIntelligence.schema()

      assert schema.title == "PlatformIntelligence"
      assert :platform in schema.required
      assert :optimal_platform in schema.required
      assert :decision_gates_available in schema.required
      assert :platform_gates_mode in schema.required

      # Verify platform_gates_mode enum
      assert schema.properties[:platform_gates_mode].enum == ["decision_gates", "legacy"]
    end

    test "DecisionGatesSummary schema has required fields" do
      schema = AnalysisApi.DecisionGatesSummary.schema()

      assert schema.title == "DecisionGatesSummary"
      assert :best_platform in schema.required
      assert :best_platform_probability in schema.required
      assert :viral_potential_detected in schema.required
    end

    test "AnalysisResult schema requires platform_intelligence" do
      schema = AnalysisApi.AnalysisResult.schema()

      assert schema.title == "AnalysisResult"
      assert :platform_intelligence in schema.required
      assert :confidence_score in schema.required

      # Verify platform_intelligence is the PlatformIntelligence schema
      platform_intel_prop = schema.properties[:platform_intelligence]
      assert platform_intel_prop == AnalysisApi.PlatformIntelligence
    end

    test "AnalysisCreateRequest schema supports all input types" do
      schema = AnalysisApi.AnalysisCreateRequest.schema()

      assert schema.title == "AnalysisCreateRequest"

      # Check properties exist
      assert Map.has_key?(schema.properties, :content)
      assert Map.has_key?(schema.properties, :image_url)
      assert Map.has_key?(schema.properties, :platform)
      assert Map.has_key?(schema.properties, :caption)
      assert Map.has_key?(schema.properties, :metadata)

      # Verify platform enum
      platform_prop = schema.properties[:platform]
      assert platform_prop.enum == ["x", "linkedin", "instagram", "tiktok", "facebook"]
    end

    test "AnalysisResponse schema has correct structure" do
      schema = AnalysisApi.AnalysisResponse.schema()

      assert schema.title == "AnalysisResponse"
      assert :data in schema.required

      # Verify data properties
      data_prop = schema.properties[:data]
      assert :id in data_prop.required
      assert :status in data_prop.required
      assert :input in data_prop.required
      assert :created_at in data_prop.required
    end

    test "AnalysisStatsResponse schema has required metrics" do
      schema = AnalysisApi.AnalysisStatsResponse.schema()

      assert schema.title == "AnalysisStatsResponse"
      assert :data in schema.required

      data_prop = schema.properties[:data]
      assert :total_analyses in data_prop.required
      assert :completed in data_prop.required
      assert :failed in data_prop.required
      assert :processing in data_prop.required
      assert :average_processing_time_ms in data_prop.required
    end
  end

  describe "schema validation" do
    test "PlatformIntelligence decision_gates structure" do
      schema = AnalysisApi.PlatformIntelligence.schema()
      decision_gates_prop = schema.properties[:decision_gates]

      assert decision_gates_prop.type == :object
      assert Map.has_key?(decision_gates_prop, :additionalProperties)

      # Verify gate properties structure
      gate_schema = decision_gates_prop.additionalProperties
      assert Map.has_key?(gate_schema.properties, :probability)
      assert Map.has_key?(gate_schema.properties, :score)
      assert Map.has_key?(gate_schema.properties, :gate_type)
      assert Map.has_key?(gate_schema.properties, :passed)
      assert Map.has_key?(gate_schema.properties, :reasons)
    end

    test "EpistemicSplit confidence_factors structure" do
      schema = AnalysisApi.EpistemicSplit.schema()
      confidence_factors_prop = schema.properties[:confidence_factors]

      assert confidence_factors_prop.type == :object
      assert Map.has_key?(confidence_factors_prop.properties, :content)
      assert Map.has_key?(confidence_factors_prop.properties, :model)
    end

    test "VisionAnalysis perception structure" do
      schema = AnalysisApi.VisionAnalysis.schema()
      perception_prop = schema.properties[:perception]

      assert perception_prop.type == :object
      assert Map.has_key?(perception_prop.properties, :visible_text)
      assert Map.has_key?(perception_prop.properties, :visual_elements)
      assert Map.has_key?(perception_prop.properties, :persuasion_cues)
      assert Map.has_key?(perception_prop.properties, :image_type)
      assert Map.has_key?(perception_prop.properties, :confidence)
    end
  end
end
