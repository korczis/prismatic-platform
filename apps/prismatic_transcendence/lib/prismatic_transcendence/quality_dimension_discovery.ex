defmodule PrismaticTranscendence.QualityDimensionDiscovery do
  @moduledoc """
  Quality Dimension Discovery Engine

  Discovers new quality dimensions from codebase patterns for L4 Transcendence.

  ## Discovery Methods

  - Pattern analysis - Find recurring quality patterns
  - Metric correlation - Discover correlated metrics
  - Anomaly detection - Identify quality anomalies
  - Temporal drift - Track dimension evolution over time
  """

  require Logger

  @type dimension :: %{
          name: String.t(),
          validation_score: float(),
          weight: float(),
          discovery_method: atom()
        }

  @doc """
  Discover new quality dimensions from codebase state.

  ## Parameters

  - `codebase_state` - Map containing codebase metrics

  ## Returns

  - `{:ok, [dimension()]}` - List of discovered dimensions
  - `{:error, term()}` - Discovery failed
  """
  @spec discover_dimensions(map()) :: {:ok, [dimension()]} | {:error, term()}
  def discover_dimensions(codebase_state) when is_map(codebase_state) do
    Logger.debug("🔍 QualityDimensionDiscovery: Analyzing codebase state")

    file_count = Map.get(codebase_state, :file_count, 0)
    commit_velocity = Map.get(codebase_state, :commit_velocity, 0)
    naming_consistency = Map.get(codebase_state, :naming_consistency, 0.0)
    test_evolution_rate = Map.get(codebase_state, :test_evolution_rate, 0.0)
    existing_dimensions = Map.get(codebase_state, :existing_dimension_count, 0)

    # Calculate potential new dimensions based on codebase metrics
    dimensions = []

    # File growth dimension - applicable for large codebases
    dimensions =
      if file_count > 1000 do
        [
          %{
            name: "file_growth_sustainability",
            validation_score: calculate_growth_score(file_count),
            weight: 0.15,
            discovery_method: :pattern_analysis
          }
          | dimensions
        ]
      else
        dimensions
      end

    # Commit velocity dimension - high velocity indicates active development
    dimensions =
      if commit_velocity > 50 do
        [
          %{
            name: "development_momentum",
            validation_score: min(1.0, commit_velocity / 100),
            weight: 0.2,
            discovery_method: :temporal_drift
          }
          | dimensions
        ]
      else
        dimensions
      end

    # Naming consistency dimension
    dimensions =
      if naming_consistency < 0.85 do
        [
          %{
            name: "naming_evolution_potential",
            validation_score: 1.0 - naming_consistency,
            weight: 0.1,
            discovery_method: :anomaly_detection
          }
          | dimensions
        ]
      else
        dimensions
      end

    # Test evolution dimension
    dimensions =
      if test_evolution_rate > 0.3 do
        [
          %{
            name: "test_paradigm_readiness",
            validation_score: test_evolution_rate,
            weight: 0.25,
            discovery_method: :metric_correlation
          }
          | dimensions
        ]
      else
        dimensions
      end

    # Check for dimension saturation
    dimensions =
      if existing_dimensions < 20 do
        [
          %{
            name: "dimension_expansion_capacity",
            validation_score: (20 - existing_dimensions) / 20,
            weight: 0.1,
            discovery_method: :pattern_analysis
          }
          | dimensions
        ]
      else
        dimensions
      end

    Logger.info("✨ Discovered #{length(dimensions)} potential quality dimensions")
    {:ok, dimensions}
  end

  def discover_dimensions(_invalid_state) do
    {:error, :invalid_codebase_state}
  end

  # Private helpers

  defp calculate_growth_score(file_count) when is_integer(file_count) do
    # Logarithmic scoring for large codebases
    # Higher files = higher potential for dimension discovery
    base_score = :math.log10(max(1, file_count)) / 5
    min(1.0, base_score)
  end
end
