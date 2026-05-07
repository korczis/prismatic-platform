defmodule Prismatic.Intelligence.UsageExample do
  require Logger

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

    Logger.info("Analyzing #{length(history)} historical investigations...")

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
    Logger.info("\n=== Pattern Extraction Results ===")

    IO.puts("Workflow patterns: #{length(Map.get(patterns, :workflow, []))} patterns extracted")

    Logger.info("Entity network: Built")

    success_correlations = Map.get(patterns, :success_correlation, [])

    if success_correlations != [] do
      evidence = hd(hd(success_correlations).evidence)
      Logger.info("\nSuccess Rates by Investigation Type:")

      evidence.success_rate_by_type
      |> Enum.each(fn {type, rate} ->
        Logger.info("  #{type}: #{trunc(rate * 100)}%")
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

    Logger.info("\n=== Predicting Outcome for New Investigation ===")
    Logger.info("Type: #{investigation_type}")
    Logger.info("Target: #{identifier}")

    # Get prediction
    {:ok, prediction} =
      InvestigationPredictor.predict_outcome(
        investigation_type,
        identifier,
        patterns,
        min_confidence: 0.5
      )

    # Display prediction
    Logger.info("\nPrediction Results:")
    Logger.info("  Success Probability: #{trunc(prediction.outcome_probability * 100)}%")

    IO.puts(
      "  Estimated Duration: #{Float.round(prediction.estimated_duration_ms / 1000, 1)}s (#{prediction.estimated_duration_range})"
    )

    IO.puts(
      "  Risk Score: #{Float.round(prediction.risk_score, 2)} (#{risk_level(prediction.risk_score)})"
    )

    Logger.info("  Confidence: #{trunc(prediction.confidence * 100)}%")

    Logger.info("\n  Recommended Sources:")

    prediction.recommended_sources
    |> Enum.take(5)
    |> Enum.each(fn source ->
      Logger.info("    - #{source}")
    end)

    Logger.info("\n  Reasoning:")

    prediction.reasoning
    |> Enum.each(fn reason ->
      Logger.info("    #{reason}")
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

    Logger.info("\n=== Discovering Cross-Investigation Correlations ===")
    Logger.info("Current: #{current_ctx.investigation_type} - #{current_ctx.identifier}")
    Logger.info("Analyzing against #{length(historical_contexts)} historical investigations...")

    # Find correlations
    {:ok, correlations} =
      CorrelationEngine.find_correlations(
        current_ctx,
        historical_contexts,
        min_correlation_score: 0.5,
        temporal_window_hours: 24
      )

    Logger.info("\nDiscovered Correlations:")

    correlations
    |> Enum.take(5)
    |> Enum.each(fn corr ->
      IO.puts(
        "  - Type: #{corr.correlation_type}, Score: #{Float.round(corr.correlation_score, 2)}"
      )

      if corr.temporal_proximity_hours do
        Logger.info("    Temporal proximity: #{Float.round(corr.temporal_proximity_hours, 1)} hours")
      end

      if corr.evidence != [] do
        Logger.info("    Evidence: #{length(corr.evidence)} items")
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

    Logger.info("\n=== Building Cross-Investigation Knowledge Graph ===")
    Logger.info("Processing #{length(investigations)} investigations...")

    # Build knowledge graph
    {:ok, graph} =
      CorrelationEngine.build_knowledge_graph(
        investigations,
        include_temporal: true,
        detect_communities: true
      )

    # Display results
    Logger.info("\nKnowledge Graph Statistics:")
    Logger.info("  Total Entities: #{graph.metadata.total_nodes}")
    Logger.info("  Total Relationships: #{graph.metadata.total_edges}")
    Logger.info("  Entity Communities: #{graph.metadata.total_communities}")

    if graph.metadata.total_communities > 0 do
      Logger.info("\nTop Entity Communities:")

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

    Logger.info("\n=== Intelligence Advisory ===")
    Logger.info("Type: #{investigation_type}")
    Logger.info("Target: #{identifier}")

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
    Logger.info("\n--- Investigation Strategy ---")
    Logger.info("Approach: #{advisory.investigation_strategy.recommended_approach}")
    Logger.info("Effort: #{advisory.investigation_strategy.estimated_effort}")

    IO.puts(
      "Success Probability: #{trunc(advisory.investigation_strategy.success_probability * 100)}%"
    )

    Logger.info("\nPriority Areas:")

    advisory.investigation_strategy.priority_areas
    |> Enum.each(fn area ->
      Logger.info("  - #{area}")
    end)

    Logger.info("\n--- Recommended Sources ---")

    advisory.recommended_sources
    |> Enum.each(fn source ->
      Logger.info("  - #{source.source} (#{source.priority} priority)")
      Logger.info("    #{source.rationale}")
    end)

    Logger.info("\n--- Risk Assessment ---")
    Logger.info("Overall Risk: #{advisory.risk_assessment.overall_risk}")
    Logger.info("Risk Score: #{Float.round(advisory.risk_assessment.risk_score, 2)}")

    if advisory.risk_assessment.risk_factors != [] do
      Logger.info("\nRisk Factors:")

      advisory.risk_assessment.risk_factors
      |> Enum.each(fn factor ->
        Logger.info("  - #{factor}")
      end)
    end

    Logger.info("\n--- Optimization Suggestions ---")

    advisory.optimization_suggestions
    |> Enum.each(fn suggestion ->
      Logger.info("  - #{suggestion}")
    end)

    Logger.info("\n--- Overall Confidence ---")
    Logger.info("Advisory Confidence: #{trunc(advisory.confidence * 100)}%")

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

    Logger.info("\n=== Investigation Optimization ===")
    Logger.info("Progress: #{ctx.progress_percentage}%")
    Logger.info("Current Phase: #{ctx.current_phase}")

    # Get optimization recommendations
    {:ok, optimization} = IntelligenceAdvisor.optimize_investigation(ctx, patterns)

    Logger.info("\n--- Bottlenecks Detected ---")

    if optimization.bottlenecks != [] do
      optimization.bottlenecks
      |> Enum.each(fn bottleneck ->
        Logger.info("  Phase: #{bottleneck.phase}")
        Logger.info("  Issue: #{bottleneck.issue}")
        Logger.info("  Impact: #{bottleneck.impact}\n")
      end)
    else
      Logger.info("  No bottlenecks detected")
    end

    Logger.info("--- Optimization Recommendations ---")

    optimization.recommendations
    |> Enum.each(fn rec ->
      Logger.info("  - #{rec.optimization}")
      Logger.info("    Expected improvement: #{rec.expected_improvement}")
      Logger.info("    Implementation: #{rec.implementation}\n")
    end)

    if optimization.priority_actions != [] do
      Logger.info("--- Priority Actions ---")

      optimization.priority_actions
      |> Enum.each(fn action ->
        Logger.info("  ! #{action}")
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
    Logger.info("=" |> String.duplicate(60))
    Logger.info("Cross-Investigation Learning Engine - Complete Demonstration")
    Logger.info("=" |> String.duplicate(60))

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
    Logger.info("All examples completed successfully!")
    Logger.info("=" |> String.duplicate(60))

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
