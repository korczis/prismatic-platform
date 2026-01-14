defmodule Sparkline.PlatformIntelligence.BuilderCrossPostingSanitizationTest do
  use ExUnit.Case, async: true

  alias Sparkline.PlatformIntelligence.Builder

  describe "cross-posting strategy sanitization" do
    test "removes duplicate platforms from cross-posting strategy" do
      # Case where secondary == primary (x, x, linkedin)
      analysis_result = %{
        platform_gates: %{
          platform_scores: %{
            x: 0.9,
            linkedin: 0.7,
            facebook: 0.5,
            instagram: 0.3
          },
          cross_posting_strategy: %{
            primary: :x,
            # Duplicate!
            secondary: :x,
            tertiary: :linkedin,
            timing: %{
              primary_delay: 0,
              secondary_delay: 60,
              tertiary_delay: 240
            }
          },
          primary_platform: :x
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Verify that secondary has been replaced with the next best platform (linkedin)
      assert result["cross_posting_strategy"][:primary] == :x
      assert result["cross_posting_strategy"][:secondary] == :linkedin
      assert result["cross_posting_strategy"][:tertiary] == :facebook
    end

    test "removes all duplicates when tertiary also duplicates" do
      # Case where all three are the same (x, x, x)
      analysis_result = %{
        platform_gates: %{
          platform_scores: %{
            x: 0.9,
            linkedin: 0.7,
            facebook: 0.5,
            instagram: 0.3,
            tiktok: 0.2
          },
          cross_posting_strategy: %{
            primary: :x,
            # Duplicate!
            secondary: :x,
            # Also duplicate!
            tertiary: :x,
            timing: %{
              primary_delay: 0,
              secondary_delay: 60,
              tertiary_delay: 240
            }
          },
          primary_platform: :x
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Verify that duplicates have been replaced with distinct platforms
      assert result["cross_posting_strategy"][:primary] == :x
      assert result["cross_posting_strategy"][:secondary] == :linkedin
      assert result["cross_posting_strategy"][:tertiary] == :facebook
    end

    test "handles case where tertiary duplicates secondary" do
      # Case where tertiary == secondary (x, linkedin, linkedin)
      analysis_result = %{
        platform_gates: %{
          platform_scores: %{
            x: 0.9,
            linkedin: 0.7,
            facebook: 0.5,
            instagram: 0.3
          },
          cross_posting_strategy: %{
            primary: :x,
            secondary: :linkedin,
            # Duplicate of secondary!
            tertiary: :linkedin,
            timing: %{
              primary_delay: 0,
              secondary_delay: 60,
              tertiary_delay: 240
            }
          },
          primary_platform: :x
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Verify that tertiary has been replaced with next best distinct platform
      assert result["cross_posting_strategy"][:primary] == :x
      assert result["cross_posting_strategy"][:secondary] == :linkedin
      assert result["cross_posting_strategy"][:tertiary] == :facebook
    end

    test "sets nil when no alternative platforms available" do
      # Case where only 2 platforms exist but strategy has 3
      analysis_result = %{
        platform_gates: %{
          platform_scores: %{
            x: 0.9,
            linkedin: 0.7
          },
          cross_posting_strategy: %{
            primary: :x,
            # Duplicate!
            secondary: :x,
            # Also duplicate!
            tertiary: :x,
            timing: %{
              primary_delay: 0,
              secondary_delay: 60,
              tertiary_delay: 240
            }
          },
          primary_platform: :x
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Verify that secondary gets linkedin, but tertiary is nil (no more platforms)
      assert result["cross_posting_strategy"][:primary] == :x
      assert result["cross_posting_strategy"][:secondary] == :linkedin
      assert result["cross_posting_strategy"][:tertiary] == nil
    end

    test "handles missing platform_scores gracefully" do
      # Case where platform_scores is missing or empty
      analysis_result = %{
        platform_gates: %{
          platform_scores: %{},
          cross_posting_strategy: %{
            primary: :x,
            # Duplicate!
            secondary: :x,
            tertiary: :linkedin,
            timing: %{
              primary_delay: 0,
              secondary_delay: 60,
              tertiary_delay: 240
            }
          },
          primary_platform: :x
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # When no platform_scores available, duplicates should be set to nil
      assert result["cross_posting_strategy"][:primary] == :x
      assert result["cross_posting_strategy"][:secondary] == nil
      assert result["cross_posting_strategy"][:tertiary] == :linkedin
    end

    test "does not modify already distinct platforms" do
      # Case where all platforms are already distinct
      analysis_result = %{
        platform_gates: %{
          platform_scores: %{
            x: 0.9,
            linkedin: 0.7,
            facebook: 0.5
          },
          cross_posting_strategy: %{
            primary: :x,
            secondary: :linkedin,
            tertiary: :facebook,
            timing: %{
              primary_delay: 0,
              secondary_delay: 60,
              tertiary_delay: 240
            },
            adaptations_needed: true,
            reasoning: "Post first on x where content fits best"
          },
          primary_platform: :x
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Verify that nothing changed
      assert result["cross_posting_strategy"][:primary] == :x
      assert result["cross_posting_strategy"][:secondary] == :linkedin
      assert result["cross_posting_strategy"][:tertiary] == :facebook
      assert result["cross_posting_strategy"][:adaptations_needed] == true

      assert result["cross_posting_strategy"][:reasoning] ==
               "Post first on x where content fits best"
    end
  end
end
