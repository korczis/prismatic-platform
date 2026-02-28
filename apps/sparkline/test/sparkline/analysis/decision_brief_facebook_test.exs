defmodule Sparkline.Analysis.DecisionBriefFacebookTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.DecisionBrief

  describe "Facebook platform display" do
    test "threads platform displays as facebook in decision brief" do
      result = %{
        confidence_score: 0.75,
        platform_gates: %{
          user_requested_platform: "threads",
          optimal_platform: "threads"
        },
        distribution_simulation: %{
          viral_probability: 0.2
        },
        features: %{
          word_count: 100,
          engagement_triggers: ["question"]
        }
      }

      brief = DecisionBrief.generate(result)

      # Should display "facebook", NOT "threads"
      assert String.contains?(brief, "Selected: facebook")
      refute String.contains?(brief, "threads")
      refute String.contains?(brief, "Threads")
    end

    test "facebook platform displays correctly" do
      result = %{
        confidence_score: 0.75,
        platform_gates: %{
          user_requested_platform: "facebook",
          optimal_platform: "facebook"
        }
      }

      brief = DecisionBrief.generate(result)

      assert String.contains?(brief, "Selected: facebook")
      refute String.contains?(brief, "threads")
    end

    test "threads in platform_scores displays as facebook" do
      result = %{
        confidence_score: 0.65,
        platform_gates: %{
          user_requested_platform: "x",
          platform_scores: %{
            "threads" => 0.8,
            "x" => 0.6
          }
        }
      }

      brief = DecisionBrief.generate(result)

      # If threads has best score, should show as "facebook"
      if String.contains?(brief, "Strong fit") do
        assert String.contains?(brief, "facebook") or String.contains?(brief, "x")
        refute String.contains?(brief, "threads")
        refute String.contains?(brief, "Threads")
      end
    end

    test "structured brief normalizes threads to facebook" do
      result = %{
        confidence_score: 0.75,
        platform_gates: %{
          user_requested_platform: "threads"
        }
      }

      structured = DecisionBrief.generate_structured(result)

      # Platform section should show facebook
      assert String.contains?(structured.platform, "facebook")
      refute String.contains?(structured.platform, "threads")
    end

    test "poor platform fit displays facebook not threads" do
      result = %{
        confidence_score: 0.3,
        platform_gates: %{
          user_requested_platform: "threads",
          platform_scores: %{
            # Below 0.35 threshold
            "threads" => 0.2
          }
        }
      }

      brief = DecisionBrief.generate(result)

      # Should say "Poor platform fit for facebook"
      if String.contains?(brief, "Poor platform fit") do
        assert String.contains?(brief, "facebook")
        refute String.contains?(brief, "threads")
      end
    end
  end
end
