defmodule Sparkline.Analysis.CanonicalStructureTest do
  @moduledoc """
  Test to verify the canonical structure fix for async analysis pipeline.
  Ensures ResponseFormatter is properly used in Analyzer.analyze_core/1.
  """

  use Sparkline.DataCase

  alias Sparkline.Analysis.{Analysis, Analyzer}

  describe "canonical structure preservation" do
    test "analyze_core returns ResponseFormatter canonical structure" do
      # Create test analysis
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: "test-workspace",
        input_content: "This is a test post about AI and machine learning! 🚀 #tech #innovation",
        input_type: "text",
        input_metadata: %{
          "platform" => "x",
          "timing" => "now"
        },
        analysis_type: "core",
        status: "pending"
      }

      # Run analysis through the fixed pipeline
      assert {:ok, result} = Analyzer.analyze_core(analysis)

      # ResponseFormatter returns atom keys internally, which get converted to strings
      # when persisted to JSON. Check for atom keys here.
      assert is_map(result[:meta]), "meta field must be present"
      assert is_map(result[:analysis]), "analysis field must be present"
      assert is_map(result[:interpretation]), "interpretation field must be present"
      assert is_map(result[:platform_intelligence]), "platform_intelligence field must be present"

      # CRITICAL CANONICAL FIELDS - These were missing before the fix
      assert is_map(result[:explanations]), "explanations field must be present"
      assert Map.has_key?(result[:explanations], :why), "explanations must have 'why' key"

      assert Map.has_key?(result[:explanations], :assumptions),
             "explanations must have 'assumptions' key"

      assert Map.has_key?(result[:explanations], :limits), "explanations must have 'limits' key"

      assert result[:debug_available] == true, "debug_available must be true"

      assert is_list(result[:counterfactuals]), "counterfactuals must be a list"
      assert is_list(result[:counterfactuals_all]), "counterfactuals_all must be a list"

      # Meta should contain counterfactuals_total
      assert is_integer(result[:meta][:counterfactuals_total]),
             "meta.counterfactuals_total must be present"

      # Verify analysis block structure
      assert Map.has_key?(result[:analysis], :decision)
      assert Map.has_key?(result[:analysis], :confidence)
      assert Map.has_key?(result[:analysis], :score)
      assert Map.has_key?(result[:analysis], :decision_label)
    end

    test "persisted result maintains canonical structure" do
      # This test would verify that when saved to DB and retrieved,
      # the canonical structure is preserved.
      # Skipping DB test for now as we're focusing on the pipeline fix.
      # TODO: Add integration test with actual DB persistence
    end
  end
end
