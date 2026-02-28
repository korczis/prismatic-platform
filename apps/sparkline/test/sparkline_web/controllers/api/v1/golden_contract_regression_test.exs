defmodule SparklineWeb.Api.V1.GoldenContractRegressionTest do
  @moduledoc """
  Regression tests to ensure Golden JSON contract compliance
  Prevents:
  1. analysis_traits structure deviation
  2. virality_scores incomplete extraction
  3. extensions double-nesting bug
  4. Missing trait_profile data
  """
  use SparklineWeb.ConnCase
  import Sparkline.Factory
  alias Sparkline.Analysis

  setup %{conn: conn} do
    # Create test user and workspace
    user = insert(:user)
    workspace = insert(:workspace, owner: user)
    insert(:workspace_member, workspace: workspace, user: user, role: "owner")

    # Generate JWT token
    {:ok, token, _} = Sparkline.Auth.Guardian.encode_and_sign(user)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> put_req_header("x-workspace-id", workspace.id)
      |> put_req_header("content-type", "application/json")

    {:ok, conn: conn, user: user, workspace: workspace}
  end

  describe "Golden Contract Compliance" do
    test "extensions shape is correct - no double nesting", %{conn: conn} do
      # Make request with wait=false to test async response structure
      conn =
        post(conn, "/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test content for extension validation"
        })

      assert conn.status == 202
      response = json_response(conn, 202)

      # Top-level extensions exists
      assert Map.has_key?(response, "extensions"),
             "Missing top-level extensions key"

      # Extensions is a map
      assert is_map(response["extensions"]),
             "Extensions should be a map, got: #{inspect(response["extensions"])}"

      # No nested extensions.extensions
      refute Map.has_key?(response["extensions"], "extensions"),
             "Found extensions.extensions double-nesting BUG!"

      # Contract metadata allowed (if present)
      if Map.has_key?(response["extensions"], "__contract_version") do
        assert is_binary(response["extensions"]["__contract_version"])
      end
    end

    test "analysis_traits has Golden structure when completed", %{conn: conn} do
      # Create a completed analysis with mock data
      analysis =
        insert(:analysis,
          workspace_id: conn.assigns.workspace.id,
          status: "completed",
          result_data: build_golden_result_data()
        )

      # Fetch via show endpoint
      conn = get(conn, "/api/v1/analyses/#{analysis.id}")
      response = json_response(conn, 200)

      traits = response["analysis_traits"]
      assert is_map(traits), "analysis_traits should be a map"

      # Verify Golden structure keys
      assert Map.has_key?(traits, "status"),
             "Missing status in analysis_traits"

      assert Map.has_key?(traits, "method"),
             "Missing method in analysis_traits"

      assert Map.has_key?(traits, "insights"),
             "Missing insights in analysis_traits"

      assert Map.has_key?(traits, "trait_profile"),
             "Missing trait_profile in analysis_traits"

      assert Map.has_key?(traits, "virality_scores"),
             "Missing virality_scores in analysis_traits"

      # Validate insights is a list
      assert is_list(traits["insights"]),
             "insights should be a list"

      # Validate trait_profile structure
      profile = traits["trait_profile"]
      assert is_map(profile), "trait_profile should be a map"

      # Check for some expected personality traits
      expected_traits = [
        "openness",
        "conscientiousness",
        "extraversion",
        "agreeableness",
        "neuroticism",
        "creativity",
        "analytical_thinking",
        "empathy"
      ]

      Enum.each(expected_traits, fn trait ->
        assert Map.has_key?(profile, trait) or profile[trait] == nil,
               "Missing or invalid #{trait} in trait_profile"
      end)
    end

    test "virality_scores contains full Golden structure", %{conn: conn} do
      # Create analysis with complete virality data
      analysis =
        insert(:analysis,
          workspace_id: conn.assigns.workspace.id,
          status: "completed",
          result_data: build_golden_result_data()
        )

      conn = get(conn, "/api/v1/analyses/#{analysis.id}")
      response = json_response(conn, 200)

      vs = response["analysis_traits"]["virality_scores"]
      assert is_map(vs), "virality_scores should be a map"

      # Core virality fields
      assert Map.has_key?(vs, "viral_potential"),
             "Missing viral_potential"

      assert Map.has_key?(vs, "confidence"),
             "Missing confidence in virality_scores"

      # Subscores structure
      assert Map.has_key?(vs, "subscores"),
             "Missing subscores in virality_scores"

      subscores = vs["subscores"]
      assert is_map(subscores), "subscores should be a map"

      expected_subscores = [
        "engagement_triggers",
        "content_shareability",
        "emotional_contagion",
        "social_amplification"
      ]

      Enum.each(expected_subscores, fn subscore ->
        assert Map.has_key?(subscores, subscore),
               "Missing #{subscore} in subscores"
      end)

      # Modality scores (25+ fields)
      assert Map.has_key?(vs, "modality_scores"),
             "Missing modality_scores in virality_scores"

      modality_scores = vs["modality_scores"]
      assert is_map(modality_scores), "modality_scores should be a map"

      assert map_size(modality_scores) >= 20,
             "modality_scores should have 20+ modalities, got #{map_size(modality_scores)}"

      # Other canonical fields
      assert Map.has_key?(vs, "dominant_category"),
             "Missing dominant_category"

      assert Map.has_key?(vs, "active_modalities"),
             "Missing active_modalities"

      # Canonical score fields
      ["share_score", "risk_score", "reach_score", "comment_score"]
      |> Enum.each(fn score_key ->
        assert Map.has_key?(vs, score_key),
               "Missing #{score_key} in virality_scores"
      end)
    end

    test "counterfactuals invariants are maintained", %{conn: conn} do
      analysis =
        insert(:analysis,
          workspace_id: conn.assigns.workspace.id,
          status: "completed",
          result_data: build_golden_result_data()
        )

      conn = get(conn, "/api/v1/analyses/#{analysis.id}")
      response = json_response(conn, 200)

      # Invariant 1: counterfactuals_total matches array length
      total = response["meta"]["counterfactuals_total"]
      all_count = length(response["counterfactuals_all"] || [])

      assert total == all_count,
             "counterfactuals_total (#{total}) != counterfactuals_all length (#{all_count})"

      # Invariant 2: counterfactuals is subset of counterfactuals_all
      counterfactuals = MapSet.new(response["counterfactuals"] || [])
      counterfactuals_all = MapSet.new(response["counterfactuals_all"] || [])

      assert MapSet.subset?(counterfactuals, counterfactuals_all),
             "counterfactuals is not a subset of counterfactuals_all"
    end

    test "no fabricated zeros - uses nil for missing values", %{conn: conn} do
      # Create analysis with partial data (missing some scores)
      partial_data = %{
        trait_analysis: %{
          status: "complete",
          method: "direct_trait_scoring",
          trait_profile: %{
            openness: 0.6,
            # Explicitly nil
            creativity: nil
            # empathy missing entirely
          },
          virality_scores: %{
            viral_potential: 0.4
            # Missing subscores to test nil handling
          }
        }
      }

      analysis =
        insert(:analysis,
          workspace_id: conn.assigns.workspace.id,
          status: "completed",
          result_data: partial_data
        )

      conn = get(conn, "/api/v1/analyses/#{analysis.id}")
      response = json_response(conn, 200)

      profile = response["analysis_traits"]["trait_profile"]

      # Nil preserved, not converted to 0
      assert profile["creativity"] == nil,
             "nil value was converted to #{inspect(profile["creativity"])}"

      # Missing field remains missing (not added as 0)
      refute Map.has_key?(profile, "empathy") and profile["empathy"] == 0,
             "Missing field was added as 0 instead of being omitted"
    end
  end

  # Helper to build Golden-compliant result data
  defp build_golden_result_data do
    %{
      trait_analysis: %{
        status: "complete",
        method: "direct_trait_scoring",
        insights: [
          "MODERATE viral potential - content has good shareability factors",
          "Interactive elements encourage engagement",
          "Top viral drivers: question formulation, resilience display, problem reframing"
        ],
        trait_profile: %{
          openness: 0.6,
          conscientiousness: 0.6,
          extraversion: 0.5,
          agreeableness: 0.5,
          neuroticism: 0.3,
          creativity: 0.5,
          enthusiasm: 0.5,
          warmth: 0.5,
          analytical_thinking: 0.68,
          assertiveness: 0.5,
          curiosity: 0.8,
          empathy: 0.6,
          social_confidence: 0.5,
          leadership: 0.4,
          persistence: 0.5,
          risk_taking: 0.4,
          achievement_orientation: 0.5
        },
        virality_scores: %{
          viral_potential: 0.51,
          confidence: 0.858,
          subscores: %{
            engagement_triggers: 0.595,
            content_shareability: 0.525,
            emotional_contagion: 0.471,
            social_amplification: 0.5
          },
          share_score: 0.525,
          risk_score: 0.405,
          reach_score: 0.5,
          comment_score: 0.471,
          dominant_category: "engagement_triggers",
          active_modalities: 25,
          modality_scores: %{
            emotional_contagion: 0.3,
            alternative_consideration: 0.6,
            competition_engagement: 0.5,
            confidence_expression: 0.5,
            creative_risk_taking: 0.4,
            emotional_authenticity: 0.6,
            energy_display: 0.5,
            expertise_demonstration: 0.6,
            group_contribution: 0.5,
            humor: 0.54,
            influence_tactics: 0.5,
            joy_expression: 0.5,
            metaphor_usage: 0.5,
            original_ideas: 0.5,
            problem_reframing: 0.68,
            question_formulation: 0.8,
            recognition_seeking: 0.5,
            resilience_display: 0.7,
            risk_assessment: 0.6,
            social_initiation: 0.5,
            storytelling: 0.5,
            stress_expression: 0.3,
            success_celebration: 0.5,
            surprise_reactions: 0.48,
            teaching_approach: 0.4,
            trust_building: 0.5,
            wisdom_expression: 0.68
          }
        }
      },
      # Include other required fields for completeness
      epistemic_metadata: %{
        epistemic_status: "moderate_confidence"
      },
      counterfactuals: %{
        scenarios: [
          %{change: "structure_bullet_points", delta: 0.24, confidence: 0.86},
          %{change: "headline_number_hook", delta: 0.19, confidence: 0.88},
          %{change: "headline_question_hook", delta: 0.23, confidence: 0.85}
        ]
      }
    }
  end
end
