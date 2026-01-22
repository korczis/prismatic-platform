defmodule Sparkline.Analysis.DecisionLayerV2Test do
  use SparklineWeb.ConnCase, async: true

  alias Sparkline.Analysis.DecisionLayerV2

  describe "enabled?/1" do
    test "returns true when request header is set to v2", %{conn: conn} do
      conn = put_req_header(conn, "x-decision-layer", "v2")
      assert DecisionLayerV2.enabled?(conn)
    end

    test "returns false when request header is set to different value", %{conn: conn} do
      conn = put_req_header(conn, "x-decision-layer", "v1")
      refute DecisionLayerV2.enabled?(conn)
    end

    test "returns false when request header is not set", %{conn: conn} do
      refute DecisionLayerV2.enabled?(conn)
    end

    test "returns true when environment variable is set" do
      # Set the environment variable
      System.put_env("DECISION_LAYER_V2", "1")
      conn = build_conn()

      assert DecisionLayerV2.enabled?(conn)

      # Clean up
      System.delete_env("DECISION_LAYER_V2")
    end

    test "returns false when environment variable is set to different value" do
      System.put_env("DECISION_LAYER_V2", "0")
      conn = build_conn()

      refute DecisionLayerV2.enabled?(conn)

      # Clean up
      System.delete_env("DECISION_LAYER_V2")
    end

    test "header takes precedence over environment variable", %{conn: conn} do
      # Set env to disabled
      System.put_env("DECISION_LAYER_V2", "0")

      # But header enables it
      conn = put_req_header(conn, "x-decision-layer", "v2")

      assert DecisionLayerV2.enabled?(conn)

      # Clean up
      System.delete_env("DECISION_LAYER_V2")
    end
  end

  describe "interpret/1" do
    test "returns correct structure with all required fields" do
      analysis = sample_completed_analysis()
      result = DecisionLayerV2.interpret(analysis)

      assert result["version"] == "v2"
      assert is_map(result["interpretation"])

      interpretation = result["interpretation"]
      assert is_binary(interpretation["what_this_score_means"])
      assert is_list(interpretation["what_is_limiting_performance"])
      assert is_list(interpretation["what_you_can_realistically_improve"])
      assert is_map(interpretation["recommended_next_action"])

      assert interpretation["recommended_next_action"]["action"] in [
               "publish_as_is",
               "revise_specific_aspect",
               "run_controlled_test"
             ]

      assert is_binary(interpretation["recommended_next_action"]["reason"])
      assert is_binary(interpretation["confidence_and_limits"])
    end

    test "handles high viral potential case" do
      analysis =
        sample_completed_analysis()
        |> put_in(["analysis_traits", "virality_scores", "viral_potential"], 0.75)
        |> put_in(["analysis", "confidence"], 0.8)

      result = DecisionLayerV2.interpret(analysis)
      interpretation = result["interpretation"]

      assert interpretation["what_this_score_means"] =~ "high viral potential"
      assert interpretation["what_this_score_means"] =~ "75%"
      assert interpretation["what_this_score_means"] =~ "high confidence"
      assert interpretation["recommended_next_action"]["action"] == "publish_as_is"
    end

    test "handles low viral potential case" do
      analysis =
        sample_completed_analysis()
        |> put_in(["analysis_traits", "virality_scores", "viral_potential"], 0.25)
        |> put_in(["analysis_traits", "virality_scores", "subscores", "emotional_contagion"], 0.2)

      result = DecisionLayerV2.interpret(analysis)
      interpretation = result["interpretation"]

      assert interpretation["what_this_score_means"] =~ "limited viral indicators"

      assert Enum.any?(
               interpretation["what_is_limiting_performance"],
               &(&1 =~ "emotional contagion")
             )

      assert interpretation["recommended_next_action"]["action"] == "revise_specific_aspect"
    end

    test "handles moderate viral potential with test recommendation" do
      analysis =
        sample_completed_analysis()
        |> put_in(["analysis_traits", "virality_scores", "viral_potential"], 0.5)

      result = DecisionLayerV2.interpret(analysis)
      interpretation = result["interpretation"]

      assert interpretation["what_this_score_means"] =~ "typical engagement baseline"
      assert interpretation["recommended_next_action"]["action"] == "run_controlled_test"
    end

    test "identifies platform mismatch" do
      analysis =
        sample_completed_analysis()
        |> put_in(["platform_intelligence", "platform"], "x")
        |> put_in(["platform_intelligence", "optimal_platform"], "instagram")
        |> put_in(["platform_intelligence", "platform_scores"], %{"x" => 0.3, "instagram" => 0.7})

      result = DecisionLayerV2.interpret(analysis)
      interpretation = result["interpretation"]

      assert Enum.any?(
               interpretation["what_is_limiting_performance"],
               &(&1 =~ "better suited for instagram")
             )
    end

    test "provides specific improvements based on weak subscores" do
      analysis =
        sample_completed_analysis()
        |> put_in(
          ["analysis_traits", "virality_scores", "subscores", "engagement_triggers"],
          0.25
        )

      result = DecisionLayerV2.interpret(analysis)
      interpretation = result["interpretation"]

      assert Enum.any?(
               interpretation["what_you_can_realistically_improve"],
               &(&1 =~ "question" || &1 =~ "interactive")
             )
    end

    test "handles missing data gracefully" do
      # Minimal analysis with many missing fields
      analysis = %{
        "status" => "completed",
        "analysis" => %{
          "score" => 0.45
        }
      }

      result = DecisionLayerV2.interpret(analysis)

      assert result["version"] == "v2"
      assert is_map(result["interpretation"])
      # Should not crash and provide reasonable defaults
      assert result["interpretation"]["what_this_score_means"] =~ "typical"
    end

    test "describes confidence and limits accurately" do
      analysis =
        sample_completed_analysis()
        |> put_in(["analysis", "confidence"], 0.3)
        |> put_in(["analysis", "uncertainty"], 0.7)
        |> put_in(["meta", "warnings"], [
          %{"code" => "low_signal", "message" => "Limited signals detected"}
        ])

      result = DecisionLayerV2.interpret(analysis)
      interpretation = result["interpretation"]

      assert interpretation["confidence_and_limits"] =~ "30%"
      assert interpretation["confidence_and_limits"] =~ "High uncertainty"
      assert interpretation["confidence_and_limits"] =~ "1 analysis warnings"
      assert interpretation["confidence_and_limits"] =~ "probabilistic indicators"
    end

    test "returns deterministic results for same input" do
      analysis = sample_completed_analysis()

      result1 = DecisionLayerV2.interpret(analysis)
      result2 = DecisionLayerV2.interpret(analysis)

      assert result1 == result2
    end
  end

  # Helper functions

  defp sample_completed_analysis do
    %{
      "status" => "completed",
      "analysis" => %{
        "score" => 0.52,
        "confidence" => 0.65,
        "uncertainty" => 0.35
      },
      "analysis_traits" => %{
        "virality_scores" => %{
          "viral_potential" => 0.52,
          "subscores" => %{
            "emotional_contagion" => 0.55,
            "social_amplification" => 0.48,
            "content_shareability" => 0.51,
            "engagement_triggers" => 0.54
          }
        }
      },
      "platform_intelligence" => %{
        "platform" => "x",
        "optimal_platform" => "x",
        "platform_scores" => %{
          "x" => 0.6,
          "instagram" => 0.4,
          "linkedin" => 0.3
        }
      },
      "counterfactuals" => [
        %{
          "change_description" => "Add personal story",
          "predicted_improvement" => 0.15
        }
      ],
      "meta" => %{
        "warnings" => [],
        "has_vision" => false
      }
    }
  end
end
