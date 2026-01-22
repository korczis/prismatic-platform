defmodule SparklineWeb.Api.V1.ViralClarificationTest do
  use SparklineWeb.ConnCase, async: true
  alias SparklineWeb.Api.V1.AnalysisJSON

  describe "viral detection clarification" do
    test "adds clarification when viral potential > 0.5" do
      # Create a canonical response structure that will be recognized
      analysis = %{
        id: "test-id-123",
        status: "completed",
        result_data: %{
          "meta" => %{
            "engine_version" => "1.3.0",
            "request_id" => "test-id-123"
          },
          "analysis" => %{
            "score" => 0.5,
            "confidence" => 0.6
          },
          "analysis_traits" => %{
            "virality_scores" => %{
              "viral_potential" => 0.531
            }
          },
          "platform_intelligence" => %{},
          "interpretation" => %{},
          "explanations" => %{
            "why" => [
              "Content has 53.1% viral potential",
              "Content optimized for x"
            ]
          }
        }
      }

      result = AnalysisJSON.canonical(%{analysis: analysis})

      assert "Virality potential detected through pattern analysis - threshold crossings are predictive indicators, not guaranteed outcomes" in result[
               "explanations"
             ]["why"]

      assert length(result["explanations"]["why"]) == 3
    end

    test "does not add clarification when viral potential <= 0.5" do
      analysis = %{
        id: "test-id-456",
        status: "completed",
        result_data: %{
          "meta" => %{
            "engine_version" => "1.3.0",
            "request_id" => "test-id-456"
          },
          "analysis" => %{
            "score" => 0.3,
            "confidence" => 0.5
          },
          "analysis_traits" => %{
            "virality_scores" => %{
              "viral_potential" => 0.4
            }
          },
          "platform_intelligence" => %{},
          "interpretation" => %{},
          "explanations" => %{
            "why" => [
              "Content has low engagement"
            ]
          }
        }
      }

      result = AnalysisJSON.canonical(%{analysis: analysis})

      refute "Virality potential detected through pattern analysis - threshold crossings are predictive indicators, not guaranteed outcomes" in result[
               "explanations"
             ]["why"]

      assert length(result["explanations"]["why"]) == 1
    end

    test "does not duplicate clarification if already present" do
      analysis = %{
        id: "test-id-789",
        status: "completed",
        result_data: %{
          "meta" => %{
            "engine_version" => "1.3.0",
            "request_id" => "test-id-789"
          },
          "analysis" => %{
            "score" => 0.7,
            "confidence" => 0.8
          },
          "analysis_traits" => %{
            "virality_scores" => %{
              "viral_potential" => 0.7
            }
          },
          "platform_intelligence" => %{},
          "interpretation" => %{},
          "explanations" => %{
            "why" => [
              "Content has high viral potential",
              "Virality potential detected through pattern analysis - threshold crossings are predictive indicators, not guaranteed outcomes"
            ]
          }
        }
      }

      result = AnalysisJSON.canonical(%{analysis: analysis})

      # Count how many times the clarification appears
      clarifications =
        Enum.filter(result["explanations"]["why"], fn item ->
          item =~ "Virality potential detected"
        end)

      assert length(clarifications) == 1
      assert length(result["explanations"]["why"]) == 2
    end

    test "handles missing viral potential gracefully" do
      analysis = %{
        id: "test-id-abc",
        status: "completed",
        result_data: %{
          "meta" => %{
            "engine_version" => "1.3.0",
            "request_id" => "test-id-abc"
          },
          "analysis" => %{
            "score" => 0.5,
            "confidence" => 0.6
          },
          "analysis_traits" => %{},
          "platform_intelligence" => %{},
          "interpretation" => %{},
          "explanations" => %{
            "why" => ["Some explanation"]
          }
        }
      }

      result = AnalysisJSON.canonical(%{analysis: analysis})

      refute "Virality potential detected through pattern analysis - threshold crossings are predictive indicators, not guaranteed outcomes" in result[
               "explanations"
             ]["why"]

      assert length(result["explanations"]["why"]) == 1
    end

    test "handles missing explanations.why gracefully" do
      analysis = %{
        id: "test-id-def",
        status: "completed",
        result_data: %{
          "meta" => %{
            "engine_version" => "1.3.0",
            "request_id" => "test-id-def"
          },
          "analysis" => %{
            "score" => 0.7,
            "confidence" => 0.8
          },
          "analysis_traits" => %{
            "virality_scores" => %{
              "viral_potential" => 0.7
            }
          },
          "platform_intelligence" => %{},
          "interpretation" => %{}
        }
      }

      result = AnalysisJSON.canonical(%{analysis: analysis})

      assert "Virality potential detected through pattern analysis - threshold crossings are predictive indicators, not guaranteed outcomes" in result[
               "explanations"
             ]["why"]

      assert length(result["explanations"]["why"]) == 1
    end
  end
end
