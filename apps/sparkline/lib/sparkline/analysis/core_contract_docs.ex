# REAL:SIMULATION_OK - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Sparkline.Analysis.CoreContractDocs do
  @moduledoc """
  Documentation and examples for the SPARKLINE CORE Analysis Contract.

  ## ⚠️ FROZEN API - DO NOT MODIFY

  This API contract is **FROZEN** as of 2024-12-29 to enable parallel UI development.
  Any modifications require:
  - Version bump
  - 6 months deprecation notice
  - Migration guide

  ## Overview

  The CORE engine provides deterministic advanced analysis beyond LITE capabilities:

  ```elixir
  # Basic CORE analysis
  input = %{
    content: "Breaking news about AI advancement! #tech #innovation",
    platform: "linkedin",
    deterministic_seed: 42
  }

  {:ok, validated} = Sparkline.Analysis.CoreContract.validate_input(input)
  {:ok, result} = Sparkline.Analysis.Analyzer.analyze_core(validated)
  ```

  ## Features

  ### Early Distribution Simulator

  Monte Carlo simulations predict content performance distribution:

  - Viral probability calculation
  - Engagement percentiles (p10, p25, p50, p75, p90)
  - Early hours performance (0-6h)
  - Peak performance window detection
  - 30-day reach forecast

  ### Platform Decision Gates

  Multi-platform optimization scoring:

  - Platform-specific scoring
  - Cross-posting strategy
  - Optimal posting sequence
  - Platform-specific edit suggestions

  Supported platforms: `x`, `linkedin`, `instagram`, `tiktok`, `threads`, `facebook`

  ### Counterfactual Engine

  Generates improvement scenarios:

  - Top 2 modifications by default (configurable 1-5)
  - Predicted improvement percentage
  - Specific actionable changes
  - Confidence scoring per scenario

  ### Audience Resonance Modeling

  Archetype-based audience analysis:

  - 5 core archetypes: innovator, pragmatist, skeptic, enthusiast, minimalist
  - Resonance factor detection
  - Cultural signal identification
  - Generational alignment scoring

  ### Epistemic Confidence Split

  Separates confidence sources:

  - Content confidence (intrinsic quality)
  - Model confidence (prediction accuracy)
  - Total weighted confidence
  - Uncertainty source identification

  ## Determinism Guarantee

  **ABSOLUTE**: Same input → Same output

  All operations are deterministic through:
  - Seeded random number generation
  - No time-dependent operations
  - No environment dependencies
  - Full reproducibility

  ## Examples

  ### Basic CORE Analysis

  ```elixir
  input = %{
    content: "Check out our latest product launch!",
    platform: "x",
    deterministic_seed: 12345
  }

  {:ok, result} = CoreContract.validate_input(input)
  |> elem(1)
  |> analyze_content()

  IO.inspect(result.confidence_score)  # e.g., 0.85
  IO.inspect(result.distribution_simulation.viral_probability)  # e.g., 0.325
  ```

  ### Advanced Configuration

  ```elixir
  input = %{
    content: "Revolutionary breakthrough in quantum computing",
    platform: "linkedin",
    deterministic_seed: 99999,
    target_audience: "technical",
    content_goal: "education",
    simulation_iterations: 5000,
    counterfactual_depth: 3,
    platform_priorities: %{
      "linkedin" => 1.0,
      "x" => 0.7,
      "instagram" => 0.3
    }
  }

  {:ok, result} = analyze_with_core(input)

  # Access advanced metrics
  result.platform_gates.primary_platform  # "linkedin"
  result.counterfactuals.scenarios  # List of 3 scenarios
  result.audience_resonance.primary_archetype  # "innovator"
  ```

  ### Testing Determinism

  ```elixir
  # Same input, multiple runs
  seed = 42
  content = "Test content for determinism"

  results = for _ <- 1..10 do
    input = %{content: content, platform: "x", deterministic_seed: seed}
    {:ok, result} = analyze_with_core(input)
    result.confidence_score
  end

  # All results will be identical
  assert Enum.uniq(results) |> Enum.count() == 1
  ```

  ## Performance Characteristics

  | Iterations | Depth | Typical Time |
  |------------|-------|--------------|
  | 100        | 1     | ~0.5s        |
  | 1000       | 2     | ~3s          |
  | 5000       | 3     | ~6s          |
  | 10000      | 5     | ~9s          |

  ## API Response Structure

  See `Sparkline.Analysis.CoreContract.result_schema/0` for complete schema.

  Key sections:
  - `distribution_simulation` - Monte Carlo results
  - `platform_gates` - Multi-platform analysis
  - `counterfactuals` - Improvement scenarios
  - `audience_resonance` - Archetype modeling
  - `epistemic_split` - Confidence breakdown

  ## Version History

  - **v1.0.0** (2024-12-29) - Initial FROZEN release
  """

  @doc """
  Analyzes content using the CORE engine with full validation.

  ## Examples

      iex> input = %{
      ...>   content: "Test",
      ...>   platform: "x",
      ...>   deterministic_seed: 42
      ...> }
      iex> {:ok, result} = Sparkline.Analysis.CoreContractDocs.analyze_with_core(input)
      iex> result.api_version
      "1.0.0"
  """
  def analyze_with_core(input_map) do
    with {:ok, _validated} <- Sparkline.Analysis.CoreContract.validate_input(input_map) do
      # This would call the actual analyzer in production
      # For docs, we return a mock result
      {:ok, mock_core_result()}
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_core_result do
    %{
      api_version: "1.0.0",
      analysis_mode: "core",
      processing_time_ms: 3000,
      deterministic_seed: 42,
      timestamp: DateTime.utc_now(),
      confidence_score: 0.85,
      top_reasons: ["Mock reason 1", "Mock reason 2"],
      weak_signals: [],
      epistemic: %{confidence: 0.8, uncertainty: 0.2},
      recommendations: %{},
      distribution_simulation: %{
        iterations_run: 1000,
        convergence_achieved: true,
        viral_probability: 0.3,
        engagement_distribution: %{p50: 1.0}
      },
      platform_gates: %{
        primary_platform: "x",
        platform_scores: %{"x" => 0.9}
      },
      counterfactuals: %{
        scenario_count: 2,
        scenarios: []
      },
      audience_resonance: %{
        primary_archetype: "pragmatist",
        archetype_scores: %{}
      },
      epistemic_split: %{
        content_confidence: 0.8,
        model_confidence: 0.9,
        total_confidence: 0.85
      }
    }
  end
end
