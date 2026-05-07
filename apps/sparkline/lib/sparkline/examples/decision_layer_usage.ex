# REAL:SIMULATION_OK - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Sparkline.Examples.DecisionLayerUsage do
  require Logger

  @moduledoc """
  Example usage of the Decision Layer system for transforming Prismatic engine
  outputs into actionable user guidance.

  This module demonstrates:
  - How to integrate Decision Layer with existing analysis
  - How to maintain separation between measurement and interpretation
  - How to generate user-friendly guidance without modifying engine outputs

  ## Example Usage

      # Basic analysis with decision interpretation
      iex> alias Sparkline.Examples.DecisionLayerUsage
      iex> DecisionLayerUsage.analyze_with_decision("Check out this amazing product!", "x")

      # Get just the recommendation
      iex> DecisionLayerUsage.quick_recommendation("Is this worth posting?", "instagram")

      # Compare platforms with decision guidance
      iex> DecisionLayerUsage.compare_platforms_with_decisions("Content here...", ["x", "linkedin"])
  """

  alias Sparkline.Analysis.DecisionInterpreter
  alias Sparkline.Analysis.DecisionLayer

  @doc """
  Demonstrates basic analysis with decision interpretation.

  This shows how the Decision Layer sits on top of engine output without
  modifying the underlying measurements.
  """
  def analyze_with_decision(content, platform \\ "x") do
    # Simulate engine output (would come from actual analysis)
    engine_output = simulate_engine_analysis(content, platform)

    # Generate decision interpretation
    decision = DecisionInterpreter.interpret_analysis(engine_output)

    # Build complete response
    response = DecisionInterpreter.build_api_response(engine_output, decision)

    # Display results
    Logger.info("\n=== ENGINE OUTPUT (Unchanged) ===")
    Logger.info("Viral Potential: #{response.engine_output.viral_potential}")
    Logger.info("Subscores:")

    Enum.each(response.engine_output.subscores, fn {k, v} ->
      Logger.info("  #{format_name(k)}: #{Float.round(v, 2)}")
    end)

    Logger.info("\n=== DECISION GUIDANCE ===")
    Logger.info(DecisionInterpreter.format_decision_brief(decision))

    response
  end

  @doc """
  Provides quick recommendation without full analysis display.

  Useful for UI components that need just the action item.
  """
  def quick_recommendation(content, platform \\ "x") do
    engine_output = simulate_engine_analysis(content, platform)
    decision = DecisionInterpreter.interpret_analysis(engine_output)

    recommendation = DecisionInterpreter.get_recommendation(decision)
    {should_post?, reason} = DecisionInterpreter.should_post?(decision)

    %{
      action: recommendation,
      should_post: should_post?,
      reason: reason,
      confidence: engine_output.confidence
    }
  end

  @doc """
  Compares multiple platforms with decision guidance for each.

  Shows how Decision Layer can help users choose the best platform.
  """
  def compare_platforms_with_decisions(content, platforms) do
    comparisons =
      Enum.map(platforms, fn platform ->
        engine_output = simulate_engine_analysis(content, platform)
        decision = DecisionInterpreter.interpret_analysis(engine_output)

        %{
          platform: platform,
          viral_potential: engine_output.viral_potential,
          recommendation: decision.recommended_action,
          limiting_factors: decision.limiting_factors,
          confidence: engine_output.confidence
        }
      end)

    # Find best platform
    best = Enum.max_by(comparisons, & &1.viral_potential)

    Logger.info("\n=== PLATFORM COMPARISON ===")

    Enum.each(comparisons, fn comp ->
      Logger.info("\n#{String.upcase(comp.platform)}:")
      Logger.info("  Viral Potential: #{Float.round(comp.viral_potential, 2)}")
      Logger.info("  Confidence: #{Float.round(comp.confidence, 2)}")
      Logger.info("  Recommendation: #{comp.recommendation}")
      Logger.info("  Limiting: #{String.slice(comp.limiting_factors, 0, 50)}...")
    end)

    Logger.info("\n=== DECISION ===")
    Logger.info("Best Platform: #{best.platform}")
    Logger.info("Action: #{best.recommendation}")

    comparisons
  end

  @doc """
  Shows how Decision Layer handles edge cases.

  Demonstrates robust handling of incomplete or unusual data.
  """
  def demonstrate_edge_cases do
    cases = [
      # Case 1: Typical clustering around 50%
      {
        "Typical baseline content",
        %{
          viral_potential: 0.49,
          subscores: %{
            emotional_contagion: 0.48,
            social_amplification: 0.51,
            content_shareability: 0.49,
            engagement_triggers: 0.50
          },
          confidence: 0.65
        }
      },
      # Case 2: High scores but low confidence
      {
        "High scores, low confidence",
        %{
          viral_potential: 0.75,
          subscores: %{
            emotional_contagion: 0.8,
            social_amplification: 0.7,
            content_shareability: 0.75,
            engagement_triggers: 0.7
          },
          confidence: 0.3,
          epistemic_warnings: ["insufficient_samples", "high_variance"]
        }
      },
      # Case 3: Missing subscores
      {
        "Incomplete signals",
        %{
          viral_potential: 0.45,
          subscores: %{
            emotional_contagion: 0.6
            # Other subscores missing
          },
          confidence: 0.4
        }
      },
      # Case 4: Platform mismatch
      {
        "Wrong platform",
        %{
          viral_potential: 0.55,
          subscores: %{
            emotional_contagion: 0.6,
            social_amplification: 0.5,
            content_shareability: 0.7,
            engagement_triggers: 0.4
          },
          platform_intelligence: %{
            primary_platform: "x",
            optimal_platform: "linkedin",
            platform_scores: %{"x" => 0.3, "linkedin" => 0.8}
          },
          confidence: 0.7
        }
      }
    ]

    Logger.info("\n=== EDGE CASE DEMONSTRATIONS ===")

    Enum.each(cases, fn {description, engine_output} ->
      Logger.info("\n--- #{description} ---")
      decision = DecisionLayer.interpret(engine_output)

      Logger.info("Engine: #{Float.round(engine_output.viral_potential, 2)} viral potential")
      Logger.info("Decision: #{decision.decision_summary}")
      Logger.info("Action: #{decision.recommended_action}")
      Logger.info("Limits: #{String.slice(decision.confidence_and_limits, 0, 80)}...")
    end)
  end

  @doc """
  Demonstrates the separation between engine truth and decision interpretation.

  Shows that engine outputs are never modified, only interpreted.
  """
  def demonstrate_separation do
    # Original engine output
    engine_output = %{
      # Precise measurement
      viral_potential: 0.4823,
      subscores: %{
        emotional_contagion: 0.412,
        social_amplification: 0.523,
        content_shareability: 0.489,
        engagement_triggers: 0.501
      },
      confidence: 0.634
    }

    # Generate interpretation
    decision = DecisionLayer.interpret(engine_output)

    Logger.info("\n=== SEPARATION OF CONCERNS ===")
    Logger.info("\nENGINE (Ground Truth):")
    Logger.info("  Viral Potential: #{engine_output.viral_potential} (exact)")
    Logger.info("  No adjustments, no rescoring, no optimization")

    Logger.info("\nDECISION LAYER (Interpretation):")
    Logger.info("  Summary: #{decision.decision_summary}")
    Logger.info("  Transforms signals → guidance")
    Logger.info("  Respects engine integrity")

    Logger.info("\nKEY PRINCIPLE:")
    Logger.info("  Engine measures reality (#{engine_output.viral_potential})")
    Logger.info("  Decision Layer interprets meaning (\"#{decision.recommended_action}\")")
    Logger.info("  Never conflates measurement with judgment")
  end

  # Private helper functions

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_engine_analysis(content, platform) do
    # Simulate realistic engine output
    # In production, this would come from actual Prismatic engine

    content_length = String.length(content)
    # Typical clustering point
    base_score = 0.5

    # Simple heuristics for demonstration
    length_modifier = min(content_length / 500, 0.2)

    platform_modifier =
      case platform do
        "linkedin" -> 0.05
        "instagram" -> -0.02
        _ -> 0
      end

    viral_potential = base_score + length_modifier + platform_modifier + :rand.uniform() * 0.1

    %{
      viral_potential: Float.round(viral_potential, 3),
      subscores: %{
        emotional_contagion: Float.round(0.4 + :rand.uniform() * 0.3, 3),
        social_amplification: Float.round(0.45 + :rand.uniform() * 0.2, 3),
        content_shareability: Float.round(0.5 + length_modifier, 3),
        engagement_triggers: Float.round(0.4 + :rand.uniform() * 0.25, 3)
      },
      platform_intelligence: %{
        primary_platform: platform,
        platform_scores: %{platform => Float.round(0.5 + :rand.uniform() * 0.3, 3)}
      },
      confidence: Float.round(0.5 + min(content_length / 200, 0.3), 3),
      version: "virality_v1"
    }
  end

  defp format_name(atom) when is_atom(atom) do
    atom
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end
end
