# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Demo/usage-example module — stdout output to CLI is intentional (not debug logging).
defmodule Prismatic.Intelligence.UsageExample do
  @moduledoc """
  Usage examples for the Cross-Investigation Learning Engine.

  Demonstrates complete workflows for:
  - Pattern extraction from investigation history
  - Outcome prediction for new investigations
  - Correlation discovery across investigations
  - Intelligence advisory for investigators
  """

  alias Prismatic.Intelligence.{
    CorrelationEngine,
    IntelligenceAdvisor,
    InvestigationPredictor,
    PatternExtractor
  }

  alias Prismatic.SessionContext

  @doc """
  Example 1: Extract patterns from investigation history.

  Shows how to analyze historical investigations to extract actionable patterns.

  ## Returns

  - `{:ok, patterns}` - Extracted pattern data
  """
  def example1_extract_patterns do
    # Load historical investigations (last 30 days, completed only)
    history =
      SessionContext.list(status: :completed)
      |> Enum.filter(fn ctx ->
        ctx.inserted_at &&
          DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), ctx.inserted_at, :day) <=
            30
      end)

    IO.puts("Analyzing #{length(history)} historical investigations...")

    # Extract all patterns
    {:ok, patterns} =
      PatternExtractor.extract_patterns(history,
        min_confidence: 0.7,
        min_frequency: 3,
        pattern_types: [
          :workflow,
          :entity_network,
          :success_correlation,
          :timing,
          :source_effectiveness
        ]
      )

    # Display results
    IO.puts("\n=== Pattern Extraction Results ===")

    IO.puts("Workflow patterns: #{length(Map.get(patterns, :workflow, []))} patterns extracted")

    IO.puts("Entity network: Built")

    success_correlations = Map.get(patterns, :success_correlation, [])

    if success_correlations != [] do
      evidence = hd(hd(success_correlations).evidence)
      IO.puts("\nSuccess Rates by Investigation Type:")

      evidence.success_rate_by_type
      |> Enum.each(fn {type, rate} ->
        IO.puts("  #{type}: #{trunc(rate * 100)}%")
      end)
    end

    {:ok, patterns}
  end

  @doc """
  Example 2: Predict investigation outcome BEFORE starting.

  Shows how to get predictive intelligence before investigation execution.

  ## Returns

  - `{:ok, prediction}` - Outcome prediction
  """
  def example2_predict_outcome do
    # Extract patterns from history
    {:ok, patterns} = example1_extract_patterns()

    # Plan new investigation
    investigation_type = :email
    identifier = "new-target@example.com"

    IO.puts("\n=== Predicting Outcome for New Investigation ===")
    IO.puts("Type: #{investigation_type}")
    IO.puts("Target: #{identifier}")

    # Get prediction
    {:ok, prediction} =
      InvestigationPredictor.predict_outcome(
        investigation_type,
        identifier,
        patterns,
        min_confidence: 0.5
      )

    # Display prediction
    IO.puts("\nPrediction Results:")
    IO.puts("  Success Probability: #{trunc(prediction.outcome_probability * 100)}%")

    IO.puts(
      "  Estimated Duration: #{Float.round(prediction.estimated_duration_ms / 1000, 1)}s (#{prediction.estimated_duration_range})"
    )

    IO.puts(
      "  Risk Score: #{Float.round(prediction.risk_score, 2)} (#{risk_level(prediction.risk_score)})"
    )

    IO.puts("  Confidence: #{trunc(prediction.confidence * 100)}%")

    IO.puts("\n  Recommended Sources:")

    prediction.recommended_sources
    |> Enum.take(5)
    |> Enum.each(fn source ->
      IO.puts("    - #{source}")
    end)

    IO.puts("\n  Reasoning:")

    prediction.reasoning
    |> Enum.each(fn reason ->
      IO.puts("    #{reason}")
    end)

    {:ok, prediction}
  end

  @doc """
  Example 3: Discover correlations across investigations.

  Shows how to find hidden relationships between investigations.

  ## Returns

  - `{:ok, correlations}` - Discovered correlations
  """
  def example3_discover_correlations do
    # Create a current investigation context
    {:ok, current_ctx} = SessionContext.create(:email, "test@example.com")

    # Load historical investigations
    historical_contexts = SessionContext.list(status: :completed) |> Enum.take(100)

    IO.puts("\n=== Discovering Cross-Investigation Correlations ===")
    IO.puts("Current: #{current_ctx.investigation_type} - #{current_ctx.identifier}")
    IO.puts("Analyzing against #{length(historical_contexts)} historical investigations...")

    # Find correlations
    {:ok, correlations} =
      CorrelationEngine.find_correlations(
        current_ctx,
        historical_contexts,
        min_correlation_score: 0.5,
        temporal_window_hours: 24
      )

    IO.puts("\nDiscovered Correlations:")

    correlations
    |> Enum.take(5)
    |> Enum.each(fn corr ->
      IO.puts(
        "  - Type: #{corr.correlation_type}, Score: #{Float.round(corr.correlation_score, 2)}"
      )

      if corr.temporal_proximity_hours do
        IO.puts("    Temporal proximity: #{Float.round(corr.temporal_proximity_hours, 1)} hours")
      end

      if corr.evidence != [] do
        IO.puts("    Evidence: #{length(corr.evidence)} items")
      end
    end)

    {:ok, correlations}
  end

  @doc """
  Example 4: Build cross-investigation knowledge graph.

  Shows how to create a comprehensive entity relationship network.

  ## Returns

  - `{:ok, knowledge_graph}` - Knowledge graph structure
  """
  def example4_build_knowledge_graph do
    # Load all completed investigations
    investigations = SessionContext.list(status: :completed)

    IO.puts("\n=== Building Cross-Investigation Knowledge Graph ===")
    IO.puts("Processing #{length(investigations)} investigations...")

    # Build knowledge graph
    {:ok, graph} =
      CorrelationEngine.build_knowledge_graph(
        investigations,
        include_temporal: true,
        detect_communities: true
      )

    # Display results
    IO.puts("\nKnowledge Graph Statistics:")
    IO.puts("  Total Entities: #{graph.metadata.total_nodes}")
    IO.puts("  Total Relationships: #{graph.metadata.total_edges}")
    IO.puts("  Entity Communities: #{graph.metadata.total_communities}")

    if graph.metadata.total_communities > 0 do
      IO.puts("\nTop Entity Communities:")

      graph.communities
      |> Enum.sort_by(fn c -> c.cohesion end, :desc)
      |> Enum.take(3)
      |> Enum.with_index(1)
      |> Enum.each(fn {community, index} ->
        IO.puts(
          "  #{index}. #{length(community.members)} entities, cohesion: #{Float.round(community.cohesion, 2)}"
        )
      end)
    end

    {:ok, graph}
  end

  @doc """
  Example 5: Get comprehensive intelligence advisory.

  Shows how to get unified intelligence recommendations for an investigation.

  ## Returns

  - `{:ok, advisory}` - Intelligence advisory
  """
  def example5_intelligence_advisory do
    # Extract patterns
    {:ok, patterns} = example1_extract_patterns()

    # Plan investigation
    investigation_type = :email
    identifier = "advisory-target@example.com"

    IO.puts("\n=== Intelligence Advisory ===")
    IO.puts("Type: #{investigation_type}")
    IO.puts("Target: #{identifier}")

    # Get comprehensive advisory
    {:ok, advisory} =
      IntelligenceAdvisor.advise(
        investigation_type,
        identifier,
        patterns,
        include_predictions: true,
        include_correlations: true,
        include_alerts: true
      )

    # Display advisory
    IO.puts("\n--- Investigation Strategy ---")
    IO.puts("Approach: #{advisory.investigation_strategy.recommended_approach}")
    IO.puts("Effort: #{advisory.investigation_strategy.estimated_effort}")

    IO.puts(
      "Success Probability: #{trunc(advisory.investigation_strategy.success_probability * 100)}%"
    )

    IO.puts("\nPriority Areas:")

    advisory.investigation_strategy.priority_areas
    |> Enum.each(fn area ->
      IO.puts("  - #{area}")
    end)

    IO.puts("\n--- Recommended Sources ---")

    advisory.recommended_sources
    |> Enum.each(fn source ->
      IO.puts("  - #{source.source} (#{source.priority} priority)")
      IO.puts("    #{source.rationale}")
    end)

    IO.puts("\n--- Risk Assessment ---")
    IO.puts("Overall Risk: #{advisory.risk_assessment.overall_risk}")
    IO.puts("Risk Score: #{Float.round(advisory.risk_assessment.risk_score, 2)}")

    if advisory.risk_assessment.risk_factors != [] do
      IO.puts("\nRisk Factors:")

      advisory.risk_assessment.risk_factors
      |> Enum.each(fn factor ->
        IO.puts("  - #{factor}")
      end)
    end

    IO.puts("\n--- Optimization Suggestions ---")

    advisory.optimization_suggestions
    |> Enum.each(fn suggestion ->
      IO.puts("  - #{suggestion}")
    end)

    IO.puts("\n--- Overall Confidence ---")
    IO.puts("Advisory Confidence: #{trunc(advisory.confidence * 100)}%")

    {:ok, advisory}
  end

  @doc """
  Example 6: Optimize ongoing investigation.

  Shows how to get real-time optimization recommendations during investigation.

  ## Returns

  - `{:ok, optimization}` - Optimization recommendations
  """
  def example6_optimize_investigation do
    # Create investigation in progress
    {:ok, ctx} =
      SessionContext.create(:email, "optimize-target@example.com", tags: ["optimization-demo"])

    # Simulate partial progress
    ctx = %{
      ctx
      | status: :running,
        progress_percentage: 65,
        current_phase: "detection",
        detection_state: %{
          "artifacts" => [
            %{"source" => "hibp", "type" => "breach"},
            %{"source" => "whois", "type" => "domain"},
            %{"source" => "emailrep", "type" => "reputation"}
          ],
          "signals" => []
        }
    }

    # Extract patterns
    {:ok, patterns} = example1_extract_patterns()

    IO.puts("\n=== Investigation Optimization ===")
    IO.puts("Progress: #{ctx.progress_percentage}%")
    IO.puts("Current Phase: #{ctx.current_phase}")

    # Get optimization recommendations
    {:ok, optimization} = IntelligenceAdvisor.optimize_investigation(ctx, patterns)

    IO.puts("\n--- Bottlenecks Detected ---")

    if optimization.bottlenecks != [] do
      optimization.bottlenecks
      |> Enum.each(fn bottleneck ->
        IO.puts("  Phase: #{bottleneck.phase}")
        IO.puts("  Issue: #{bottleneck.issue}")
        IO.puts("  Impact: #{bottleneck.impact}\n")
      end)
    else
      IO.puts("  No bottlenecks detected")
    end

    IO.puts("--- Optimization Recommendations ---")

    optimization.recommendations
    |> Enum.each(fn rec ->
      IO.puts("  - #{rec.optimization}")
      IO.puts("    Expected improvement: #{rec.expected_improvement}")
      IO.puts("    Implementation: #{rec.implementation}\n")
    end)

    if optimization.priority_actions != [] do
      IO.puts("--- Priority Actions ---")

      optimization.priority_actions
      |> Enum.each(fn action ->
        IO.puts("  ! #{action}")
      end)
    end

    {:ok, optimization}
  end

  @doc """
  Run all examples in sequence.

  Demonstrates complete Cross-Investigation Learning Engine workflow.

  ## Returns

  - `:ok`
  """
  def run_all_examples do
    IO.puts("=" |> String.duplicate(60))
    IO.puts("Cross-Investigation Learning Engine - Complete Demonstration")
    IO.puts("=" |> String.duplicate(60))

    # Example 1: Pattern Extraction
    example1_extract_patterns()

    # Example 2: Outcome Prediction
    example2_predict_outcome()

    # Example 3: Correlation Discovery
    example3_discover_correlations()

    # Example 4: Knowledge Graph
    example4_build_knowledge_graph()

    # Example 5: Intelligence Advisory
    example5_intelligence_advisory()

    # Example 6: Investigation Optimization
    example6_optimize_investigation()

    IO.puts("\n" <> ("=" |> String.duplicate(60)))
    IO.puts("All examples completed successfully!")
    IO.puts("=" |> String.duplicate(60))

    :ok
  end

  ## ============================================================================
  ## PRIVATE HELPERS
  ## ============================================================================

  defp risk_level(score) when score < 0.3, do: "Low"
  defp risk_level(score) when score < 0.6, do: "Medium"
  defp risk_level(score) when score < 0.8, do: "High"
  defp risk_level(_score), do: "Critical"
end
